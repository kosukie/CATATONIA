zb = zb or {}
zb.MaximumHarm = 10
zb.MaxKarma = 120

local karma = CreateConVar("catatonia_karma", "0", FCVAR_REPLICATED, "Enable Z-City karma and guilt penalties.", 0, 1)

function zb.IsKarmaEnabled()
    return karma:GetBool()
end

function zb.GetEffectiveKarma(ply)
    return zb.IsKarmaEnabled() and (ply.Karma or 100) or 100
end
