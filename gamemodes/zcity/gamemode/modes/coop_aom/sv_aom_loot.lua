local MODE = MODE
local rounds9mm = {"ent_ammo_9x19mmparabellum"}
local rounds357 = {"ent_ammo_.357magnum"}
local shells = {"ent_ammo_12/70gauge"}
local pistol = {"weapon_glock17"}
local shotgun = {"weapon_remington870"}
local revolver = {"weapon_revolver357"}
local knife = {"aom_kitchenknife", "cof_switchblade", "weapon_pocketknife"}
local medicalSupplies = {"weapon_bandage_sh", "weapon_bigbandage_sh", "weapon_painkillers", "weapon_medkit_sh"}
local medicalRollLimits = {50, 75, 90, 100}
local hospitalFlashlightClass = "item_flashlight_aom"
local hospitalFlashlightName = "yeeeaa"

-- Keep the port's original spear for Addiction, whose damage handler checks its weapon class.
MODE.MapLoot = {
    item_healthkit = {"weapon_medkit_sh", "weapon_bigbandage_sh"},
    item_healthvial = {"weapon_bandage_sh"},
    item_battery = medicalSupplies,
    item_suit = {"hg_flashlight"},
    weapon_crowbar = {"cof_nightstick", "aom_hammer", "weapon_hg_crowbar"},
    weapon_glock = pistol,
    weapon_pistol = pistol,
    weapon_357 = revolver,
    weapon_shotgun = shotgun,
    -- The Z-City MP5 already uses this class. A native Half-Life MP5 needs a different class.
    weapon_mp5 = {"weapon_uzi"},
    weapon_smg1 = {"weapon_mp5"},

    ammo_glockclip = rounds9mm,
    ammo_9mmclip = rounds9mm,
    ammo_mp5clip = rounds9mm,
    ammo_9mmar = rounds9mm,
    ammo_9mmbox = rounds9mm,
    ammo_357 = rounds357,
    ammo_buckshot = shells,
    item_ammo_pistol = rounds9mm,
    item_ammo_pistol_large = rounds9mm,
    item_ammo_smg1 = rounds9mm,
    item_ammo_smg1_large = rounds9mm,
    item_box_srounds = rounds9mm,
    item_box_mrounds = rounds9mm,
    item_ammo_357 = rounds357,
    item_ammo_357_large = rounds357,
    item_box_buckshot = shells,
    item_box_buckshot_large = shells,

    item_flashlight_aom = {"hg_flashlight"},
    item_battery_aom = medicalSupplies,
    item_pills_aom = medicalSupplies,
    ent_weapon_aom_knife = knife,
    weapons_aomdc_knife = knife,
    weapons_aomdc_axe = {"cof_axe", "weapon_hg_axe"},
    weapons_aomdc_hammer = {"aom_hammer", "weapon_hammer"},
    weapons_aomdc_shotgun = shotgun,
    weapons_aomdc_p228 = {"weapon_hk_usp"},
    weapons_aomdc_glock = pistol,
    weapons_aomdc_beretta = pistol,
    weapons_aomdc_deagle = {"weapon_deagle"},
    weapons_aomdc_mp5k = {"weapon_mp5"},
    weapons_aomdc_uzi = {"weapon_uzi"},
    weapons_aomdc_revolver = revolver,
    weapons_aomdc_revolver_gold = revolver,
    weapons_aomdc_revolver_gold_nolit = revolver,
    aom_p228_ammo = rounds9mm,
    aom_glock_ammo = rounds9mm,
    aom_beretta_ammo = rounds9mm,
    aom_9mmar_ammo = rounds9mm,
    aom_mp5_ammo = rounds9mm,
    aom_uzi_ammo = rounds9mm,
    aom_deagle_ammo = {"ent_ammo_.50actionexpress"},
    aom_revolver_ammo = rounds357,
    aom_shotgun_ammo = shells
}

