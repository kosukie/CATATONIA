local MODE = MODE
local roleColor = Color(180, 150, 120)
local exitSpawnFlags = bit.bor(0x01, 0x02, 0x08, 0x400) -- Clients, no native change, physics and debris.
local transitionKey = "CatatoniaAoMChapterTransition"

local function SetTransitionStatus(status)
    if GetGlobalInt(transitionKey, 0) ~= status then SetGlobalInt(transitionKey, status) end
end

-- Campaign supplies are placed by the map, including medicine and flashlight pickups.
MODE.Lootables = {}

local function GetLandmark(name)
    if not name or name == "" then return end
    for _, ent in ipairs(ents.FindByName(name)) do
        if ent:GetClass() == "info_landmark" then return ent end
    end
end

local function PlaceAtArrival(ply, arrival)
    if not arrival then return end
    local landmark = GetLandmark(arrival.landmark)
    if not IsValid(landmark) then return end

    local pos = landmark:GetPos() + Vector(arrival.x, arrival.y, arrival.z)
    local mins, maxs = ply:GetHull()
    local floor = util.TraceHull({
        start = pos + Vector(0, 0, 16), endpos = pos - Vector(0, 0, 64),
        mins = mins, maxs = maxs, mask = MASK_PLAYERSOLID, filter = ply
    })
    local floorEntity = floor.Entity
    local onBrush = floor.HitWorld or (IsValid(floorEntity) and string.StartWith(floorEntity:GetModel() or "", "*"))
    if onBrush and not floor.StartSolid and floor.HitNormal.z >= 0.7 then
        ply:SetPos(floor.HitPos)
    end
end

function MODE:EquipSurvivor(ply)
    local persistence = hg.CoopPersistence
    local steamID = ply:SteamID()
    ply.AoMSpawnedAt = CurTime()
    ply:SetNWFloat("CatatoniaAoMSpawnedAt", ply.AoMSpawnedAt)
    self:GetPlySpawn(ply)
    ply:SetPlayerClass("Refugee", {bNoEquipment = true})
    ApplyAppearance(ply, nil, nil, nil, true, true)
    zb.GiveRole(ply, "Survivor", roleColor)
    local restored, data
    if not ply:IsBot() then
        restored, data = persistence.RestorePlayerData(ply)
    end
    if restored then
        PlaceAtArrival(ply, data.AoMArrival)
        persistence.MarkPlayerRestored(steamID)
    else
        ply:Give("weapon_bandage_sh")
    end
    ply:Give("weapon_hands_sh")
    ply:SelectWeapon("weapon_hands_sh")
    self:TrackAchievementSurvivor(ply)
end

function MODE:GiveEquipment()
    for _, ply in player.Iterator() do
        if ply:Team() ~= TEAM_SPECTATOR and ply:Alive() then
            self:EquipSurvivor(ply)
        end
    end
end

function MODE:Intermission()
    self.ChangingChapter = false
    SetTransitionStatus(0)
    self.Prepared = true
    game.CleanUpMap()

    for _, ply in player.Iterator() do
        if ply:Team() ~= TEAM_SPECTATOR then ply:SetupTeam(0) end
    end
end

function MODE:RoundStart()
    if self.Prepared then return end
    -- The first round starts directly from state 0 on map load.
    self.Prepared = true
    zb:KillPlayers()
    for _, ply in player.Iterator() do
        if ply:Team() ~= TEAM_SPECTATOR then ply:SetupTeam(0) end
    end
    self:GiveEquipment()
end

function MODE:EndRound()
    SetTransitionStatus(0)
    PrintMessage(HUD_PRINTTALK, "The survivors are down. Restarting the chapter.")
end

function MODE:ShouldRoundEnd()
    if self.ChangingChapter then return false end

    for _, ply in player.Iterator() do
        if ply:Team() ~= TEAM_SPECTATOR and ply:Alive() then return false end
    end
    return true
end

function MODE:ChangeLevelKeyValue(trigger, key, value)
    key = string.lower(key)
    if key == "map" then
        trigger.map = value
        -- Keep the native brush and its inputs. Use touch outputs for survivors and their ragdolls.
        trigger:SetKeyValue("spawnflags", tostring(bit.bor(trigger:GetSpawnFlags(), exitSpawnFlags)))
    elseif key == "spawnflags" then
        return tostring(bit.bor(tonumber(value) or 0, exitSpawnFlags))
    elseif key == "landmark" then
        trigger.AoMLandmark = value
    elseif key == "onchangelevel" then
        trigger:SetKeyValue("OnUser3", value)
    end
end

local exits = {}
local exitPadding = Vector(40, 40, 40)

