if not zb.IsAoMMap() then return end

local MODE = MODE
local speedMultiplier = 0.54
local attackPause = 0.65
local damageMultiplier = 1.125
local meleeDamageCap = 18
local meleeComboWindow = 2.5
local awarenessRadiusSqr = 275 * 275
local nextAwarenessCheck = 0
local aiDisabled = GetConVar("ai_disabled")
local ignorePlayers = GetConVar("ai_ignoreplayers")
local monsters = {}
local lastMeleeHit = setmetatable({}, {__mode = "k"})

local function IsAoMMonster(ent)
    return IsValid(ent) and ent:IsNPC() and string.StartWith(ent:GetClass(), "npc_vj_aom_")
end

hook.Add("OnNPCKilled", "CatatoniaDossierAoMEnemies", function(npc, attacker)
    if CatatoniaDossier and IsAoMMonster(npc) then CatatoniaDossier.AoMEnemyKilled(attacker) end
end)

local function TrackMonster(npc)
    if not IsValid(npc) or not npc:IsNPC() or monsters[npc] then return end
    local aom = IsAoMMonster(npc)
    if not npc.IsVJBaseSNPC and not aom then return end
    local state = {aom = aom}
    monsters[npc] = state

    npc.SightAngle = math.max(npc.SightAngle or 0, 240)
    if npc.SetFOV then npc:SetFOV(npc.SightAngle) end
    if npc.IsVJBaseSNPC then npc.FindEnemy_UseSphere = true end
    if not aom then return end

    -- The bosses and the hellhound read these attack values directly during combat.
    for _, key in ipairs({"MeleeAttackDamage", "LeapAttackDamage", "Dmg_Hands", "Dmg_Axe", "HellhoundDamage"}) do
        if isnumber(npc[key]) then npc[key] = npc[key] * damageMultiplier end
    end

    for _, key in ipairs({"Aerial_FlyingSpeed_Calm", "Aerial_FlyingSpeed_Alerted",
        "Aquatic_SwimmingSpeed_Calm", "Aquatic_SwimmingSpeed_Alerted"}) do
        if isnumber(npc[key]) then npc[key] = npc[key] * speedMultiplier end
    end

    local stopAttacks = npc.StopAttacks
    if not isfunction(stopAttacks) then return end

    function npc:StopAttacks(...)
        local wasAttacking = self.AttackType
        stopAttacks(self, ...)
        if wasAttacking and not self.AttackType then state.attackReady = CurTime() + attackPause end
    end

    for _, key in ipairs({"OnMeleeAttack", "OnRangeAttack", "OnLeapAttack"}) do
        local original = npc[key]
        npc[key] = function(self, status, ...)
            if status == "PreInit" and (state.attackReady or 0) > CurTime() then return true end
            if original then return original(self, status, ...) end
        end
    end
end

hook.Add("OnEntityCreated", "AoMCoopMonsters", function(ent)
    if not ent:IsNPC() and not string.StartWith(ent:GetClass(), "npc_") then return end
    timer.Simple(0, function() TrackMonster(ent) end)
end)

local function TrackMapMonsters()
    for _, npc in ipairs(ents.GetAll()) do TrackMonster(npc) end
end

hook.Add("InitPostEntity", "AoMCoopMonsters", TrackMapMonsters)
hook.Add("PostCleanupMap", "AoMCoopMonsters", TrackMapMonsters)

