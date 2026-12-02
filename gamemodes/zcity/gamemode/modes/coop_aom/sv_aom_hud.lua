if not zb.IsAoMMap() then return end

local statusMessage = "CatatoniaAoMTeammateCondition"
local nearbyDistanceSqr = 375 ^ 2
local contactDistanceSqr = 787 ^ 2 -- Approximately 20 metres in Source units.
local contactTimeout, unseenDeathTimeout = 2, 6
local observations, deathTimes = {}, {}
local mapKeys = {}

util.AddNetworkString(statusMessage)

local storyItems = {hg_flashlight = true, item_flashlight_aom = true, aom_spear = true}

local function IsDoorKey(class, weapon)
    if weapon and weapon.AoMDoorKey then return true end
    if class == "weapon_handcuffs_key" then return false end
    for word in class:lower():gmatch("[a-z]+") do
        if word == "key" or word == "keycard" then return true end
    end
    return false
end

local function IsStoryItem(class, weapon)
    if storyItems[class] or (weapon and weapon.AoMStoryItem) then return true end
    local definition = weapons.GetStored(class) or scripted_ents.GetStored(class)
    if definition and (definition.AoMStoryItem or (definition.t and definition.t.AoMStoryItem)) then return true end
    return false
end

local function CountStoryItems(ply)
    if not ply:Alive() then return 0, false end
    local keys = mapKeys[ply]
    local found, count = {}, keys and table.Count(keys) or 0
    local hasKey = count > 0
    for _, weapon in ipairs(ply:GetWeapons()) do
        local class = weapon:GetClass()
        local key = IsDoorKey(class, weapon)
        if key or IsStoryItem(class, weapon) then
            found[class] = true
            count = count + 1
        end
        hasKey = hasKey or key
    end
    for class, item in pairs(ply:GetNetVar("Inventory", {}).Weapons or {}) do
        if not item or found[class] then continue end
        local key = IsDoorKey(class, weapons.GetStored(class))
        if key or IsStoryItem(class) then count = count + 1 end
        hasKey = hasKey or key
    end
    return count, hasKey
end

-- In the CATATONIA BSPs these buttons run the key pickup and unlock logic via map I/O.
local map = game.GetMap()
local chapter = map:match("^aom_(.+)$") or map:match("^aomdc_(.+)$")
local houseKeys, gardenKeys = {n2wall = 2, n3wall = 3}, {n1wall = 1, n2wall = 2, n3wall = 3}
local keyButtons = ({
    hospital = {n1wall = 1, n2wall = 2},
    backalley = {n2wall = 2},
    darkalley = {n2wall = 2},
    city3 = {n2wall = 2},
    cityz = {n2wall = 2},
    ["1forhouse"] = houseKeys, ["2forhouse"] = houseKeys, ["3forhouse"] = houseKeys,
    ["2sorgarden"] = gardenKeys, ["3sorgarden"] = gardenKeys
})[chapter]

if keyButtons then
    hook.Add("AcceptInput", "CatatoniaAoMKeyPickup", function(ent, input, activator, caller)
        if input:lower() ~= "trigger" or ent:GetClass() ~= "multi_manager" or not ent:CreatedByMap()
            or not IsValid(caller) or caller:GetClass() ~= "func_button" or not caller:CreatedByMap() then return end
        local key = keyButtons[caller:GetName()]
        if not key or ent:GetName() ~= "multin" .. key then return end
        local round = CurrentRound()
        if not round or round.name ~= "aom_coop" or zb.ROUND_STATE ~= 1 or not IsValid(activator)
            or not activator:IsPlayer() or not activator:Alive() or activator:Team() == TEAM_SPECTATOR then return end
        mapKeys[activator] = mapKeys[activator] or {}
        mapKeys[activator][key] = true
        activator:SetNWBool("CatatoniaAoMDoorKey", true)
    end)
end

local function GetBody(ply, diedNow)
    if not ply:Alive() then
        local corpse = ply:GetNWEntity("RagdollDeath")
        if IsValid(corpse) or not diedNow then return corpse end
    end
    return IsValid(ply.FakeRagdoll) and ply.FakeRagdoll or ply
end

local function ReadCondition(ply)
    local org = ply.organism
    if not org or not org.blood then return "STATUS UNKNOWN" end
    if org.otrub then return "UNCONSCIOUS" end
    if (org.wounds and next(org.wounds)) or (org.arterialwounds and next(org.arterialwounds)) then return "BLEEDING" end

    local health, maxHealth = ply:Health(), ply:GetMaxHealth()
    if org.heartstop or org.incapacitated or org.blood < 2900 or health <= maxHealth * 0.2 then return "CRITICAL" end
    if org.blood < 4200 or (org.pain or 0) >= 50 or health < maxHealth then return "INJURED" end
    return "FINE"
end

local function HasContact(viewer, eye, forward, viewDot, entry)
    local body = entry.body
    if not IsValid(body) then return false end
    local center = body:WorldSpaceCenter()
    local offset = center - eye
    local distanceSqr = offset:LengthSqr()
    if distanceSqr > contactDistanceSqr then return false end

    local nearbyAlive = not entry.deathAt and distanceSqr <= nearbyDistanceSqr
    if not nearbyAlive and forward:Dot(offset) < viewDot * math.sqrt(distanceSqr) then return false end

    local trace = util.TraceLine({start = eye, endpos = center, mask = MASK_VISIBLE_AND_NPCS, filter = {viewer, viewer.FakeRagdoll}})
    return not trace.Hit or trace.Entity == body
