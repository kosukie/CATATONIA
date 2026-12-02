local dossier = CatatoniaDossier
local directory = "catatonia_dossier"
local map = game.GetMap()
local records = {}
local dirty = {}
local roundSerial = 0
local activeMode

file.CreateDir(directory)
util.AddNetworkString(dossier.Network)

local function PlayerKey(ply)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    if ply:IsBot() then return "bot_" .. ply:UserID() end
    local id = ply:SteamID64()
    if id and id ~= "0" and id:match("^%d+$") then return id end
end

local function Save(key)
    if not dirty[key] then return end
    if key:match("^%d+$") then
        local path = directory .. "/" .. key
        local json = util.TableToJSON(records[key])
        if not file.Write(path .. ".pending.json", json) or not file.Write(path .. ".json", json) then return end
        file.Delete(path .. ".pending.json")
    end
    dirty[key] = nil
end

local function Load(key)
    if not records[key] then
        local path = directory .. "/" .. key
        local pending = key:match("^%d+$") and file.Read(path .. ".pending.json", "DATA")
        local json = key:match("^%d+$") and file.Read(path .. ".json", "DATA")
        local data = (pending and util.JSONToTable(pending)) or (json and util.JSONToTable(json)) or {}
        data.crime = data.crime or {}
        data.crime.cigarettes = nil
        data.duty = data.duty or {}
        data.maps = data.maps or {}
        data.aomMaps = data.aomMaps or {}
        data.aom = data.aom or {}
        data.weapons = data.weapons or {}
        data.burned = tonumber(data.burned) or 0
        records[key] = data
    end
    return records[key], key
end

local function Record(ply)
    local key = PlayerKey(ply)
    if key then return Load(key) end
end

local function ActiveMode()
    if not zb or zb.ROUND_STATE ~= 1 then return end
    if not activeMode then
        local round = CurrentRound()
        activeMode = round and round.name
    end
    return activeMode
end

local function IsCity()
    local mode = ActiveMode()
    return mode and mode ~= "aom_coop" and mode ~= "coop"
end

local function Increment(ply, section, field, amount)
    local data, key = Record(ply)
    if not data then return end
    local values = data[section]
    values[field] = (values[field] or 0) + (amount or 1)
    dirty[key] = true
end

function dossier.Count(ply, field, amount)
    if IsCity() then Increment(ply, "crime", field, amount) end
end

hook.Remove("CatatoniaCigaretteConsumed", "CatatoniaDossierCigarette")

function dossier.VisitAoM(ply)
    local data, key = Record(ply)
    if not data or (data.visited and data.lastAoM == map and data.lastWasAoM) then return end
    data.visited = true
    data.lastAoM = map
    data.lastWasAoM = true
    ply:SetNWInt("CatatoniaArchiveRevision", ply:GetNWInt("CatatoniaArchiveRevision") + 1)
    dirty[key] = true
    Save(key)
end

local function Flush()
    for key in pairs(dirty) do Save(key) end
end

local function TrackSightings()
    local mode = ActiveMode()
    if not mode or mode == "coop" then return end
    local archive = mode == "aom_coop"
    for _, ply in player.Iterator() do
        if not ply:Alive() or ply:Team() == TEAM_SPECTATOR then continue end
        local data, key = Record(ply)
        if not data then continue end
        local maps = archive and data.aomMaps or data.maps
        maps[map] = (maps[map] or 0) + 10
        if archive then data.lastAoM = map else data.lastCity = map end
        data.lastWasAoM = archive
        dirty[key] = true
    end
end

timer.Create("CatatoniaDossierSightings", 10, 0, TrackSightings)
timer.Create("CatatoniaDossierSave", 30, 0, Flush)
hook.Add("ShutDown", "CatatoniaDossierSave", Flush)
hook.Add("PlayerInitialSpawn", "CatatoniaDossierLoad", function(ply)
    local round = CurrentRound()
    if round and round.name == "aom_coop" then dossier.VisitAoM(ply) end
end)
hook.Add("PlayerDisconnected", "CatatoniaDossierSave", function(ply)
    local key = PlayerKey(ply)
    if not key then return end
    Save(key)
    if not dirty[key] then records[key] = nil end
end)