local function NearbySurvivors()
    local candidates = {}
    for _, ply in player.Iterator() do
        if not ply:Alive() or ply:Team() == TEAM_SPECTATOR or ply:IsFlagSet(FL_NOTARGET) or ply.VJ_IsControllingNPC then continue end

        local rag = IsValid(ply.FakeRagdoll) and ply.FakeRagdoll
        local body = rag or ply
        -- Z-City forwards damage on this NPC target to the downed player's ragdoll.
        local enemy = rag and IsValid(rag.bull) and rag.bull or ply
        candidates[#candidates + 1] = {ply = ply, body = body, enemy = enemy, center = body:WorldSpaceCenter()}
    end
    return candidates
end

local function RefreshNearbyEnemy(npc, candidates)
    if npc.Dead or npc:Health() <= 0 or npc.EnemyDetection == false or npc.VJ_IsBeingControlled
        or (VJ_BEHAVIOR_PASSIVE_NATURE and npc.Behavior == VJ_BEHAVIOR_PASSIVE_NATURE)
        or npc:GetNPCState() == NPC_STATE_SCRIPT then return end

    local previous, closest = npc:GetEnemy(), awarenessRadiusSqr
    local eye = npc:EyePos()
    local selected
    for _, candidate in ipairs(candidates) do
        local distance = eye:DistToSqr(candidate.center)
        if distance > awarenessRadiusSqr or (distance > closest and candidate.enemy ~= previous) then continue end

        local disposition = npc.CheckRelationship and npc:CheckRelationship(candidate.ply) or npc:Disposition(candidate.ply)
        if disposition ~= D_HT then continue end
        local trace = util.TraceLine({
            start = eye, endpos = candidate.center, mask = MASK_SHOT,
            filter = {npc, candidate.body, candidate.ply, candidate.enemy}
        })
        if trace.Hit then continue end

        selected, closest = candidate, distance
        if candidate.enemy == previous then break end
    end
    if not selected then return end

    local enemy = selected.enemy
    if enemy ~= previous then
        if npc.ForceSetEnemy then
            npc:ForceSetEnemy(enemy, false)
        elseif npc.VJ_DoSetEnemy then
            npc:VJ_DoSetEnemy(enemy, false)
        else
            npc:SetEnemy(enemy)
        end
    end
    npc:UpdateEnemyMemory(enemy, selected.body:GetPos())
end

hook.Add("Think", "AoMCoopMovement", function()
    local candidates
    if CurTime() >= nextAwarenessCheck then
        nextAwarenessCheck = CurTime() + 0.25
        if not (aiDisabled and aiDisabled:GetBool()) and not (ignorePlayers and ignorePlayers:GetBool()) then
            candidates = NearbySurvivors()
        end
    end

    for npc, state in pairs(monsters) do
        if not IsValid(npc) then
            monsters[npc] = nil
            continue
        end

        if candidates then RefreshNearbyEnemy(npc, candidates) end
        if not state.aom then continue end

        local rate = npc:GetPlaybackRate()
        local groundSpeed = npc:GetInternalVariable("m_flGroundSpeed")
        local flying = npc.MovementType == VJ_MOVETYPE_AERIAL
        local moving = npc:IsMoving() or (flying and npc:GetVelocity():LengthSqr() > 1)
        if npc.Dead or npc.AttackType or npc:GetNPCState() == NPC_STATE_SCRIPT or not moving or rate <= 0 then
            if rate == state.appliedRate then npc:SetPlaybackRate(state.originalRate) end
            if state.appliedSpeed and groundSpeed == state.appliedSpeed then
                npc:SetSaveValue("m_flGroundSpeed", state.originalSpeed)
            end
            state.appliedRate, state.appliedSpeed = nil, nil
            continue
        end

        if rate ~= state.appliedRate then
            state.originalRate = rate
            npc:SetPlaybackRate(rate * speedMultiplier)
            state.appliedRate = npc:GetPlaybackRate()
        end
        -- Source's ground motor reads this field separately from the animation rate.
        if not flying and isnumber(groundSpeed) and groundSpeed > 0 and groundSpeed ~= state.appliedSpeed then
            state.originalSpeed = groundSpeed
            npc:SetSaveValue("m_flGroundSpeed", groundSpeed * speedMultiplier)
            state.appliedSpeed = npc:GetInternalVariable("m_flGroundSpeed")
        end
    end
end)

function MODE:BalanceMonsterDamage(ent, dmgInfo)
    local victim = ent:IsPlayer() and ent or hg.RagdollOwner(ent)
    if not IsValid(victim) or not victim:Alive() then return end

    local attacker, inflictor = dmgInfo:GetAttacker(), dmgInfo:GetInflictor()
    local projectile = IsValid(inflictor) and string.StartWith(inflictor:GetClass(), "obj_vj_aom_")
    if not IsAoMMonster(attacker) and not projectile then return end

    local damage = dmgInfo:GetDamage()
    if damage <= 0 then return end
    dmgInfo:SetDamage(math.Clamp(damage * 0.7, 2, projectile and 12 or meleeDamageCap))
    if not dmgInfo:IsDamageType(DMG_BULLET + DMG_BUCKSHOT) then
        local damageType = DMG_SLASH
        if not projectile then
            local now = CurTime()
            local previous = lastMeleeHit[victim]
            lastMeleeHit[victim] = now
            if not previous or now - previous > meleeComboWindow then damageType = DMG_CLUB end
        end
        dmgInfo:SetDamageType(damageType)
        if damageType == DMG_SLASH and IsValid(inflictor) then inflictor.slash = true end
    end
    local force = dmgInfo:GetDamageForce()
    if force:LengthSqr() > 4000000 then dmgInfo:SetDamageForce(force:GetNormalized() * 2000) end
end

hook.Add("PlayerSpawn", "AoMCoopMeleeCombo", function(ply)
    lastMeleeHit[ply] = nil
end)

hook.Add("PreHomigradDamageBulletBleedAdd", "AoMCoopMeleeCombo", function(_, _, dmgInfo, _, _, _, _, wound)
    if dmgInfo:IsDamageType(DMG_CLUB) and IsAoMMonster(dmgInfo:GetAttacker()) then
        wound.bleed = 0
    end
end)
