AddCSLuaFile()

SWEP.Base = "homigrad_base"
SWEP.PrintName = "XM29 OICW"
SWEP.Category = "Weapons - Assault Rifles"
SWEP.Spawnable = true
SWEP.AdminOnly = false
SWEP.Slot = 2
SWEP.Instructions = "5.56x45 mm rifle with an integrated night-vision optic."
SWEP.ViewModel = ""
SWEP.WorldModel = "models/weapons/rtb/w_oicw.mdl"
SWEP.WorldModelFake = "models/weapons/rtb/oicw.mdl"
SWEP.UseCustomWorldModel = true
SWEP.IconOverride = "vgui/hud/tfa_hl2_oicw"
SWEP.WepSelectIcon2 = Material(SWEP.IconOverride)

SWEP.weaponInvCategory = 1
SWEP.ScrappersSlot = "Primary"
SWEP.HoldType = "rpg"
SWEP.weight = 5.5
SWEP.Ergonomics = 0.77
SWEP.RecoilMul = 0.5
SWEP.CanEpicRun = false

local soundPath = "catatonia/oicw/"
SWEP.Primary.ClipSize = 30
SWEP.Primary.DefaultClip = 30
SWEP.Primary.Automatic = true
SWEP.Primary.Ammo = "5.56x45 mm"
SWEP.Primary.Damage = 50
SWEP.Primary.Force = 50
SWEP.Primary.Cone = 0
SWEP.Primary.Spread = 0
SWEP.Primary.Wait = 0.065
SWEP.Primary.Sound = {soundPath .. "fire.wav", 75, 90, 100, 2}
SWEP.Primary.SoundEmpty = {soundPath .. "empty.wav", 75, 105, 110, CHAN_WEAPON, 2}
SWEP.DistSound = soundPath .. "distant.wav"
SWEP.CustomShell = "556x45"
SWEP.PPSMuzzleEffect = "pcf_jack_mf_mrifle1"

-- The animated WFA model supplies the hand bones and reload sequences.
SWEP.WorldPos = Vector(-2, -1.5, -2)
SWEP.WorldAng = Angle(0, 0, 0)
SWEP.FakePos = Vector(-6.5, 3, 6)
SWEP.FakeAng = Angle(0, 0, 0)
SWEP.RHPos = Vector(2, -7, 3.5)
SWEP.RHAng = Angle(0, 0, 90)
SWEP.LHPos = Vector(12.5, 2.2, -4)
SWEP.LHAng = Angle(-110, -180, 0)
SWEP.ZoomPos = Vector(-1, -1.3288, 4.8319)
SWEP.holsteredPos = Vector(6.5, 6, -4)
SWEP.holsteredAng = Angle(210, 0, 180)
SWEP.FakeViewBobBone = "ValveBiped.Bip01_R_Hand"
SWEP.FakeViewBobBaseBone = "ValveBiped.Bip01_R_UpperArm"
SWEP.FakeAttachment = "1"
SWEP.FakeEjectBrassATT = "2"
SWEP.AttachmentPos = Vector(5, 3.2, -22.05)
SWEP.AttachmentAng = Angle(0, 0, 0)
SWEP.attPos = Vector(7, 7.7, 8.5)
SWEP.attAng = Angle(90, 0, 0)
SWEP.LocalMuzzlePos = Vector(29.8, -1.35, -1.2)
SWEP.LocalMuzzleAng = Angle(-0.12, 0.12, 0)
SWEP.EjectPos = Vector(4.7, -21.5, 7.2)
SWEP.EjectAng = Angle(0, -80, 0)

SWEP.ReloadTime = 5
SWEP.AnimList = {
	idle = "idle_sights",
	reload = "reload",
	reload_empty = "reload_empty",
}
SWEP.FakeReloadSounds = {
	[0.15] = soundPath .. "mag_release.wav",
	[0.20] = soundPath .. "mag_out.ogg",
	[0.60] = soundPath .. "mag_in.wav",
	[0.75] = soundPath .. "mag_seat.wav",
}
SWEP.FakeEmptyReloadSounds = {
	[0.15] = soundPath .. "mag_release.wav",
	[0.20] = soundPath .. "mag_out.ogg",
	[0.50] = soundPath .. "mag_in.wav",
	[0.65] = soundPath .. "mag_seat.wav",
	[0.85] = soundPath .. "bolt_release.wav",
}
SWEP.MagModel = "models/weapons/arc9/darsu_eft/mods/mag_stanag_fn_mk16_std_556x45_30.mdl"
SWEP.FakeMagDropBone = "OICWMagazine"
SWEP.lmagpos = Vector(0, 0, 0)
SWEP.lmagpos2 = Vector(0, -3, 0.8)
SWEP.lmagang2 = Angle(-180, 0, 90)