local officerClasses = {
    police = "Police",
    swat = "SWAT",
    nationalguard = "National Guard",
    metrocop = "Metrocop"
}
local officerRoles = {
    ["police officer"] = "Police",
    ["law enforcement"] = "Police",
    ["swat"] = "SWAT",
    ["swat operative"] = "SWAT",
    ["swat sniper"] = "SWAT",
    ["national guard"] = "National Guard",
    ["metrocop"] = "Metrocop"
}

hook.Add("ZB_GettingRole", "CatatoniaDossierOfficerRole", function(ply, name)
    if not IsValid(ply) then return end
    ply.CatatoniaDossierOfficerRole = isstring(name) and officerRoles[name:lower()] or nil
end)

local function OfficerUnit(ply)
    if not IsValid(ply) or not ply:IsPlayer() then return end
    local unit = officerClasses[(ply.PlayerClassName or ""):lower()] or ply.CatatoniaDossierOfficerRole
    if unit then return unit end
    if ActiveMode() ~= "hmcd" or ply.isTraitor then return end

    -- Homicide can identify the response forces via the spawn flag or the actual uniform model.
    local model = (ply:GetModel() or ""):lower()
    if model:find("^models/dejtriyev/enhancednatguard/") then return "National Guard" end
    if model == "models/css_seb_swat/css_swat.mdl" then return "SWAT" end
    if model == "models/player/police.mdl" then return "Metrocop" end
    if ply.isPolice or model:find("^models/monolithservers/mpd/") then return "Police" end
end

local function OnDuty(ply)
    return ply.CatatoniaDossierDuty == roundSerial and OfficerUnit(ply) ~= nil and IsCity()
end

local function IsFirearm(weapon)
    return IsValid(weapon) and weapon:IsWeapon() and weapon:GetMaxClip1() > 0
        and weapon:GetPrimaryAmmoType() >= 0 and weapon:GetClass() ~= "weapon_taser"
        and (weapon.ishgwep or weapon:IsScripted() == false)
end

hook.Add("ZB_EndRound", "CatatoniaDossierDuty", function()
    roundSerial = roundSerial + 1
    activeMode = nil
    table.Empty(aoMStarters)
end)

hook.Add("PlayerSpawn", "CatatoniaDossierDuty", function(ply)
    ply.CatatoniaDossierDuty = nil
    ply.CatatoniaDossierDamage = nil
    ply.CatatoniaDossierOfficerRole = nil
    timer.Simple(0, function()
        if not IsValid(ply) or not ply:Alive() or ply:Team() == TEAM_SPECTATOR then return end
        local mode = ActiveMode()
        if not mode or mode == "coop" then return end
        local data, key = Record(ply)
        if not data then return end
        if mode == "aom_coop" then data.lastAoM = map else data.lastCity = map end
        data.lastWasAoM = mode == "aom_coop"
        dirty[key] = true
    end)
end)

function dossier.BeginDuty(ply)
    local key = PlayerKey(ply)
    if not key or not IsCity() or not OfficerUnit(ply) or ply.CatatoniaDossierDuty == roundSerial then return end
    ply.CatatoniaDossierDuty = roundSerial
    Increment(ply, "duty", "deployments")
    for _, weapon in ipairs(ply:GetWeapons()) do
        if IsFirearm(weapon) then
            weapon.CatatoniaDossierIssued = key
            weapon.CatatoniaDossierIssueRound = roundSerial
        end
    end
end

local function Armed(ply)
    for _, weapon in ipairs(ply:GetWeapons()) do
        if IsFirearm(weapon) or weapon.IsMelee or weapon.Base == "weapon_melee" then return true end
    end
    return false
end

local function Criminal(ply)
    if OfficerUnit(ply) or ply:Team() == TEAM_SPECTATOR then return false end
    local mode = ActiveMode()
    return (mode == "hmcd" and ply.isTraitor == true)
        or (mode == "criresp" and ply:Team() == 1)
end

hook.Add("WeaponEquip", "CatatoniaDossierServiceWeapon", function(weapon, ply)
    local key = weapon.CatatoniaDossierIssued
    if not key or weapon.CatatoniaDossierIssueRound ~= roundSerial or not Criminal(ply) then return end
    weapon.CatatoniaDossierIssued = nil
    local data = Load(key)
    data.duty.lost = (data.duty.lost or 0) + 1
    dirty[key] = true
end)

