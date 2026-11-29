local nameFormat = CreateClientConVar("catatonia_aom_teammate_names", "2", true, false,
    "", 0, 2)

local conditions, avatars = {}, {}
local statusFont, nameFont, fallbackFont = "CatatoniaAoMStatus", "CatatoniaAoMName", "CatatoniaAoMNameFallback"
local white, grey, dim = Color(241, 241, 241), Color(190, 190, 190), Color(145, 145, 145)
local noticeColor = Color(241, 241, 241)
local scale, noticeAlpha = 1, 0
local wasActive = false
local monochrome = {
    ["$pp_colour_addr"] = 0, ["$pp_colour_addg"] = 0, ["$pp_colour_addb"] = 0,
    ["$pp_colour_brightness"] = 0, ["$pp_colour_contrast"] = 1, ["$pp_colour_colour"] = 0,
    ["$pp_colour_mulr"] = 0, ["$pp_colour_mulg"] = 0, ["$pp_colour_mulb"] = 0
}

local function Pixels(value)
    return math.Round(value * scale)
end

local function CreateFonts()
    scale = math.Clamp(math.min(ScrH() / 900, ScrW() / 1100), 0.7, 1.5)
    local font = system.IsLinux() and "AoM.ttf" or "JohnstempW04-Medium"
    surface.CreateFont(statusFont, {font = font, size = Pixels(16), weight = 700})
    surface.CreateFont(nameFont, {font = font, size = Pixels(20), weight = 700})
    surface.CreateFont(fallbackFont, {font = "Arial", size = Pixels(16), weight = 600, extended = true})
end

CreateFonts()
hook.Add("OnScreenSizeChanged", "CatatoniaAoMCoopHUD", CreateFonts)

net.Receive("CatatoniaAoMTeammateCondition", function()
    for _ = 1, net.ReadUInt(16) do
        local id = net.ReadUInt(32)
        conditions[id] = net.ReadString()
    end
end)

gameevent.Listen("player_disconnect")
hook.Add("player_disconnect", "CatatoniaAoMCoopHUD", function(event)
    conditions[event.userid] = nil
end)

