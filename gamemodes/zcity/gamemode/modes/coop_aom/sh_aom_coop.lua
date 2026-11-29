MODE.name = "aom_coop"
MODE.PrintName = "AoM Coop"
MODE.Description = "Play the Afraid of Monsters campaign together."
if SERVER then MODE.base = "coop" end
MODE.ForBigMaps = false
MODE.start_time = 8

function zb.IsAoMMap(map)
    map = string.lower(map or game.GetMap())
    return string.StartWith(map, "aom_") or string.StartWith(map, "aomdc_")
end

function MODE:CanLaunch()
    return zb.IsAoMMap()
end

local function RegisterHospitalFlashlight()
    local class = "item_flashlight_aom"
    if SERVER and not ConVarExists("aom_flashlight") then
        CreateConVar("aom_flashlight", "0")
    end
    if scripted_ents.GetStored(class) then return end

    -- Prefer the standalone entity; retain compatibility with the original port's private entity.
    local entityPath = "entities/" .. class .. "/shared.lua"
    local luaPath = "aom_coop/entities/entities/" .. class .. "/shared.lua"
    local path = "gamemodes/" .. luaPath
    local source = file.Read(entityPath, "LUA")
    if source then
        path = entityPath
    else
        source = file.Read(path, "GAME") or file.Read(luaPath, "LUA")
    end
    local define = source and CompileString(source, path, false)
    if not isfunction(define) then
        ErrorNoHalt("[AoM Coop] Could not load the Workshop hospital flashlight: "
            .. tostring(define or path) .. "\n")
        return
    end

    -- The mounted Workshop file is already available to each realm.
    local environment = setmetatable({ENT = {}, AddCSLuaFile = function() end}, {__index = _G})
    setfenv(define, environment)
    local ok, err = pcall(define)
    if not ok then
        ErrorNoHalt("[AoM Coop] Could not initialize the Workshop hospital flashlight: " .. tostring(err) .. "\n")
        return
    end

    scripted_ents.Register(environment.ENT, class)
end

if game.GetMap() == "aom_hospital" or game.GetMap() == "aomdc_hospital" then RegisterHospitalFlashlight() end

if CLIENT and zb.IsAoMMap() then
    local transitionFont = "CatatoniaAoMChapterTransition"
    local transitionText = {
        [1] = "WAITING FOR THE TEAM...",
        [2] = "TRANSITIONING TO NEXT CHAPTER..."
    }

    local function CreateTransitionFont()
        surface.CreateFont(transitionFont, {
            font = system.IsLinux() and "AoM.ttf" or "JohnstempW04-Medium",
            size = math.Clamp(math.Round(ScrH() * 0.03), 17, 42),
            weight = 700
        })
    end

    CreateTransitionFont()
    hook.Add("OnScreenSizeChanged", "CatatoniaAoMChapterTransition", CreateTransitionFont)

    function MODE:HUDPaint()
        local text = transitionText[GetGlobalInt("CatatoniaAoMChapterTransition", 0)]
        if text then
            surface.SetFont(transitionFont)
            local textWidth, textHeight = surface.GetTextSize(text)
            local width, height = textWidth + 44, textHeight + 20
            local x, y = math.floor((ScrW() - width) / 2), math.floor((ScrH() - height) / 2)
            surface.SetDrawColor(8, 8, 8, 220)
            surface.DrawRect(x, y, width, height)
            hg.VGUI.DrawWONFrame(x, y, width, height, 155)
            draw.SimpleText(text, transitionFont, ScrW() / 2, ScrH() / 2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        if not LocalPlayer():Alive() or CurTime() > (zb.ROUND_BEGIN or 0) + 8 then return end
        zb.RemoveFade()
        draw.SimpleText(self.PrintName, "ZB_HomicideMediumLarge",
            ScrW() / 2, ScrH() * 0.1, color_white, TEXT_ALIGN_CENTER)
    end
end
