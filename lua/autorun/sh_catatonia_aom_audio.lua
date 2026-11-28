if SERVER then AddCSLuaFile() end

local convarName = "catatonia_aom_sfx"
local preferenceMessage = "CatatoniaAoMSFXPreference"
local soundMessage = "CatatoniaAoMSFXSound"
local hookID = "CatatoniaAoMSFX"

local firearmGroups = {}
local function mapWeapons(group, classes)
    for class in classes:gmatch("%S+") do
        firearmGroups["weapon_" .. class] = group
    end
end

mapWeapons("beretta", "m9beretta px4beretta pl15 p22 hk_usp fn45 browninghp m1911 m45 deagle tokarev hg_type59_tpik")
mapWeapons("glock", "glock17 glock18c glock26 cz75 cz75a makarov mp-80 osapb zoraki")
mapWeapons("revolver", "revolver2 revolver357")
mapWeapons("shotgun", "doublebarrel doublebarrel_short toz106 m4super m590a1 remington870 remington870_roullet spas12 saiga12 xm1014 ks23")
mapWeapons("uzi", "uzi ab10 mac11 tec9 skorpion pm9 tmp")
mapWeapons("mp5", "mp5 mp7 p90 vector colt9mm ac556 mini14 ar15 m4a1 m16a2 hk416 sg552 ak74 ak74u ak200 ak203 akm akmwreked draco dracovska asval ash12 sks vpo136 vpo209 sok94 ruger mosin kar98 winchester svd sr25 m98b rpk m249 hk21 pkm m60")

local meleeGroups = {
    weapon_buck200knife = "knife",
    weapon_pocketknife = "knife",
    weapon_sogknife = "knife",
    weapon_hg_axe = "axe",
    weapon_hatchet = "axe",
    weapon_tomahawk = "axe",
    weapon_leadpipe = "pipe",
    weapon_hammer = "hammer",
    weapon_hg_sledgehammer = "hammer"
}

local surfaces = {
    concrete = "concrete", tile = "concrete",
    metal = "metal", metalgrate = "metal", duct = "metal", ladder = "metal", chainlink = "metal",
    wood = "wood", woodpanel = "wood",
    dirt = "dirt", gravel = "dirt", sand = "dirt", grass = "dirt", mud = "dirt",
    slosh = "water", water = "water", wade = "wade"
}

local function normalize(name)
    return isstring(name) and name:lower():gsub("^[%)%^%*#@]+", "") or ""
end

local function matches(value, original, sample)
    local name = normalize(value)
    return name ~= "" and (name == original or name == sample)
end

local function reloadRole(weapon, group, original, sample)
    local name = (sample:match("([^/]+)%.[^%.]+$") or original):gsub("[_%-]", "")
    local shell = name:find("shellinsert", 1, true) or name:find("breechload", 1, true)
    local pump = name:find("pump", 1, true) or name:find("forearmforward", 1, true)
        or name:find("breechclose", 1, true) or name:find("shotguncock", 1, true)
    if group == "shotgun" then
        if shell or matches(weapon.ReloadSound, original, sample) then return "insert" end
        if pump or matches(weapon.CockSound, original, sample) then return "action_forward" end
    end

    local listed = false
    for _, field in ipairs({"ReloadSoundes", "FakeReloadSounds", "FakeEmptyReloadSounds"}) do
        for _, entry in pairs(weapon[field] or {}) do
            if matches(entry, original, sample) then listed = true break end
        end
        if listed then break end
    end
    if not listed and not matches(weapon.ReloadSound, original, sample)
        and not matches(weapon.CockSound, original, sample) then return end

    if group == "revolver" then
        if name:find("reload") or name:find("speedload") or name:find("roundin") or name:find("bulletin") then return "reload" end
        return
    end
    if name:find("magout") or name:find("clipout") or name:find("magrelease") then return "magout" end
    if name:find("magin") or name:find("clipin") or name:find("maginsert") then return "magin" end
    if name:find("back") or name:find("boltpull") or name:find("slidepull") then return "action_back" end
    if name:find("forward") or name:find("release") or name:find("boltclose") or name:find("cock") then
        return group == "uzi" and "action_back" or "action_forward"
    end
end

local function soundGroup(data)
    local entity = data.Entity
    if not IsValid(entity) then return end
    local sample = normalize(data.SoundName)
    if sample == "" or sample:find("catatonia_aom_sfx/", 1, true) == 1 then return end
    if bit.band(data.Flags or 0, SND_STOP + SND_CHANGE_VOL + SND_CHANGE_PITCH) ~= 0 then return end
    local original = normalize(data.OriginalSoundName)

    if entity:IsRagdoll() then
        if sample:match("^physics/body/body_[%a_]+_impact_hard%d*%.")
            or sample:match("^physics/body/body_[%a_]+_break%d*%.")
            or sample:match("^physics/flesh/flesh_.*impact_hard%d*%.")
            or original == "flesh.impacthard" then return "body_crunch" end
        if sample:match("^physics/body/body_[%a_]+_impact_soft%d*%.")
            or sample:match("^physics/flesh/flesh_.*impact_soft%d*%.")
            or original == "flesh.impactsoft" then return "body_drop" end
    end

    local weapon
    if entity:IsPlayer() then
        local material = sample:gsub("^zcitysnd/", ""):match("^player/footsteps/([%a]+)%d+%.")
            or original:match("^player%.footstep([%a]+)$")
        if material and surfaces[material] then return surfaces[material] end
        if sample:match("^zbattle/footstep/hardbarefoot%d+%.") then return "concrete" end
        weapon = entity:GetActiveWeapon()
    elseif entity:IsWeapon() then
        weapon = entity
    end
    if not IsValid(weapon) then return end

    local class = weapon:GetClass()
    local melee = meleeGroups[class]
    if melee then
        if matches(weapon.AttackSwing, original, sample) then return melee .. "_miss" end
        if matches(weapon.AttackHitFlesh, original, sample)
            or matches(weapon.Attack2HitFlesh, original, sample) then return melee .. "_hit" end
        if matches(weapon.AttackHit, original, sample)
            or matches(weapon.Attack2Hit, original, sample) then return melee .. "_wall" end
        return
    end

    local group = firearmGroups[class]
    if group then
        local role = reloadRole(weapon, group, original, sample)
        if role then return group, role end
    end