local function DrawRunNotice(ply, margin)
    local status = ply:GetNWString("CatatoniaAoMRunStatus", "")
    if status == "" then return end

    local spawnedAt = ply:GetNWFloat("CatatoniaAoMSpawnedAt", -math.huge)
    local menuOpen = (IsValid(scoreBoardMenu) and scoreBoardMenu:IsVisible())
        or (IsValid(MENUPANELHUYHUY) and MENUPANELHUYHUY:IsVisible())
    local show = CurTime() < spawnedAt + 10 or menuOpen
    noticeAlpha = math.Approach(noticeAlpha, show and 1 or 0, RealFrameTime() * (show and 5 or 1.4))
    if noticeAlpha == 0 then return end

    local message = status == "VALID" and "ACHIEVEMENT RUN: VALID" or ("ACHIEVEMENT RUN: INVALID  /  " .. status)
    noticeColor.a = 218 * noticeAlpha * noticeAlpha * (3 - 2 * noticeAlpha)
    surface.SetFont(statusFont)
    local width, height = surface.GetTextSize(message)
    local inset = Pixels(7)
    surface.SetDrawColor(8, 8, 8, noticeColor.a * 0.78)
    surface.DrawRect(margin, margin, width + inset * 2, height + inset)
    hg.VGUI.DrawWONFrame(margin, margin, width + inset * 2, height + inset, noticeColor.a * 0.7)
    draw.SimpleText(message, statusFont, margin + inset, margin + (height + inset) / 2,
        noticeColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

local function GetName(ply)
    local steam, character = ply:Nick(), ply:GetPlayerName()
    local mode = nameFormat:GetInt()
    if mode == 0 or not character or character == "" then return steam end
    if mode == 1 then return character end
    return steam .. " | " .. character
end

local function DrawCard(ply, x, y, width, height, avatarRects)
    local padding = Pixels(8)
    local avatarSize = math.min(height - padding * 2, width - padding * 2)
    local avatarX, avatarY = x + padding, y + padding
    local textX = avatarX + avatarSize + padding
    surface.SetDrawColor(8, 8, 8, 215)
    surface.DrawRect(x, y, width, height)
    local condition = conditions[ply:UserID()] or "STATUS UNKNOWN"
    local urgent = condition == "BLEEDING" or condition == "CRITICAL" or condition == "UNCONSCIOUS"
    hg.VGUI.DrawWONFrame(x, y, width, height, urgent and 220 or 138)

    if not ply:IsBot() then
        local avatar = avatars[ply]
        if not IsValid(avatar) then
            avatar = vgui.Create("AvatarImage")
            avatar:SetPaintedManually(true)
            avatar:SetMouseInputEnabled(false)
            avatar:SetKeyboardInputEnabled(false)
            avatar:SetPlayer(ply, 64)
            avatars[ply] = avatar
        end
        avatar:SetPos(avatarX, avatarY)
        avatar:SetSize(avatarSize, avatarSize)
        avatar:PaintManual()
        avatarRects[#avatarRects + 1] = {avatarX, avatarY, avatarSize}
    else
        hg.VGUI.DrawWONFrame(avatarX, avatarY, avatarSize, avatarSize, 85)
        draw.SimpleText("BOT", statusFont, avatarX + avatarSize / 2, avatarY + avatarSize / 2,
            dim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    local name = GetName(ply):gsub("[%c]", " ")
    local font = name:find("[\128-\255]") and fallbackFont or nameFont
    local faded = condition == "LOST SIGNAL" or condition == "STATUS UNKNOWN"
    local color = faded and dim or (urgent and white or grey)
    local items = ply:GetNWInt("CatatoniaAoMStoryItems", 0)
    if textX >= x + width - padding then return end
    render.SetScissorRect(textX, y, x + width - padding, y + height, true)
    draw.SimpleText(name, font, textX, y + Pixels(6), white)
    draw.SimpleText(condition, statusFont, textX, y + Pixels(27), color)
    draw.SimpleText("KEY ITEMS " .. items, statusFont, textX, y + Pixels(44), items > 0 and white or dim)
    render.SetScissorRect(0, 0, 0, 0, false)
end

local function DesaturateAvatars(rects)
    if #rects == 0 then return end
    render.ClearStencil()
    render.SetStencilEnable(true)
    render.SetStencilWriteMask(255)
    render.SetStencilTestMask(255)
    render.SetStencilReferenceValue(1)
    render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_ALWAYS)
    render.SetStencilFailOperation(STENCILOPERATION_KEEP)
    render.SetStencilZFailOperation(STENCILOPERATION_REPLACE)
    render.SetStencilPassOperation(STENCILOPERATION_REPLACE)
    render.OverrideColorWriteEnable(true, false)
    render.OverrideAlphaWriteEnable(true, false)
    surface.SetDrawColor(255, 255, 255, 255)
    for _, rect in ipairs(rects) do surface.DrawRect(rect[1], rect[2], rect[3], rect[3]) end
    render.OverrideAlphaWriteEnable(false, false)
    render.OverrideColorWriteEnable(false, false)
    render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_EQUAL)
    render.SetStencilPassOperation(STENCILOPERATION_KEEP)
    render.SetStencilZFailOperation(STENCILOPERATION_KEEP)
    DrawColorModify(monochrome)
    render.SetStencilEnable(false)
    render.ClearStencil()
end

hook.Add("HUDPaint", "CatatoniaAoMCoopHUD", function()
    local round = CurrentRound()
    local ply = LocalPlayer()
    local active = round and round.name == "aom_coop" and IsValid(ply) and ply:Team() ~= TEAM_SPECTATOR
    if not active then
        if wasActive then
            for _, avatar in pairs(avatars) do avatar:Remove() end
            conditions, avatars = {}, {}
            noticeAlpha = 0
        end
        wasActive = false
        return
    end
    wasActive = true
    if not GetConVar("cl_drawhud"):GetBool() then return end

    local margin = Pixels(14)
    DrawRunNotice(ply, margin)

    local teammates, avatarRects = {}, {}
    for _, teammate in player.Iterator() do
        if teammate:Team() == TEAM_SPECTATOR then
            conditions[teammate:UserID()] = nil
        elseif teammate ~= ply then
            teammates[#teammates + 1] = teammate
        end
    end
    for teammate, avatar in pairs(avatars) do
        if not IsValid(teammate) or teammate:Team() == TEAM_SPECTATOR then
            avatar:Remove()
            avatars[teammate] = nil
        end
    end

    local columns = #teammates >= 5 and 2 or 1
    local rows = math.ceil(#teammates / columns)
    local width, height, gap = Pixels(columns == 2 and 275 or 315), Pixels(62), Pixels(5)
    width = math.min(width, math.floor((ScrW() - margin * 2 + gap) / columns) - gap)
    for index, teammate in ipairs(teammates) do
        local col, row = math.floor((index - 1) / rows), (index - 1) % rows
        DrawCard(teammate, margin + col * (width + gap), ScrH() - margin - height - row * (height + gap),
            width, height, avatarRects)
    end
    DesaturateAvatars(avatarRects)
end)