local function PlayerOwner(ent)
    if not IsValid(ent) then return end
    if ent:IsPlayer() then return ent end
    local org = ent.organism
    local owner = org and org.owner
    if IsValid(owner) and owner:IsPlayer() then return owner end
    owner = ent:GetOwner()
    if IsValid(owner) and owner:IsPlayer() then return owner end
end

function dossier.AoMEnemyKilled(source)
    if ActiveMode() ~= "aom_coop" then return end
    local ply = PlayerOwner(source)
    if ply and ply:Team() ~= TEAM_SPECTATOR then Increment(ply, "aom", "kills") end
end

local function WeaponClass(weapon, inflictor, attacker)
    if IsValid(weapon) and weapon:IsWeapon() then return weapon:GetClass() end
    if IsValid(inflictor) and inflictor ~= attacker then return inflictor:GetClass() end
    weapon = attacker:GetActiveWeapon()
    return IsValid(weapon) and weapon:GetClass()
end

hook.Add("HomigradDamage", "CatatoniaDossierDamage", function(_, info, _, ent)
    if not IsCity() then return end
    local victim = PlayerOwner(ent)
    local attacker = PlayerOwner(info:GetAttacker())
    local damage = info:GetDamage()
    if not victim or not victim:Alive() or not attacker or attacker == victim or damage <= 0 then return end
    local onDuty = OnDuty(attacker)
    local officer = OfficerUnit(victim) ~= nil
    damage = math.min(damage, 1000)
    Increment(attacker, "crime", "damage", damage)
    victim.CatatoniaDossierDamage = {
        attacker = attacker,
        weapon = WeaponClass(info:GetWeapon(), info:GetInflictor(), attacker),
        dutyRound = onDuty and roundSerial or nil,
        officer = officer,
        armed = onDuty and Armed(victim),
        time = CurTime()
    }
    if onDuty and officer then
        Increment(attacker, "duty", "friendlyDamage", damage)
    end
end)

hook.Add("PlayerDeath", "CatatoniaDossierOffences", function(victim, inflictor, source)
    local mode = ActiveMode()
    if not mode or mode == "coop" then return end
    local data, key = Record(victim)
    if data then
        if mode == "aom_coop" then data.lastAoM = map else data.lastCity = map end
        data.lastWasAoM = mode == "aom_coop"
        dirty[key] = true
    end
    if not IsCity() then return end
    if OnDuty(victim) then Increment(victim, "duty", "deaths") end
    local last = victim.CatatoniaDossierDamage
    if last and CurTime() - last.time > 45 then last = nil end
    local attacker = PlayerOwner(source)
    if last and (not attacker or (attacker == victim and victim.organism and not victim.organism.alive)) then
        attacker = last.attacker
    end
    if not IsValid(attacker) or attacker == victim then return end

    Increment(attacker, "crime", "kills")
    local finalHit = last and last.attacker == attacker and last
    local weapon = finalHit and finalHit.weapon
        or WeaponClass(nil, inflictor, attacker)
    if weapon then Increment(attacker, "weapons", weapon) end
    local onDuty = OnDuty(attacker)
    if finalHit then onDuty = finalHit.dutyRound == roundSerial end
    if not onDuty then return end
    if OfficerUnit(victim) or (finalHit and finalHit.officer) then
        Increment(attacker, "duty", "friendlyKills")
    elseif not Criminal(victim) and not Armed(victim) and not (finalHit and finalHit.armed) then
        Increment(attacker, "duty", "excessive")
    end
end)

hook.Add("EntityFireBullets", "CatatoniaDossierShots", function(ent)
    if not ent:IsPlayer() then return end
    local weapon = ent:GetActiveWeapon()
    if IsValid(weapon) and weapon.ishgwep then return end
    dossier.Count(ent, "shots")
end)

function dossier.Injury(info, org, field)
    local victim = org.owner
    local attacker = PlayerOwner(info:GetAttacker())
    if IsValid(victim) and victim:IsPlayer() and victim:Alive() and attacker and attacker ~= victim then
        dossier.Count(attacker, field)
    end
end

hook.Add("ZB_InventoryOpened", "CatatoniaDossierCorpseSearch", function(ply, ent)
    if not ent.CatatoniaDossierCorpse then return end
    ent.CatatoniaDossierSearchers = ent.CatatoniaDossierSearchers or {}
    local key = PlayerKey(ply)
    if not key or ent.CatatoniaDossierSearchers[key] then return end
    ent.CatatoniaDossierSearchers[key] = true
    dossier.Count(ply, "searches")
end)

