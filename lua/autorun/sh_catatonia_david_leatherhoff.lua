if SERVER then AddCSLuaFile() end

if not file.Exists("models/catatonia/david_leatherhoff.mdl", "GAME") then
    player_manager.RemoveValidModel("David Leatherhoff")
    return
end

player_manager.AddValidModel("David Leatherhoff", "models/catatonia/david_leatherhoff.mdl")
player_manager.AddValidHands("David Leatherhoff", "models/weapons/c_arms_citizen.mdl", 0, "00000000")
