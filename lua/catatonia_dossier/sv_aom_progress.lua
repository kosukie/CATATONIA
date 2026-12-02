local dossier = CatatoniaDossier
local directory = "catatonia_server/aom_progress"
local records, dirty = {}, {}
local finale = tonumber(game.GetMap():match("^aom_([1-4])end$"))
local cheats = GetConVar("sv_cheats")
local credited, finaleEligible = {}, false

file.CreateDir(directory)

local function SteamID(ply)
    if not IsValid(ply) or not ply:IsPlayer() or ply:IsBot() then return end
    local id = ply:SteamID64()
    if id and id ~= "0" and id:match("^%d+$") then return id end
end

local function EndingMask(value)
    if not isnumber(value) or value < 0 or value > 15 or value % 1 ~= 0 then return end
    return value
end

local function Read(path)
    local json = file.Read(path, "DATA")
    local data = json and util.JSONToTable(json)
    return istable(data) and data or {}
end

local function RunCount(value)
    if isnumber(value) and value >= 0 and value % 1 == 0 then return value end
end

local function Progress(endings, runs)
    return {endings = endings, david_unlocked = endings == 15, campaign_runs = runs}
end

local function Flush(id)
    if not dirty[id] then return true end
    local path = directory .. "/" .. id
    if not file.Write(path .. ".json", util.TableToJSON(records[id])) then return false end
    file.Delete(path .. ".pending.json")
    dirty[id] = nil
    return true
end

local function Store(id, progress)
    -- Keep the previous journal recoverable until the canonical file contains it.
    if not Flush(id) then return false end
    local json = util.TableToJSON(progress)
    if not file.Write(directory .. "/" .. id .. ".pending.json", json) then return false end
    records[id], dirty[id] = progress, true
    Flush(id)
    return true
end

local function Load(id)
    if records[id] then return records[id] end
    local path = directory .. "/" .. id
    local saved, pending = Read(path .. ".json"), Read(path .. ".pending.json")
    local savedMask, pendingMask = EndingMask(saved.endings), EndingMask(pending.endings)
    local savedRuns, pendingRuns = RunCount(saved.campaign_runs), RunCount(pending.campaign_runs)
    local endings = bit.bor(savedMask or 0, pendingMask or 0)
    local runs = math.max(savedRuns or 0, pendingRuns or 0)
    if (not savedMask and not pendingMask) or (not savedRuns and not pendingRuns) then
        local legacy = "catatonia_dossier/" .. id
        local old, oldPending = Read(legacy .. ".json"), Read(legacy .. ".pending.json")
        if not savedMask and not pendingMask then
            endings = bit.bor(EndingMask(old.endings) or 0, EndingMask(oldPending.endings) or 0)
        end
        if not savedRuns and not pendingRuns then
            runs = math.max(RunCount(istable(old.aom) and old.aom.runs) or 0,
                RunCount(istable(oldPending.aom) and oldPending.aom.runs) or 0)
        end
    end
    records[id] = Progress(endings, runs)
    if pendingMask then
        dirty[id] = true
        Flush(id)
    elseif not savedRuns and (endings ~= 0 or runs ~= 0) then
        Store(id, records[id])
    end
    return records[id]
end

local function Sync(ply, progress)
    if ply:GetNWInt("CatatoniaAoMEndings") ~= progress.endings
        or ply:GetNWInt("CatatoniaAoMCampaignRuns") ~= progress.campaign_runs then
        ply:SetNWInt("CatatoniaAoMEndings", progress.endings)
        ply:SetNWInt("CatatoniaAoMCampaignRuns", progress.campaign_runs)
        ply:SetNWInt("CatatoniaArchiveRevision", ply:GetNWInt("CatatoniaArchiveRevision") + 1)
    end
    ply:SetNWBool("CatatoniaDavidUnlocked", progress.david_unlocked)
end

function dossier.GetAoMCampaignRuns(ply)
    local id = SteamID(ply)
    return id and Load(id).campaign_runs or 0
end

function dossier.GetAoMEndings(ply)
    local id = SteamID(ply)
    return id and Load(id).endings or 0
end

function dossier.HasDavid(ply)
    local id = SteamID(ply)
    return id ~= nil and Load(id).david_unlocked == true
end

-- Older servers also mirrored the ending mask in server-side SQL achievements.
function dossier.ImportLegacyAoMEndings(ply, legacy)
    local id = SteamID(ply)
    legacy = EndingMask(legacy)
    if not id or not legacy then return end
    local current = Load(id)
    local merged = bit.bor(current.endings, legacy)
    if merged == current.endings then return end
    local progress = Progress(merged, current.campaign_runs)
    if Store(id, progress) then Sync(ply, progress) end
end

function dossier.RecordAoMEnding(ply, ending)
    local id = SteamID(ply)
    if not id or credited[id] or not finaleEligible or ending ~= finale or cheats:GetBool() then return end

    local current = Load(id)
    local endings = bit.bor(current.endings, bit.lshift(1, ending - 1))
    local progress = Progress(endings, current.campaign_runs + 1)
    if not Store(id, progress) then
        ErrorNoHalt("[AoM Coop] Could not save ending progress for " .. id .. "\n")
        return
    end
    credited[id] = true
    Sync(ply, progress)
    return endings
end

if finale then
    local function AwardFinale()
        if cheats:GetBool() then return end
        finaleEligible = true
        for _, ply in player.Iterator() do hg.achievements.RecordAoMEnding(ply, finale) end
    end

    hook.Add("InitPostEntity", "CatatoniaAoMFinale", AwardFinale)
    hook.Add("AcceptInput", "CatatoniaAoMFinale", function(ent, input, _, caller, value)
        if input:lower() == "setending" and tonumber(value) == finale
            and ent:GetClass() == "aom_stats_mgr" and ent:GetName() == "ending_stats" and ent:CreatedByMap()
            and IsValid(caller) and caller:GetClass() == "trigger_teleport"
            and caller:GetName() == "end_teleport" and caller:CreatedByMap() then
            AwardFinale()
        end
    end)
end

local function FlushAll()
    for id in pairs(dirty) do Flush(id) end
end

timer.Create("CatatoniaAoMProgressSave", 30, 0, FlushAll)
hook.Add("ShutDown", "CatatoniaAoMProgressSave", FlushAll)
hook.Add("PlayerInitialSpawn", "CatatoniaAoMProgressLoad", function(ply)
    local id = SteamID(ply)
    if not id then return end
    Sync(ply, Load(id))
    if finaleEligible then
        timer.Simple(0, function()
            if IsValid(ply) then hg.achievements.RecordAoMEnding(ply, finale) end
        end)
    end
end)
hook.Add("PlayerDisconnected", "CatatoniaAoMProgressSave", function(ply)
    local id = SteamID(ply)
    if id and Flush(id) then records[id] = nil end
end)