if not zb.IsAoMMap() then return end

if game.GetMap() == "aom_hospital" or game.GetMap() == "aomdc_hospital" then
    -- Let the mounted port instantiate the pickup and run its own map outputs.
    MODE.NativeMapLoot = {[hospitalFlashlightClass] = true}
    MODE.MapLoot[hospitalFlashlightClass] = nil
end

-- Some BSP pickup names have no Lua entity in the mounted Workshop port.
for class in pairs(MODE.MapLoot) do
    if (string.StartWith(class, "aom_") or string.EndsWith(class, "_aom") or string.StartWith(class, "weapons_aomdc_")
        or string.StartWith(class, "ent_weapon_aom_")) and
        not scripted_ents.GetStored(class) and not weapons.GetStored(class) and
        not file.Exists("entities/" .. class .. "/shared.lua", "LUA") and
        not file.Exists("entities/" .. class .. ".lua", "LUA") and
        not file.Exists("weapons/" .. class .. ".lua", "LUA") then
        scripted_ents.Register({Type = "anim", Base = "base_anim"}, class)
    end
end

local lootPiles = {}
local mapGeneration = 0
local chapter = game.GetMap():gsub("^aomdc_", "aom_")
local laterWeaponLoot = chapter:match("^aom_city[3xz]$") or chapter:match("^aom_[1-4]")
local weaponLightSpawned = false

hook.Add("PreCleanupMap", "AoMCoopLoot", function()
    lootPiles = {}
    mapGeneration = mapGeneration + 1
    weaponLightSpawned = false
end)

if MODE.NativeMapLoot then
    local pending = {}

    local function IsHospitalFlashlight(item)
        return IsValid(item) and item:GetClass() == hospitalFlashlightClass
            and item:GetName() == hospitalFlashlightName
    end

    local function TransferFlashlight(ply, item, checkPickup)
        if not IsValid(ply) or not ply:IsPlayer() then return end
        local generation = mapGeneration
        if pending[ply] == generation then return end
        pending[ply] = generation

        timer.Simple(0.2, function()
            if pending[ply] == generation then pending[ply] = nil end
            if generation ~= mapGeneration or not IsValid(ply) or not ply:Alive() then return end
            local hasPortWeapon = ply:HasWeapon(hospitalFlashlightClass)
            if checkPickup and not hasPortWeapon and IsValid(item) and not item:IsEffectActive(EF_NODRAW) then return end

            local inv = ply:GetNetVar("Inventory", {})
            inv.Weapons = inv.Weapons or {}
            if hasPortWeapon then
                ply:StripWeapon(hospitalFlashlightClass)
            end
            inv.Weapons[hospitalFlashlightClass] = nil
            inv.Weapons.hg_flashlight = true
            ply:SetNetVar("Inventory", inv)
        end)
    end

    hook.Add("PlayerUse", "AoMCoopHospitalFlashlight", function(ply, item)
        -- The Workshop item's Use schedules its own removal after processing the pickup.
        if IsHospitalFlashlight(item) then TransferFlashlight(ply, item, true) end
    end)

    hook.Add("PlayerCanPickupItem", "AoMCoopHospitalFlashlight", function(ply, item)
        if IsHospitalFlashlight(item) then TransferFlashlight(ply, item, true) end
    end)

    hook.Add("WeaponEquip", "AoMCoopHospitalFlashlight", function(weapon, ply)
        if IsHospitalFlashlight(weapon) then TransferFlashlight(ply, weapon, false) end
    end)

    hook.Add("InitPostEntity", "AoMCoopHospitalFlashlight", function()
        for _, item in ipairs(ents.FindByName(hospitalFlashlightName)) do
            if IsHospitalFlashlight(item) then return end
        end
        ErrorNoHalt("[AoM Coop] aom_hospital: missing original item_flashlight_aom (yeeeaa). The hospital ambush needs the original pickup.\n")
    end)
