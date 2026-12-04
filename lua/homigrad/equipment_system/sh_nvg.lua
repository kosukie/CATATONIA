function hg.GetEquippedNVG(ply)
    if not IsValid(ply) or not ply:IsPlayer() or not ply:Alive() then return end
    local goggles = ply:GetEquipmentBySlot(ZC_ARMOR_SLOT_EYES)
    if IsValid(goggles) and goggles.IsZCityNVG then return goggles end
end

if SERVER then
    function hg.ToggleEquippedNVG(goggles, ply)
        if hg.GetEquippedNVG(ply) ~= goggles or goggles.WearOwner ~= ply
            or not ply.organism or ply.organism.otrub then return end

        local now = CurTime()
        if (ply.NVG_CD or 0) > now then return end
        ply.NVG_CD = now + 1
        goggles.PendingNVGToggle = now

        local enabled = not goggles:GetEnabled()
        hg.RunZManipAnim(ply, "visordown", not enabled, enabled and 1.5 or 1)
        timer.Simple(0.5, function()
            if not IsValid(goggles) or hg.GetEquippedNVG(ply) ~= goggles or goggles.WearOwner ~= ply
                or goggles.PendingNVGToggle ~= now or not ply.organism or ply.organism.otrub then return end
            goggles.PendingNVGToggle = nil
            goggles:SetEnabled(enabled)
            goggles:OnNVGToggled(ply, enabled)
        end)
    end
    return
end

local colormodify01 = {
	["$pp_colour_addr"] = 0,
	["$pp_colour_addg"] = 0.15,
	["$pp_colour_addb"] = 0.17,
	["$pp_colour_brightness"] = 0.01,
	["$pp_colour_contrast"] = 1,
	["$pp_colour_colour"] = 0,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

local colormodify02 = {
	["$pp_colour_addr"] = 0,
	["$pp_colour_addg"] = 0.15,
	["$pp_colour_addb"] = 0.17,
	["$pp_colour_brightness"] = -0.1,
	["$pp_colour_contrast"] = 1,
	["$pp_colour_colour"] = 1,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

local blurMat2, Dynamic2 = Material("pp/blurscreen"), 0

local function BlurScreen(density,alpha)
	local layers, density, alpha = 1, density or .4, alpha or 255
	surface.SetDrawColor(255, 255, 255, alpha)
	surface.SetMaterial(blurMat2)
	local FrameRate, Num, Dark = 1 / FrameTime(), 3, 150

	for i = 1, Num do
		blurMat2:SetFloat("$blur", (i / layers) * density * Dynamic2)
		blurMat2:Recompute()
		render.UpdateScreenEffectTexture()
		surface.DrawTexturedRect(0, 0, ScrW(), ScrH())
	end

	Dynamic2 = math.Clamp(Dynamic2 + (1 / FrameRate) * 7, 0, 1)
end			 

local function DrawNoise(amt, alpha)
	local W, H = ScrW(), ScrH()

	for i = 0, amt do
		local Bright = math.random(0, 255)
		surface.SetDrawColor(Bright, Bright, Bright, alpha)
		local X, Y = math.random(0, W), math.random(0, H)
		surface.DrawRect(X, Y, 1, 1)
	end
end

function hg.DrawNVGVisor(material, alpha, shade)
    local viewPunch = GetViewPunchAngles()
    local w, h = ScrW(), ScrH()
    local x = -w * 0.25
    surface.SetDrawColor(shade, shade, shade, alpha)
    surface.SetMaterial(material)
    surface.DrawTexturedRect(x - viewPunch.r * 6, -20 - viewPunch.x * 6, w * 1.5, h + 40)
    surface.SetDrawColor(0, 0, 0, alpha)
    surface.DrawRect(x, h + 20 - viewPunch.x * 6, w * 1.5, h + 40)
    surface.DrawRect(x, -h - 40 - viewPunch.x * 6, w * 1.5, h + 40)
end

function RenderNVGOverlay(self, ply)
	if not self:GetEnabled() then
		hg.DrawFirstPersonHelmet(self,ply)
	end
    if !self.GetEnabled or !self:GetEnabled() then 
        if IsValid(lply.NVGLamp) then
            lply.NVGLamp:Remove()
            lply.NVGLamp = nil
        end
    return end
    local overlayMaterial = self.OverlayMaterial
    local lightFOV = self.LightFOV
    local brightness = self.Brightness
    local blurAmmout = self.BlurAmmout
    
    if not IsValid(lply.NVGLamp) then
		lply.NVGLamp = ProjectedTexture()
		lply.NVGLamp:SetTexture("effects/flashlight001")
		lply.NVGLamp:SetBrightness(0.2)
		lply.NVGLamp:SetEnableShadows(false)
		local FoV = lply:GetFOV()
		lply.NVGLamp:SetFOV(FoV + 10)
		lply.NVGLamp:SetFarZ(500000 / FoV)
        lply.NVGLamp:SetNearZ( 15 )
		lply.NVGLamp:SetConstantAttenuation(.1)
	else
		local Ang = EyeAngles()
		lply.NVGLamp:SetPos(lply:EyePos())
		lply.NVGLamp:SetAngles(Ang)
		lply.NVGLamp:Update()
	end

	BlurScreen(blurAmmout or 0.2,65)

	DrawColorModify(colormodify01)
	DrawColorModify(colormodify02)
	DrawBloom(0.4, 1, 4, 4, 1, 0, 12, 12, 6)

	DrawNoise(500,25)

	hg.DrawNVGVisor(overlayMaterial, 255, 255)
end
