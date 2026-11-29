if not zb.IsAoMMap() then return end

local MODE = MODE
local statusMessage = "CatatoniaAoMTeammateCondition"
local nearbyDistanceSqr = 375 ^ 2
local contactDistanceSqr = 787 ^ 2 -- Approximately 20 metres in Source units.
local contactTimeout, unseenDeathTimeout = 2, 6
local observations, deathTimes = {}, {}

util.AddNetworkString(statusMessage)

local storyItems = {hg_flashlight = true, item_flashlight_aom = true, aom_spear = true}

local function IsStoryItem(class, weapon)
    if storyItems[class] or (weapon and weapon.AoMStoryItem) then return true end
    local definition = weapons.GetStored(class) or scripted_ents.GetStored(class)
    if definition and (definition.AoMStoryItem or (definition.t and definition.t.AoMStoryItem)) then return true end
    for word in class:lower():gmatch("[a-z]+") do
        if word == "key" or word == "keycard" then return true end
    end
    return false
end

local function CountStoryItems(ply)
    if not ply:Alive() then return 0 end
    local found, count = {}, 0
    for _, weapon in ipairs(ply:GetWeapons()) do
        local class = weapon:GetClass()
        if IsStoryItem(class, weapon) then
            found[class] = true
            count = count + 1
        end
    end
    for class, item in pairs(ply:GetNetVar("Inventory", {}).Weapons or {}) do
        if item and not found[class] and IsStoryItem(class) then count = count + 1 end
    end
    return count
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
        observations, deathTimes = {}, {}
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
            local count = CountStoryItems(ply)
            if ply:GetNWInt("CatatoniaAoMStoryItems") ~= count then ply:SetNWInt("CatatoniaAoMStoryItems", count) end
        end
        local issue = MODE:GetAchievementRunIssue(ply)
        local status = issue == "" and "VALID" or issue
        if ply:GetNWString("CatatoniaAoMRunStatus") ~= status then ply:SetNWString("CatatoniaAoMRunStatus", status) end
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
hook.Add("PlayerDeath", "CatatoniaAoMCoopHUD", UpdateHUD)

hook.Add("PlayerDisconnected", "CatatoniaAoMCoopHUD", function(ply)
    observations[ply] = nil
    deathTimes[ply] = nil
end)