end

local outputKeys = {oncacheinteraction = true, onplayertouch = true, onplayerpickup = true}
hook.Add("EntityKeyValue", "AoMCoopPickupOutputs", function(ent, key, value)
    key = string.lower(key):gsub("#%d+$", "")
    if not outputKeys[key] or not MODE.MapLoot[string.lower(ent:GetClass())] then return end
    ent.AoMPickupOutputs = ent.AoMPickupOutputs or {}
    local outputs = ent.AoMPickupOutputs
    outputs[key] = outputs[key] or {}

    local separator = string.find(value, "\027", 1, true) and "\027" or ","
    local target, input, parameter, delay = unpack(string.Explode(separator, value))
    if not target or target == "" or not input or input == "" then return end
    table.insert(outputs[key], {
        target = target,
        input = input,
        parameter = parameter or "",
        delay = math.max(tonumber(delay) or 0, 0)
    })
end)

local function QueuePickupActions(item, ply)
    if not IsValid(item) or not IsValid(ply) or not ply:IsPlayer() then return end
    local actions = item.AoMPickupActions
    if not actions then return end
    item.AoMPickupActions = nil

    -- The pickup can remove itself during Use. Only the named recipients are used by the timers.
    local generation = mapGeneration
    for _, action in ipairs(actions) do
        timer.Simple(0.05 + action.delay, function()
            if generation ~= mapGeneration then return end
            local activator = IsValid(ply) and ply or nil
            if action.target == "!activator" then
                if activator then activator:Fire(action.input, action.parameter, 0, activator) end
                return
            end
            for _, target in ipairs(ents.FindByName(action.target)) do
                if IsValid(target) then target:Fire(action.input, action.parameter, 0, activator) end
            end
        end)
    end
end

hook.Add("WeaponEquip", "AoMCoopPickupOutputs", QueuePickupActions)

local function SpawnLoot(class, pos, ang, name)
    local item = ents.Create(class)
    if not IsValid(item) then return end

    item.AoMLootReplacement = true
    item:SetPos(pos)
    item:SetAngles(ang)
    if name and name ~= "" then item:SetName(name) end
    item.IsSpawned = true
    item.init = true
    item:Spawn()
    if not IsValid(item) then return end
    item:Activate()
    item:SetCollisionGroup(COLLISION_GROUP_WEAPON)
    return item
end

local function AddWeaponLightLoot(weapon, pos, ang, parent)
    -- All stock routes pass the unnamed shotgun cache on aom_city2.
    local midpointCache = chapter == "aom_city2" and weapon:GetClass() == "weapon_remington870"
    if weaponLightSpawned or (not midpointCache and not laterWeaponLoot) then return end
    if not hg.CanMountAoMFlashlight or not hg.CanMountAoMFlashlight(weapon) then return end
    if not midpointCache and not (laterWeaponLoot and math.random(100) <= 15) then return end

    local light = SpawnLoot("ent_att_aom_flashlight", pos + Vector(12, 0, 8), ang)
    if not IsValid(light) then return end
    if IsValid(parent) then light:SetParent(parent) end
    weaponLightSpawned = true
end

local medicine = {
    weapon_bandage_sh = true,
    weapon_bigbandage_sh = true,
    weapon_painkillers = true,
    weapon_medkit_sh = true
}

local function FillLootPile(pile, playerCount)
    local desired = pile.consumable and math.Clamp(math.ceil(playerCount * 0.75), 2, 5)
        or math.Clamp(math.ceil(playerCount * 0.6), 1, 4)
    for _ = pile.count + 1, desired do
        local offset = VectorRand() * 12
        offset.z = math.abs(offset.z)
        local item = SpawnLoot(pile.class, pile.pos + offset, pile.angles)
        if not IsValid(item) then break end
        if IsValid(pile.parent) then item:SetParent(pile.parent) end
        if pile.ammo then item.AoMAmmoPile = pile end
        pile.count = pile.count + 1
    end