local function RegisterExits()
    exits = {}
    for _, trigger in ipairs(ents.FindByClass("trigger_changelevel")) do
        local destination = string.lower(trigger.map or "")
        if destination == game.GetMap() or not zb.IsAoMMap(destination) or
            not destination:match("^[%w_-]+$") or not file.Exists("maps/" .. destination .. ".bsp", "GAME") then
            continue
        end

        if not trigger.AoMOutputsInstalled then
            trigger:Fire("AddOutput", "OnStartTouch !self:FireUser1:aom_coop_touch:0:-1")
            trigger:Fire("AddOutput", "OnEndTouch !self:FireUser2:aom_coop_touch:0:-1")
            trigger.AoMOutputsInstalled = true
        end
        exits[trigger] = {map = destination, touching = {}, outside = {}}
    end
end

if zb.IsAoMMap() then
    hook.Add("PlayerInitialSpawn", "AoMCoopReturningSurvivor", function(ply)
        timer.Simple(0.5, function()
            if not IsValid(ply) or ply:Team() == TEAM_SPECTATOR or zb.ROUND_STATE ~= 1 or MODE.ChangingChapter then return end
            if not hg.CoopPersistence.GetPlayerData(ply:SteamID()) then return end
            ply:Spawn()
            ply:SetupTeam(0)
            MODE:EquipSurvivor(ply)
        end)
    end)
    hook.Add("InitPostEntity", "AoMCoopExits", RegisterExits)
    hook.Add("PostCleanupMap", "AoMCoopExits", RegisterExits)
    hook.Add("AcceptInput", "AoMCoopExits", function(trigger, input, activator, caller, value)
        if trigger:GetClass() ~= "trigger_changelevel" then return end

        input = string.lower(input)
        local exit = exits[trigger]
        if input == "changelevel" then
            if exit then exit.requested = true end
            return true
        end
        if not exit or (value ~= "aom_coop_touch" and caller ~= trigger) then return end
        if input == "fireuser1" then
            local ply = IsValid(activator) and (activator:IsPlayer() and activator or hg.RagdollOwner(activator))
            if IsValid(ply) and ply:Team() ~= TEAM_SPECTATOR then
                exit.touching[activator] = ply
                local spawnedAt = ply.AoMSpawnedAt or -math.huge
                exit.entered = exit.entered or (zb.ROUND_STATE == 1 and CurTime() > spawnedAt + 0.5)
            end
            return true
        elseif input == "fireuser2" then
            if IsValid(activator) then exit.touching[activator] = nil end
            return true
        end
    end)
end

function MODE:RoundThink()
    if self.ChangingChapter then return end

    local survivors = {}
    for _, ply in player.Iterator() do
        if ply:Team() ~= TEAM_SPECTATOR and ply:Alive() then survivors[#survivors + 1] = ply end
    end
    if #survivors == 0 then
        SetTransitionStatus(0)
        return
    end

    local waiting = false
    for trigger, exit in pairs(exits) do
        if not IsValid(trigger) then continue end
        if trigger:GetInternalVariable("m_bDisabled") then continue end

        local atExit = {}
        for body, ply in pairs(exit.touching) do
            if not IsValid(body) or not IsValid(ply) then
                exit.touching[body] = nil
            elseif body == (IsValid(ply.FakeRagdoll) and ply.FakeRagdoll or ply) then
                atExit[ply] = body
            end
        end

        local mins, maxs = trigger:WorldSpaceAABB()
        mins, maxs = mins - exitPadding, maxs + exitPadding
        local ready = 0
        for _, ply in ipairs(survivors) do
            local body = IsValid(ply.FakeRagdoll) and ply.FakeRagdoll or ply
            local spawnedAt = ply.AoMSpawnedAt or -math.huge
            if not body:WorldSpaceCenter():WithinAABox(mins, maxs) then
                exit.outside[ply] = spawnedAt
            elseif CurTime() > spawnedAt + 0.5 and (exit.outside[ply] == spawnedAt or exit.entered or exit.requested) then
                atExit[ply] = body
                exit.entered = true
            end
            if atExit[ply] then ready = ready + 1 end
        end
        if not exit.entered and not exit.requested then continue end
        if ready < #survivors then
            waiting = waiting or ready > 0
            continue
        end

        self.ChangingChapter = true
        SetTransitionStatus(2)
        local landmark = GetLandmark(trigger.AoMLandmark)
        local persistence = hg.CoopPersistence
        persistence.PendingSave = {}
        for _, ply in ipairs(survivors) do
            if ply:IsBot() then continue end
            persistence.SavePlayerData(ply)
            if IsValid(landmark) then
                local offset = atExit[ply]:GetPos() - landmark:GetPos()
                persistence.PendingSave[ply:SteamID()].AoMArrival = {
                    landmark = trigger.AoMLandmark, x = offset.x, y = offset.y, z = offset.z
                }
            end
        end
        persistence.SaveAllPlayers(exit.map)
        hg.CheckMapCompleted(game.GetMap(), true)
        local mapExit = trigger:CreatedByMap()
        trigger:Fire("FireUser3", "", 0, survivors[1], trigger)
        zb.AddFade()
        timer.Simple(0.5, function()
            if mapExit then self:SaveAchievementTransition(exit.map) end
            RunConsoleCommand("changelevel", exit.map)
        end)
        return
    end
    SetTransitionStatus(waiting and 1 or 0)
end