end

local function ObserveCondition(state, entry, inContact, now)
    if entry.deathAt and state.confirmedDeath == entry.deathAt then return "DEAD" end
    if inContact then
        state.lostAt = nil
        state.confirmedDeath = entry.deathAt
        return entry.condition
    end

    -- Keep an already lost signal steady, even if the unseen teammate dies.
    if state.condition == "LOST SIGNAL" or state.condition == "DEAD" then return "LOST SIGNAL" end
    state.lostAt = state.lostAt or now
    local lostAt = entry.deathAt and (entry.deathAt + unseenDeathTimeout) or (state.lostAt + contactTimeout)
    if now >= lostAt then return "LOST SIGNAL" end
    return state.condition
end

local function UpdateHUD(diedNow)
    local round = CurrentRound()
    if not round or round.name ~= "aom_coop" then
        observations, deathTimes, mapKeys = {}, {}, {}
        return
    end

    local now = CurTime()
    local teammates = {}
    for _, ply in player.Iterator() do
        if ply:Team() ~= TEAM_SPECTATOR then
            if ply:Alive() then
                deathTimes[ply] = nil
            elseif ply == diedNow or not deathTimes[ply] then
                deathTimes[ply] = now
            end
            local deathAt = deathTimes[ply]
            teammates[ply] = {
                body = GetBody(ply, ply == diedNow),
                condition = deathAt and "DEAD" or ReadCondition(ply),
                deathAt = deathAt
            }
            local count, hasKey = CountStoryItems(ply)
            if ply:GetNWInt("CatatoniaAoMStoryItems") ~= count then ply:SetNWInt("CatatoniaAoMStoryItems", count) end
            if ply:GetNWBool("CatatoniaAoMDoorKey") ~= hasKey then ply:SetNWBool("CatatoniaAoMDoorKey", hasKey) end
        else
            mapKeys[ply] = nil
            if ply:GetNWBool("CatatoniaAoMDoorKey") then ply:SetNWBool("CatatoniaAoMDoorKey", false) end
        end
    end

    for _, viewer in player.Iterator() do
        if viewer:IsBot() or not teammates[viewer] then
            observations[viewer] = nil
            continue
        end
        local current, changes = {}, {}
        local previous = observations[viewer] or {}
        local viewerBody = teammates[viewer].body
        local eye, forward, viewDot
        if viewer:Alive() and IsValid(viewerBody) then
            eye = viewerBody == viewer and viewer:EyePos() or viewerBody:WorldSpaceCenter()
            forward = viewer:EyeAngles():Forward()
            viewDot = math.cos(math.rad(viewer:GetFOV() * 0.5))
        end

        for ply, entry in pairs(teammates) do
            if ply == viewer then continue end
            local state = previous[ply] or {}
            local inContact = eye and HasContact(viewer, eye, forward, viewDot, entry)
            local condition = ObserveCondition(state, entry, inContact, now)
            if condition ~= state.condition then changes[#changes + 1] = {ply:UserID(), condition} end
            state.condition = condition
            current[ply] = state
        end
        observations[viewer] = current

        if #changes == 0 then continue end
        net.Start(statusMessage)
        net.WriteUInt(#changes, 16)
        for _, change in ipairs(changes) do
            net.WriteUInt(change[1], 32)
            net.WriteString(change[2])
        end
        net.Send(viewer)
    end
end

timer.Create("CatatoniaAoMCoopHUD", 0.25, 0, UpdateHUD)
local function ClearKeyCarrier(ply)
    mapKeys[ply] = nil
    ply:SetNWBool("CatatoniaAoMDoorKey", false)
    UpdateHUD(ply)
end
hook.Add("PlayerDeath", "CatatoniaAoMCoopHUD", ClearKeyCarrier)
hook.Add("PlayerSilentDeath", "CatatoniaAoMCoopHUD", ClearKeyCarrier)

hook.Add("PostCleanupMap", "CatatoniaAoMCoopHUD", function()
    mapKeys = {}
    UpdateHUD()
end)

hook.Add("SetupPlayerVisibility", "CatatoniaAoMKeyCarrier", function(viewer)
    local round = CurrentRound()
    if not round or round.name ~= "aom_coop" or viewer:Team() == TEAM_SPECTATOR then return end
    for _, carrier in player.Iterator() do
        if carrier == viewer or carrier:Team() == TEAM_SPECTATOR or not carrier:Alive()
            or not carrier:GetNWBool("CatatoniaAoMDoorKey") then continue end
        local body = GetBody(carrier)
        if not body:TestPVS(viewer) then AddOriginToPVS(body:WorldSpaceCenter()) end
    end
end)

hook.Add("PlayerDisconnected", "CatatoniaAoMCoopHUD", function(ply)
    observations[ply] = nil
    deathTimes[ply] = nil
    mapKeys[ply] = nil
end)
