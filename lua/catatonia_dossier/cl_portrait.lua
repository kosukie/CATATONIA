local dossier = CatatoniaDossier
local size, samples = 512, 256
local step = size / samples
local art = Material("catatonia/dossier/david_sketch", "smooth")
local graphite = Material("catatonia/dossier/graphite", "smooth")
local sobel = Material("pp/sobel")
local source = GetRenderTarget("catatonia_dossier_head_512", size, size)
local edges = GetRenderTarget("catatonia_dossier_edges_512", size, size)
local neutral = Material("models/debug/debugwhite")

local queued

local function SubjectCamera(model)
    local head = model:LookupBone("ValveBiped.Bip01_Head1")
    local matrix = head and model:GetBoneMatrix(head)
    local index = model:LookupAttachment("eyes")
    local eyes = index and index > 0 and model:GetAttachment(index)
    local headPos = matrix and matrix:GetTranslation()
    if not headPos and not eyes then return end

    local forward = eyes and eyes.Ang:Forward() or model:GetForward()
    forward.z = 0
    forward:Normalize()
    if forward:Dot(model:GetForward()) < 0.6 then forward = model:GetForward() end
    local aim = headPos or eyes.Pos
    aim = Vector(aim.x, aim.y, eyes and eyes.Pos.z - 3.2 or aim.z - 0.5)
    local camera = aim + forward * 53
    return camera, (aim - camera):Angle()
end