hook.Add("ItemsTransfered", "CatatoniaDossierCorpse", function(_, ragdoll)
    ragdoll.CatatoniaDossierCorpse = true
end)

local damagedBreakables = {}
local countedBreakables = {}

local function IsGlass(ent)
    if ent:GetClass() == "func_breakable_surf" or ent:GetMaterialType() == MAT_GLASS then return true end
    local surfaces = ent:GetBrushSurfaces()
    return surfaces and surfaces[1] and surfaces[1]:GetMaterial():GetName():find("glass", 1, true) ~= nil
end

local function TrackGlass(ent)
    if ent.CatatoniaDossierGlassOutput then return end
    ent.CatatoniaDossierGlassOutput = true
    ent:Fire("AddOutput", "OnBreak !self:FireUser4:catatonia_dossier_glass:0:1")
end

hook.Add("OnEntityCreated", "CatatoniaDossierGlass", function(ent)
    if ent:GetClass() ~= "func_breakable_surf" then return end
    timer.Simple(0, function()
        if IsValid(ent) then TrackGlass(ent) end
    end)
end)

hook.Add("InitPostEntity", "CatatoniaDossierGlass", function()
    for _, ent in ipairs(ents.FindByClass("func_breakable_surf")) do TrackGlass(ent) end
end)

hook.Add("EntityTakeDamage", "CatatoniaDossierBreakableOwner", function(ent, info)
    local class = ent:GetClass()
    if class ~= "func_breakable" and class ~= "func_breakable_surf" and class ~= "func_physbox" then return end
    if not IsCity() then return end
    damagedBreakables[ent:EntIndex()] = {attacker = PlayerOwner(info:GetAttacker()), glass = IsGlass(ent), time = CurTime()}
end)

local function CountBreak(attacker, ent, index, glass)
    attacker = PlayerOwner(attacker)
    if not attacker or not IsCity() or not index or index <= 0 then return end
    if countedBreakables[index] == CurTime() or (IsValid(ent) and ent.CatatoniaDossierBroken) then return end
    countedBreakables[index] = CurTime()
    if IsValid(ent) then
        ent.CatatoniaDossierBroken = true
        glass = glass or IsGlass(ent)
    end
    dossier.Count(attacker, glass and "glass" or "objects")
end

hook.Add("PropBreak", "CatatoniaDossierProperty", function(attacker, ent)
    CountBreak(attacker, ent, ent:EntIndex())
end)

hook.Add("AcceptInput", "CatatoniaDossierGlass", function(ent, input, activator, caller, value)
    if value ~= "catatonia_dossier_glass" or input:lower() ~= "fireuser4" or caller ~= ent
        or ent:GetClass() ~= "func_breakable_surf" then return end
    local damage = damagedBreakables[ent:EntIndex()]
    local attacker = PlayerOwner(activator)
    if not attacker and damage and CurTime() - damage.time <= 1 then attacker = damage.attacker end
    CountBreak(attacker, ent, ent:EntIndex(), true)
end)

gameevent.Listen("break_breakable")
hook.Add("break_breakable", "CatatoniaDossierProperty", function(event)
    local index = tonumber(event.entindex)
    local userid = tonumber(event.userid)
    if not index then return end
    local damage = damagedBreakables[index]
    damagedBreakables[index] = nil
    if damage and CurTime() - damage.time > 1 then damage = nil end
    local attacker = userid and userid > 0 and Player(userid)
    CountBreak(IsValid(attacker) and attacker or damage and damage.attacker, Entity(index), index,
        (damage and damage.glass) or tonumber(event.material) == 1)
end)

function dossier.DoorBroken(ent, attacker)
    if ent.CatatoniaDossierBroken then return end
    ent.CatatoniaDossierBroken = true
    dossier.Count(PlayerOwner(attacker), "doors")
end

function dossier.BreakableBlasted(ent, attacker)
    if not IsCity() then return end
    damagedBreakables[ent:EntIndex()] = {attacker = PlayerOwner(attacker), glass = IsGlass(ent), time = CurTime()}
end

hook.Add("PostCleanupMap", "CatatoniaDossierProperty", function()
    table.Empty(damagedBreakables)
    table.Empty(countedBreakables)
end)