end

local replaying = false
local function emitSample(sample, pos, entIndex, channel, volume, level, flags, pitch, dsp, filter)
    replaying = true
    local emit = oldEmitSound or EmitSound
    emit(sample, pos, entIndex, channel, volume, level, flags, pitch, dsp, filter)
    replaying = false
end

if SERVER then
    util.AddNetworkString(preferenceMessage)
    util.AddNetworkString(soundMessage)

    local enabledPlayers = {}
    net.Receive(preferenceMessage, function(_, player)
        enabledPlayers[player] = net.ReadBool() or nil
    end)
    hook.Add("PlayerDisconnected", hookID, function(player)
        enabledPlayers[player] = nil
    end)

    hook.Add("EntityEmitSound", hookID, function(data)
        if replaying or not next(enabledPlayers) then return end
        local group, role = soundGroup(data)
        if not group then return end

        local pos = data.Pos or data.Entity:GetPos()
        local originalRecipients = RecipientFilter()
        originalRecipients:AddPAS(pos)
        local replacements = {}
        for _, player in ipairs(originalRecipients:GetPlayers()) do
            if enabledPlayers[player] then
                replacements[#replacements + 1] = player
                originalRecipients:RemovePlayer(player)
            end
        end
        if #replacements == 0 then return end

        local entity = data.Entity:EntIndex()
        if originalRecipients:GetCount() > 0 then
            emitSample(data.SoundName, pos, entity, data.Channel, data.Volume, data.SoundLevel,
                data.Flags, data.Pitch, data.DSP, originalRecipients)
        end

        net.Start(soundMessage, true)
        net.WriteString(group)
        net.WriteString(role or "")
        net.WriteString(data.SoundName)
        net.WriteVector(pos)
        net.WriteUInt(entity, 16)
        net.WriteInt(data.Channel, 16)
        net.WriteFloat(data.Volume)
        net.WriteUInt(data.SoundLevel, 9)
        net.WriteUInt(data.Flags or 0, 16)
        net.WriteUInt(data.Pitch, 8)
        net.WriteUInt(data.DSP or 0, 8)
        net.Send(replacements)
        return false
    end)
    return
end

local enabled = CreateClientConVar(convarName, "0", true, false, "Optional sound pack. Covers only some Source surfaces.", 0, 1)
local audio = {}
CatatoniaAoMAudio = audio

local function mounted(path)
    return isstring(path) and file.Exists("sound/" .. path, "GAME")
end

function audio.IsInstalled()
    local pack = CATATONIA_AOM_SFX
    return istable(pack) and istable(pack.beretta) and mounted(pack.beretta.fire)
end

local function replacement(group, role)
    if not enabled:GetBool() or not audio.IsInstalled() then return end
    local entries = CATATONIA_AOM_SFX[group]
    if not istable(entries) then return end
    if role then
        if mounted(entries[role]) then return entries[role] end
    elseif #entries > 0 then
        local path = entries[math.random(#entries)]
        if mounted(path) then return path end
    end
end

function audio.GetGunshot(weapon, original)
    if weapon.Supressor then return end
    local path = replacement(firearmGroups[weapon:GetClass()], "fire")
    if not path then return end
    if istable(original) then return {path, original[2]} end
    return path
end

function audio.PlayRoundCue(state)
    local group = state == 1 and "round_start" or state == 3 and "round_end"
    local path = group and replacement(group)
    if path then surface.PlaySound(path) end
end

local function sendPreference()
    if not IsValid(LocalPlayer()) then return end
    net.Start(preferenceMessage)
    net.WriteBool(enabled:GetBool() and audio.IsInstalled())
    net.SendToServer()
end

hook.Add("InitPostEntity", hookID, sendPreference)
cvars.AddChangeCallback(convarName, sendPreference, hookID)
hook.Add("OnReloaded", hookID, sendPreference)

net.Receive(soundMessage, function()
    local group, role, original = net.ReadString(), net.ReadString(), net.ReadString()
    local pos, entity, channel = net.ReadVector(), net.ReadUInt(16), net.ReadInt(16)
    local volume, level, flags = net.ReadFloat(), net.ReadUInt(9), net.ReadUInt(16)
    local pitch, dsp = net.ReadUInt(8), net.ReadUInt(8)
    local path = replacement(group, role ~= "" and role or nil)
    emitSample(path or original, pos, entity, channel, volume, level, flags, pitch, dsp)
end)

hook.Add("EntityEmitSound", hookID, function(data)
    if replaying or not enabled:GetBool() then return end
    local group, role = soundGroup(data)
    local path = group and replacement(group, role)
    if not path then return end
    data.SoundName = path
    return true
end)
