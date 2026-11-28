if SERVER then return end

-- Keep the Settings entry available when the optional sound pack is absent.
if not GetConVar("catatonia_aom_sfx") then
    CreateClientConVar("catatonia_aom_sfx", "0", true, false,
        "Optional sound pack. Covers only some Source surfaces.", 0, 1)
end
