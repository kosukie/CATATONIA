if engine.ActiveGamemode() ~= "zcity" then return end

CatatoniaDossier = CatatoniaDossier or {}
CatatoniaDossier.DavidModel = "models/catatonia/david_leatherhoff.mdl"
CatatoniaDossier.DavidName = "David Leatherhoff"
CatatoniaDossier.Network = "CatatoniaDossier"
CatatoniaDossier.CacheTime = 45
CatatoniaDossier.RequestDelay = 2

local hasDavidModel = file.Exists("models/catatonia/david_leatherhoff.mdl", "GAME")
if SERVER and hasDavidModel then
    hasDavidModel = util.IsValidModel(CatatoniaDossier.DavidModel)
end

local message = "Подключите CATATONIA_CONTENT, чтобы использовать скин Дэвида и материалы Полицейского досье."
local contentState = "CatatoniaContentState"

if SERVER then
    SetGlobalInt(contentState, hasDavidModel and 2 or 1)
    if not hasDavidModel and not CatatoniaDossier.ContentWarningShown then
        print("[CATATONIA] " .. message)
        CatatoniaDossier.ContentWarningShown = true
    end
else
    hook.Add("Think", "CatatoniaContentWarning", function()
        local serverState = GetGlobalInt(contentState, 0)
        if not IsValid(LocalPlayer()) or (hasDavidModel and serverState == 0) then return end
        hook.Remove("Think", "CatatoniaContentWarning")
        if hasDavidModel and serverState == 2 then return end
        if CatatoniaDossier.ContentWarningShown then return end

        notification.AddLegacy(hasDavidModel and "На сервере требуется CATATONIA_CONTENT." or message, NOTIFY_HINT, 8)
        CatatoniaDossier.ContentWarningShown = true
    end)
end

function CatatoniaDossier.HasDavidContent()
    return hasDavidModel and (SERVER or GetGlobalInt(contentState, 0) == 2)
end

if CLIENT and not hasDavidModel then
    local function ReplaceMissingDavid(ent)
        if IsValid(ent) and ent:GetModel() == CatatoniaDossier.DavidModel then
            ent:SetModel("models/player/group01/male_07.mdl")
        end
    end

    -- Other players can wear David even when this client has no copy of the model.
    hook.Add("PreRender", "CatatoniaMissingDavid", function()
        for _, ply in player.Iterator() do
            ReplaceMissingDavid(ply)
        end
    end)
    hook.Add("NetworkEntityCreated", "CatatoniaMissingDavid", ReplaceMissingDavid)
    hook.Add("NotifyShouldTransmit", "CatatoniaMissingDavid", function(ent, transmitting)
        if transmitting then ReplaceMissingDavid(ent) end
    end)
end

function CatatoniaDossier.IsDavidModel(model)
    if not isstring(model) then return false end
    model = model:lower()
    if model == CatatoniaDossier.DavidName:lower() then return true end
    if not model:find("david_leatherhoff", 1, true) then return false end
    local parts = {}
    for part in model:gmatch("[^/\\]+") do
        if part == ".." then
            parts[#parts] = nil
        elseif part ~= "." then
            parts[#parts + 1] = part
        end
    end
    return table.concat(parts, "/") == CatatoniaDossier.DavidModel
end

function CatatoniaDossier.CanUseModel(ply, model)
    if not CatatoniaDossier.IsDavidModel(model) then return true end
    if not CatatoniaDossier.HasDavidContent() then return false end
    if SERVER then return CatatoniaDossier.HasDavid(ply) end
    return IsValid(ply) and ply:GetNWBool("CatatoniaDavidUnlocked")
end

if SERVER then
    AddCSLuaFile()
    AddCSLuaFile("catatonia_dossier/cl_portrait.lua")
    AddCSLuaFile("catatonia_dossier/cl_folder.lua")
    include("catatonia_dossier/sv_aom_progress.lua")
    include("catatonia_dossier/sv_dossier.lua")
else
    include("catatonia_dossier/cl_portrait.lua")
    include("catatonia_dossier/cl_folder.lua")
end