local function ReadLuminance(target)
    local values = {}
    local lo, hi = 255, 0
    render.PushRenderTarget(target, 0, 0, size, size)
    cam.Start2D()
    render.CapturePixels()
    for y = 0, samples - 1 do
        for x = 0, samples - 1 do
            local r, g, b = render.ReadPixel(math.floor((x + 0.5) * step), math.floor((y + 0.5) * step))
            local value = r and (r * 0.2126 + g * 0.7152 + b * 0.0722) or 255
            values[#values + 1] = value
            lo, hi = math.min(lo, value), math.max(hi, value)
        end
    end
    cam.End2D()
    render.PopRenderTarget()
    if hi - lo > 15 then return values end
end

local function PoseSubject(model, appearance)
    model:SetPos(vector_origin)
    model:SetAngles(angle_zero)
    model:SetIK(false)
    model:SetSkin(appearance.skin or 0)
    for id, value in pairs(appearance.groups or {}) do model:SetBodygroup(tonumber(id), value) end
    for id, material in pairs(appearance.materials or {}) do model:SetSubMaterial(tonumber(id), material) end
    local idle = model:LookupSequence("idle_suitcase")
    if idle and idle >= 0 then model:ResetSequence(idle) end
    model:SetCycle(0)
    model:InvalidateBoneCache()
    model:SetupBones()
    local camera, angles = SubjectCamera(model)
    if camera then model:SetEyeTarget(camera) end
    return camera, angles
end

local function DrawHeadwear(model, appearance)
    if not DrawAccesories then return end
    for _, id in ipairs(appearance.attachments or {}) do
        local data = hg.Accessories and hg.Accessories[id]
        if not data then continue end
        local success, message = xpcall(function()
            DrawAccesories(model, model, id, data, false, true)
        end, debug.traceback)
        if not success then ErrorNoHalt("[CATATONIA dossier] " .. message .. "\n") end
    end
end

local function CaptureSubject(path, appearance, accessoriesOnly)
    if not file.Exists(path, "GAME") then return end
    local model = ClientsideModel(path, RENDERGROUP_OPAQUE)
    if not IsValid(model) then return end
    model:SetNoDraw(true)
    local ok, captured = xpcall(function()
        local camera, angles = PoseSubject(model, appearance)
        if not camera then return false end

        render.PushRenderTarget(source, 0, 0, size, size)
        render.Clear(255, 255, 255, 255, true, true)
        cam.Start3D(camera, angles, 23, 0, 0, size, size, 1, 150)
        render.SuppressEngineLighting(true)
        render.ResetModelLighting(0.37, 0.37, 0.37)
        render.SetModelLighting(BOX_TOP, 0.53, 0.53, 0.53)
        render.SetModelLighting(BOX_FRONT, 0.62, 0.62, 0.62)
        render.SetColorModulation(1, 1, 1)
        render.SetBlend(1)
        local drawn, err = xpcall(function()
            if not accessoriesOnly then model:DrawModel() end
            DrawHeadwear(model, appearance)
        end, debug.traceback)
        render.SetColorModulation(1, 1, 1)
        render.SetBlend(1)
        render.SuppressEngineLighting(false)
        cam.End3D()
        render.PopRenderTarget()
        if not drawn then error(err, 0) end
        return true
    end, debug.traceback)
    model:Remove()
    if not ok then
        ErrorNoHalt("[CATATONIA dossier] " .. captured .. "\n")
        return
    end
    if captured then return ReadLuminance(source) end
end

local function CaptureOutline()
    if sobel:IsError() or not render.SupportsPixelShaders_2_0() then return end
    local oldTexture = sobel:GetTexture("$fbtexture")
    local oldThreshold = sobel:GetFloat("$threshold")
    sobel:SetTexture("$fbtexture", source)
    sobel:SetFloat("$threshold", 0.075)
    render.PushRenderTarget(edges, 0, 0, size, size)
    render.Clear(255, 255, 255, 255)
    cam.Start2D()
    render.SetMaterial(sobel)
    render.DrawScreenQuadEx(0, 0, size, size)
    cam.End2D()
    render.PopRenderTarget()
    sobel:SetTexture("$fbtexture", oldTexture or render.GetScreenEffectTexture())
    sobel:SetFloat("$threshold", oldThreshold or 0.11)
    return ReadLuminance(edges)
end

local function PencilShade(values, outline, inverse, x, y)
    local i = y * samples + x + 1
    local light = values[i]
    local line = 0
    if x > 0 and y > 0 and x < samples - 1 and y < samples - 1 then
        local a, b, c = values[i - samples - 1], values[i - samples], values[i - samples + 1]
        local d, f = values[i - 1], values[i + 1]
        local g, h, j = values[i + samples - 1], values[i + samples], values[i + samples + 1]
        local dx = (c + 2 * f + j) - (a + 2 * d + g)
        local dy = (g + 2 * h + j) - (a + 2 * b + c)
        line = math.Clamp((math.abs(dx) + math.abs(dy) - 78) * 0.8, 0, 200)
    end
    if outline and line > 0 then
        local edge = inverse and outline[i] or (255 - outline[i])
        line = math.max(line, (edge > 80 and edge * 0.83 or 0))
    end
    local tone = math.Clamp((244 - light) * 0.65, 0, 150)
    local stroke = (tone > 37 and (x + y * 2) % 19 <= 1) and 24 or 0
    local ink = math.min(232, math.max(tone + stroke, line))
    return math.floor(ink / 8 + 0.5) * 8
end

local function DrawLayer(material, alpha, x, y, side)
    surface.SetMaterial(material)
    surface.SetDrawColor(255, 255, 255, alpha)
    surface.DrawTexturedRect(x, y, side, side)
end

local function MakePortrait(appearance)
    local useArt = appearance.david and not art:IsError()
    if useArt and #(appearance.attachments or {}) == 0 then return {art = art} end
    local values = CaptureSubject(appearance.model, appearance, useArt)
    if not values then return useArt and {art = art} or {fallback = appearance} end

    local outline = CaptureOutline()
    local inverse = outline and outline[1] < 128
    local strokes = {}
    for y = 0, samples - 1 do
        local start, previous = 0, 0
        for x = 0, samples do
            local shade = x < samples and PencilShade(values, outline, inverse, x, y) or 0
            if shade == previous then continue end
            if previous > 0 then
                strokes[previous] = strokes[previous] or {}
                local spans = strokes[previous]
                spans[#spans + 1] = {start, y, x}
            end
            start, previous = x, shade
        end
    end
    if next(strokes) == nil then return useArt and {art = art} or {fallback = appearance} end
    return {art = useArt and art or nil, strokes = strokes}
end

function dossier.PaintPortrait(result, x, y, side)
    if result.art then DrawLayer(result.art, 255, x, y, side) end
    if not result.strokes then return end
    -- Paint the cached ink in VGUI coordinates so no second render target can blank it.
    local scale = side / samples
    for tone, spans in pairs(result.strokes) do
        surface.SetDrawColor(0, 0, 0, tone)
        for _, span in ipairs(spans) do
            local left = math.floor(span[1] * scale)
            local top = math.floor(span[2] * scale)
            surface.DrawRect(x + left, y + top, math.floor(span[3] * scale) - left,
                math.floor((span[2] + 1) * scale) - top)
        end
    end
    if not graphite:IsError() then DrawLayer(graphite, 170, x, y, side) end
end

function dossier.CreatePortraitPreview(parent, appearance)
    if not file.Exists(appearance.model, "GAME") then return end
    local preview = vgui.Create("DModelPanel", parent)
    preview:SetMouseInputEnabled(false)
    preview:SetModel(appearance.model)
    local model = preview:GetEntity()
    if not IsValid(model) then preview:Remove() return end
    local camera, angles = PoseSubject(model, appearance)
    if not camera then preview:Remove() return end
    preview:SetCamPos(camera)
    preview:SetLookAng(angles)
    preview:SetFOV(23)
    preview:SetAmbientLight(Color(55, 55, 55))
    preview:SetDirectionalLight(BOX_TOP, Color(116, 116, 116))
    preview:SetDirectionalLight(BOX_FRONT, Color(103, 103, 103))
    preview.LayoutEntity = function() end
    preview.PreDrawModel = function() render.MaterialOverride(neutral) end
    preview.PostDrawModel = function(_, entity)
        DrawHeadwear(entity, appearance)
        render.MaterialOverride(nil)
    end
    return preview
end

function dossier.QueuePortrait(panel, appearance)
    queued = {panel = panel, appearance = appearance}
end

hook.Add("PostRender", "CatatoniaDossierPortrait", function()
    local job = queued
    queued = nil
    if not job or not IsValid(job.panel) then return end
    local ok, result = xpcall(function() return MakePortrait(job.appearance) end, debug.traceback)
    if ok then
        job.panel.Portrait = result
    else
        job.panel.Portrait = {fallback = job.appearance}
        ErrorNoHalt("[CATATONIA dossier] " .. result .. "\n")
    end
end)