end

function MODE:RoundStartPost()
    local playerCount = player.GetCount()
    for _, pile in ipairs(lootPiles) do
        FillLootPile(pile, playerCount)
    end
end

hook.Add("PlayerInitialSpawn", "AoMCoopLoot", function(ply)
    timer.Simple(0, function()
        if IsValid(ply) and zb.ROUND_STATE == 1 then MODE:RoundStartPost() end
    end)
end)

function MODE:ReplaceMapLoot(ent)
    if not IsValid(ent) or ent.AoMLootReplaced or ent.AoMLootReplacement or IsValid(ent:GetOwner()) then return end
    local oldClass = string.lower(ent:GetClass())
    local replacements = self.MapLoot[oldClass]
    if not replacements then return end
    if oldClass == "weapon_mp5" and ent.Base == "homigrad_base" then return end

    local preferred = 1
    if replacements == medicalSupplies then
        local roll = math.random(100)
        for index, limit in ipairs(medicalRollLimits) do
            if roll <= limit then
                preferred = index
                break
            end
        end
    end

    local replacement
    for offset = 0, #replacements - 1 do
        local class = replacements[(preferred - 1 + offset) % #replacements + 1]
        if weapons.GetStored(class) or scripted_ents.GetStored(class) then
            replacement = class
            break
        end
    end
    if not replacement then return end

    local pos, ang = ent:GetPos(), ent:GetAngles()
    local name = ent:GetName()
    local item = SpawnLoot(replacement, pos, ang, name)
    if not IsValid(item) then return end
    ent.AoMLootReplaced = true
    local parent = ent:GetParent()
    if IsValid(parent) then item:SetParent(parent) end
    local phys = item:GetPhysicsObject()
    if IsValid(phys) then phys:SetVelocity(ent:GetVelocity()) end

    local outputs = ent.AoMPickupOutputs
    if outputs then
        item.AoMPickupActions = outputs.oncacheinteraction or outputs.onplayertouch or outputs.onplayerpickup
        local use = item.Use
        if not item:IsWeapon() and use then
            item.Use = function(self, ply, ...)
                QueuePickupActions(self, ply)
                return use(self, ply, ...)
            end
        end
    -- Map I/O can address named pickups, so keep them singular.
    elseif (not name or name == "") and oldClass ~= "item_flashlight_aom" then
        if item:IsWeapon() then AddWeaponLightLoot(item, pos, ang, parent) end
        local ammo = string.StartWith(replacement, "ent_ammo_")
        local consumable = ammo or medicine[replacement]
        if consumable or item:IsWeapon() then
            local pile = {
                class = replacement, pos = pos, angles = ang, parent = parent,
                count = 1, ammo = ammo, consumable = consumable
            }
            if ammo then item.AoMAmmoPile = pile end
            lootPiles[#lootPiles + 1] = pile
            if zb.ROUND_STATE == 1 then FillLootPile(pile, player.GetCount()) end
        end
    end

    SafeRemoveEntityDelayed(ent, 0)
    if (oldClass == "weapon_crowbar" or oldClass == "weapons_aomdc_axe") and scripted_ents.GetStored("hg_melee_sling") then
        local slingPos = pos + Vector(0, 0, 12)
        SpawnLoot("hg_melee_sling", slingPos, ang)
    end
end

hook.Add("OnEntityCreated", "AoMCoopMapLoot", function(ent)
    if not MODE.MapLoot[string.lower(ent:GetClass())] then return end
    timer.Simple(0, function() MODE:ReplaceMapLoot(ent) end)
end)

hook.Add("InitPostEntity", "AoMCoopMapLoot", function()
    for _, ent in ipairs(ents.GetAll()) do
        if MODE.MapLoot[string.lower(ent:GetClass())] then MODE:ReplaceMapLoot(ent) end
    end
end)