local function Highest(values)
    local best, highest = "", 0
    for key, value in pairs(values) do
        if value > highest or (value == highest and key < best) then best, highest = key, value end
    end
    return best, highest
end

local function Appearance(ply)
    local attachments = {}
    local worn = ply:GetNetVar("Accessories")
    for _, id in pairs(istable(worn) and worn or {}) do
        local item = hg.Accessories and hg.Accessories[id]
        if item and (item.placement == "head" or item.placement == "face") then
            attachments[#attachments + 1] = id
        end
    end
    table.sort(attachments)

    local model = ply:GetModel() or ""
    local groups, materials = {}, {}
    for _, group in ipairs(ply:GetBodyGroups()) do
        local value = ply:GetBodygroup(group.id)
        if value ~= 0 then groups[tostring(group.id)] = value end
    end
    for i, _ in ipairs(ply:GetMaterials()) do
        local material = ply:GetSubMaterial(i - 1)
        if material and material ~= "" then materials[tostring(i - 1)] = material end
    end
    local clothes = {}
    local current = ply.CurAppearance
    local models = hg.Appearance.PlayerModels
    local preset = current and (models[1][current.AModel] or models[2][current.AModel])
    if model:lower() == dossier.DavidModel then
        clothes.outfit = "Hooded sweatshirt"
    elseif preset and preset.mdl == model then
        local styles = hg.Appearance.Clothes[preset.sex and 2 or 1]
        for slot in pairs(preset.submatSlots) do
            local style = current.AClothes and current.AClothes[slot]
            if styles[style] then clothes[slot] = style end
        end
    else
        clothes.uniform = OfficerUnit(ply)
    end

    return {
        model = model,
        skin = ply:GetSkin(),
        groups = groups,
        materials = materials,
        attachments = attachments,
        clothes = clothes,
        david = model:lower() == dossier.DavidModel
    }
end

local function SendRecord(viewer, subject, burned)
    local data, key = Record(subject)
    if not data then return end
    local endings = dossier.GetAoMEndings(subject)
    local city, cityTime = Highest(data.maps)
    local aom, aomTime = Highest(data.aomMaps)
    local appearance = Appearance(subject)
    local packed = util.Compress(util.TableToJSON({
        id = key,
        name = appearance.david and "DAVID LEATHERHOFF" or subject:GetNWString("PlayerName", subject:Nick()),
        status = not subject:Alive() and "DECEASED" or subject:GetNetVar("handcuffed", false) and "IN CUSTODY" or "AT LARGE",
        crime = data.crime,
        duty = data.duty,
        favorite = Highest(data.weapons),
        most = aomTime > cityTime and aom or city,
        last = data.lastWasAoM and data.lastAoM or data.lastCity or data.lastAoM,
        visited = data.visited == true or endings ~= 0,
        aom = {
            last = data.lastAoM,
            most = aom ~= "" and aom or data.lastAoM,
            runs = dossier.GetAoMCampaignRuns(subject),
            kills = data.aom.kills or 0
        },
        endings = endings,
        burned = data.burned,
        appearance = appearance
    }))
    if not packed or #packed > 4096 then return end
    net.Start(dossier.Network)
    net.WriteBool(burned == true)
    net.WriteUInt(#packed, 13)
    net.WriteData(packed, #packed)
    net.Send(viewer)
end

net.Receive(dossier.Network, function(length, ply)
    if length ~= 1 and length ~= 1 + MAX_EDICT_BITS then return end
    local now = RealTime()
    if net.ReadBool() then
        if length ~= 1 or (ply.CatatoniaDossierBurnAt or 0) > now then return end
        local data, key = Record(ply)
        if not data then return end
        ply.CatatoniaDossierBurnAt = now + dossier.RequestDelay
        data.crime, data.weapons = {}, {}
        data.burned = data.burned + 1
        dirty[key] = true
        Save(key)
        SendRecord(ply, ply, true)
        return
    end

    if length ~= 1 + MAX_EDICT_BITS or (ply.CatatoniaDossierRequestAt or 0) > now then return end
    ply.CatatoniaDossierRequestAt = now + dossier.RequestDelay
    local subject = net.ReadEntity()
    if not PlayerKey(subject) then return end
    if subject ~= ply and ply:GetNetVar("disappearance") then return end
    local mode = CurrentRound()
    if subject ~= ply and mode and mode.name == "fear" and not subject:Alive() then return end
    SendRecord(ply, subject)
end)
