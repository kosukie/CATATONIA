local MODE = MODE
local map = game.GetMap()
local hospital = "aom_hospital"
local transferPath = "coop_persistence/aom_achievement_transition.json"
local cheats = GetConVar("sv_cheats")
local cheated = cheats:GetBool()
local campaignIssue = map == hospital and "RUN NOT STARTED"
    or (map == "aomdc_hospital" and "START AT AOM_HOSPITAL" or "CHAPTER SKIPPED")
local roster
local present = {}
local finished = false

local function IsAoMCoop()
    local round = CurrentRound()
    return round and round.name == "aom_coop"
end

local function PlayerID(ply)
    if ply:IsBot() or ply:Team() == TEAM_SPECTATOR then return end
    local id = ply:SteamID64()
    if id and id:match("^%d+$") and id ~= "0" then return id end
end

hook.Add("InitPostEntity", "AoMAchievementTransition", function()
    local json = file.Read(transferPath, "DATA")
    if not json then return end
    file.Delete(transferPath)

    local transfer = util.JSONToTable(json)
    if not transfer or transfer.destination ~= map or transfer.mapChange ~= game.GetMapChangeCount()
        or not isnumber(transfer.uptime) or transfer.uptime > SysTime()
        or not istable(transfer.players) then return end

    roster = {}
    for _, id in ipairs(transfer.players) do roster[id] = true end
    cheated = cheated or transfer.cheated == true
    if isstring(transfer.campaignIssue) then
        campaignIssue = transfer.campaignIssue
    elseif next(roster) then
        campaignIssue = ""
    end
end)

if not zb.IsAoMMap() then return end

-- Engine ConVars can bypass server Lua's change callbacks. Listen to the notification too.
local function MarkCheats(value)
    if (tonumber(value) or 0) ~= 0 or cheats:GetBool() then cheated = true end
end

cvars.AddChangeCallback("sv_cheats", function(_, _, value) MarkCheats(value) end, "AoMFullRun")
gameevent.Listen("server_cvar")
hook.Add("server_cvar", "AoMFullRun", function(event)
    if event.cvarname == "sv_cheats" then MarkCheats(event.cvarvalue) end
end)

function MODE:TrackAchievementSurvivor(ply)
    local id = PlayerID(ply)
    if id then present[id] = true end
end

function MODE:GetAchievementRunIssue(ply)
    if cheats:GetBool() then cheated = true end
    if cheated then return "CHEATS USED" end
    if campaignIssue ~= "" then return campaignIssue end
    local id = PlayerID(ply)
    if not id then return "STEAM PLAYER REQUIRED" end
    if not roster or not roster[id] or not present[id] then return "MISSED RUN START OR CHAPTER" end
    return ""
end

hook.Add("ZB_StartRound", "AoMFullRunStart", function()
    if campaignIssue == "" or map ~= hospital or not IsAoMCoop() then return end
    campaignIssue = ""
    roster = {}
    for _, ply in player.Iterator() do
        local id = PlayerID(ply)
        if id and present[id] then roster[id] = true end
    end
end)

function MODE:SaveAchievementTransition(destination)
    local players = {}
    if roster and not finished then
        for _, ply in player.Iterator() do
            local id = PlayerID(ply)
            if id and roster[id] and present[id] then players[#players + 1] = id end
        end
    end

    file.Write(transferPath, util.TableToJSON({
        destination = destination,
        mapChange = game.GetMapChangeCount() + 1,
        uptime = SysTime(),
        cheated = cheated or cheats:GetBool(),
        campaignIssue = campaignIssue,
        players = players
    }))
end

-- The port assigns endings 1–4 when the post-credits teleport is touched.
local ending = tonumber(map:match("^aom_([1-4])end$") or map:match("^aomdc_([1-4])end$"))
if not ending then return end

local function ObserveEndingTeleport()
    for _, ent in ipairs(ents.FindByName("end_teleport")) do
        if ent:GetClass() ~= "trigger_teleport" or not ent:CreatedByMap() or ent.AoMAchievementOutput then continue end
        ent:Fire("AddOutput", "OnStartTouch !self:FireUser4:aom_coop_ending:0:-1")
        ent.AoMAchievementOutput = true
    end
end

hook.Add("InitPostEntity", "AoMAchievementEnding", ObserveEndingTeleport)
hook.Add("PostCleanupMap", "AoMAchievementEnding", ObserveEndingTeleport)
hook.Add("AcceptInput", "AoMAchievementEnding", function(ent, input, activator, caller, value)
    if finished or string.lower(input) ~= "fireuser4" or caller ~= ent
        or not ent.AoMAchievementOutput or not IsAoMCoop() or zb.ROUND_STATE ~= 1
        or not IsValid(activator) or not activator:IsPlayer() or not activator:Alive()
        or activator:Team() == TEAM_SPECTATOR then return end
    if value and value ~= "" and value ~= "aom_coop_ending" then return end

    finished = true
    timer.Simple(0, function()
        for _, ply in player.Iterator() do
            local id = PlayerID(ply)
            if not id then continue end
            if MODE:GetAchievementRunIssue(ply) ~= "" then
                ply:ChatPrint("[AoM Coop] Ending not counted. Start at aom_hospital and play every chapter with cheats off.")
            elseif hg.achievements.RecordAoMEnding(ply, ending) then
                local progress = hg.achievements.GetPlayerAchievement(ply, "aom_shattered_mind").value
                ply:ChatPrint("[AoM Coop] Ending counted. Shattered Mind: " .. (progress * 25) .. "%")
            end
        end
    end)
end)