if SERVER then
	function SWEP:OnDrop()
		-- Let the engine finish copying the throw position and velocity first.
		timer.Simple(0, function()
			if not IsValid(self) or IsValid(self:GetOwner()) then return end

			local phys = self:GetPhysicsObject()
			if not IsValid(phys) or self:GetMoveType() ~= MOVETYPE_VPHYSICS then
				local velocity = IsValid(phys) and phys:GetVelocity() or self:GetVelocity()
				if not self:PhysicsInit(SOLID_VPHYSICS) then return end
				self:SetMoveType(MOVETYPE_VPHYSICS)
				self:SetNotSolid(false)
				phys = self:GetPhysicsObject()
				if not IsValid(phys) then return end
				phys:SetVelocity(velocity)
			end
			phys:EnableMotion(true)
			phys:Wake()
		end)
	end
end

SWEP.scopedef = true
SWEP.dort = true
SWEP.localScopePos = Vector(0, 0, 6)
SWEP.scope_blackout = 1100
SWEP.ZoomFOV = 20
SWEP.FOVMin = 15
SWEP.FOVMax = 35
SWEP.rot = 0
SWEP.perekrestieSize = true
SWEP.sizeperekrestie = 2600
SWEP.blackoutsize = 3600

if CLIENT then
	local opticSlot = 2
	local opticMaterial = "models/weapons/rtb/oicw/scope_rt"
	local hiddenScale = Vector(0.01, 0.01, 0.01)
	local normalScale = Vector(1, 1, 1)

	SWEP.mat = Material(opticMaterial)
	SWEP.perekrestie = Material("models/weapons/rtb/oicw/reticle")

	local function setMagazineScale(model, scale)
		model:ManipulateBoneScale(model:LookupBone("OICWMagazine"), scale)
		model:ManipulateBoneScale(model:LookupBone("Bullets"), scale)
	end

	SWEP.FakeReloadEvents = {
		[0.22] = function(self)
			local model = self:GetWM()
			if not IsValid(model) then return end
			hg.CreateMag(self, vector_origin, nil, true)
			setMagazineScale(model, hiddenScale)
		end,
		[0.48] = function(self)
			local model = self:GetWM()
			if IsValid(model) then setMagazineScale(model, normalScale) end
		end,
	}

	local function isAiming(self)
		local owner = self:GetOwner()
		return IsValid(owner) and owner == LocalPlayer() and owner:GetActiveWeapon() == self and IsAimingNoScope(owner)
	end

	function SWEP:DrawPost()
		local model = self:GetWM()
		if not IsValid(model) then return end
		local material = isAiming(self) and opticMaterial or ""
		if model:GetSubMaterial(opticSlot) ~= material then
			model:SetSubMaterial(opticSlot, material)
		end
		if not self.reload then
			setMagazineScale(model, normalScale)
		end
	end

	function SWEP:DrawWorldModel()
		if not IsValid(self:GetOwner()) then
			self:DrawModel()
			return
		end
		self.BaseClass.DrawWorldModel(self)
	end

	function SWEP:DoRT()
		if isAiming(self) then self.BaseClass.DoRT(self) end
	end

	function SWEP:SightDrawFunc()
		-- Tint the scope render target without changing the player's main view.
		render.OverrideBlend(true, BLEND_DST_COLOR, BLEND_ZERO, BLENDFUNC_ADD)
		surface.SetDrawColor(74, 255, 91, 255)
		surface.DrawRect(0, 0, 512, 512)
		render.OverrideBlend(true, BLEND_DST_COLOR, BLEND_ONE, BLENDFUNC_ADD)
		surface.SetDrawColor(0, 105, 0, 255)
		surface.DrawRect(0, 0, 512, 512)
		render.OverrideBlend(false)
	end
end
