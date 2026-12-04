AddCSLuaFile()

SWEP.Base = "weapon_hk_usp"
SWEP.PrintName = "SIG Sauer P228"
SWEP.Category = "Weapons - Pistols"
SWEP.Author = "Model: Conte"
SWEP.Instructions = "9x19 mm Parabellum pistol with a 13-round magazine."
SWEP.Spawnable = true
SWEP.AdminOnly = false

local modelPath = "models/weapons/catatonia/p228/"
local soundPath = "catatonia/p228/"
SWEP.WorldModel = modelPath .. "w_p228.mdl"
SWEP.MagModel = modelPath .. "w_p228_mag.mdl"
SWEP.IconOverride = "vgui/icons/catatonia_p228.png"
SWEP.WepSelectIcon2 = Material(SWEP.IconOverride)

SWEP.Primary.ClipSize = 13
SWEP.Primary.DefaultClip = 13
SWEP.Primary.Ammo = "9x19 mm Parabellum"
SWEP.Primary.Sound = {soundPath .. "p228_fire.wav", 75, 96, 104}
SWEP.FakeReloadSounds = {
	[0.5] = soundPath .. "p228_magout.wav",
	[0.6] = soundPath .. "p228_magin.wav",
	[0.7] = soundPath .. "p228_magplace.wav",
}
SWEP.FakeEmptyReloadSounds = {
	[0.3] = soundPath .. "p228_magout.wav",
	[0.6] = soundPath .. "p228_magin.wav",
	[0.8] = soundPath .. "p228_magplace.wav",
	[1] = soundPath .. "p228_slideforward.wav",
}

SWEP.availableAttachments = {}
SWEP.MagIndex = false
SWEP.FakeMagDropBone = "Magazine"
SWEP.lmagpos = Vector(0, 0, 0)
SWEP.lmagang = Angle(0, 0, 0)
SWEP.lmagpos2 = Vector(0, 0, 0)
SWEP.lmagang2 = Angle(0, 0, 0)

local muzzlePos = Vector(3.926, 0.003, -0.22)
SWEP.LocalMuzzlePos = muzzlePos
SWEP.attPos = Vector(0, 0, 0)
SWEP.attAng = Angle(0, 0, 0)
SWEP.AttachmentPos = Vector(0, 0, 0)
SWEP.AttachmentAng = Angle(0, 0, 0)

if SERVER then
	function SWEP:GiveLoadoutMagazines(ply, count)
		local reserve = self:GetMaxClip1() * count
		local magazine = ents.Create("ent_p228_mag")
		if IsValid(magazine) then
			magazine:SetPos(ply:GetPos() + Vector(0, 0, 12))
			magazine:Spawn()
			reserve = reserve - magazine.AmmoCount
		end
		ply:GiveAmmo(reserve, self:GetPrimaryAmmoType(), true)
	end

	function SWEP:OnDrop()
		timer.Simple(0, function()
			if not IsValid(self) or IsValid(self:GetOwner()) then return end

			local physics = self:GetPhysicsObject()
			if not IsValid(physics) or self:GetMoveType() ~= MOVETYPE_VPHYSICS then
				local velocity = IsValid(physics) and physics:GetVelocity() or self:GetVelocity()
				if not self:PhysicsInit(SOLID_VPHYSICS) then return end
				self:SetMoveType(MOVETYPE_VPHYSICS)
				physics = self:GetPhysicsObject()
				if not IsValid(physics) then return end
				physics:SetVelocity(velocity)
			end
			self:SetNotSolid(false)
			physics:EnableMotion(true)
			physics:Wake()
		end)
	end
end

if CLIENT then
	local modelAngle = Angle(0, -90, 0)
	local seatedMagazine = Vector(-1.984, -0.001, -1.752)
	local slideRest = Vector(0, 0, 0.45024)
	local dropVelocity = Vector(0, 0, -50)

	local function boneMatrix(model, name)
		local index = model:LookupBone(name)
		return index and model:GetBoneMatrix(index)
	end

	local function receiverPose(model)
		local receiver = boneMatrix(model, "Weapon")
		if receiver then
			local pos, ang = LocalToWorld(vector_origin, modelAngle, receiver:GetTranslation(), receiver:GetAngles())
			return pos, ang, receiver
		end
	end

	local function drawPart(model, pos, ang)
		model:SetPos(pos)
		model:SetAngles(ang)
		model:InvalidateBoneCache()
		model:SetupBones()
		model:DrawModel()
	end

	local function drawMagazine(wep, donor, magazine, bone)
		local matrix = boneMatrix(donor, bone)
		if matrix then
			matrix = wep:GetPosedMagazineMatrix(matrix)
			local preview = wep.CatPoserPreview
			if preview and preview.captureAnimation then
				preview.magazineMatrix = Matrix(matrix)
				preview.magazineVisible = true
			end
			drawPart(magazine, LocalToWorld(vector_origin, modelAngle, matrix:GetTranslation(), matrix:GetAngles()))
		end
	end

	function SWEP:ModelCreated(donor)
		local body = ClientsideModel(self.WorldModel)
		local magazine = ClientsideModel(self.MagModel)
		if IsValid(body) then body:SetNoDraw(true) end
		if IsValid(magazine) then magazine:SetNoDraw(true) end
		donor.P228Body = body
		donor.P228Magazine = magazine
		donor:CallOnRemove("p228_models", function()
			SafeRemoveEntity(body)
			SafeRemoveEntity(magazine)
		end)
	end

	function SWEP:DrawPost()
		if IsValid(self:GetOwner()) then self.BaseClass.DrawPost(self) end
	end

	function SWEP:ReloadStartPost()
		self.P228EmptyReload = self:Clip1() < 1
		self.P228MagDropped = false
	end

	-- The USP drives the stock hand and finger IK. Its meshes are replaced at draw time.
	SWEP.FakeReloadEvents = {
		[0.15] = function(self, timeMul)
			if not self.P228EmptyReload then
				self:GetOwner():PullLHTowards("ValveBiped.Bip01_L_Thigh", 0.5 * timeMul)
			end
		end,
		[0.2] = function(self, timeMul)
			if self.P228EmptyReload then
				self:GetOwner():PullLHTowards("ValveBiped.Bip01_L_Thigh", 1.5 * timeMul)
			end
		end,
		[0.8] = function(self, timeMul)
			if not self.P228EmptyReload then
				self:GetOwner():PullLHTowards("ValveBiped.Bip01_L_Thigh", timeMul)
			end
		end,
	}

	function SWEP:DrawWorldModelGeometry(donor)
		local body, magazine = donor.P228Body, donor.P228Magazine
		if not IsValid(body) then
			self:DrawModel()
			return
		end

		local owner = self:GetOwner()
		if not IsValid(owner) then
			drawPart(body, self:GetPos(), self:GetAngles())
			if IsValid(magazine) then
				drawPart(magazine, LocalToWorld(seatedMagazine, angle_zero, self:GetPos(), self:GetAngles()))
			end
			return
		end

		local pos, ang, receiver = receiverPose(donor)
		if not pos then return end

		local slide = boneMatrix(donor, "Slide")
		local slideIndex = body:LookupBone("Slide")
		if slide and slideIndex then
			local offset = WorldToLocal(slide:GetTranslation(), angle_zero, receiver:GetTranslation(), receiver:GetAngles())
			local delta = offset - slideRest
			body:ManipulateBonePosition(slideIndex, Vector(-delta.y, delta.x, delta.z))
		end
		drawPart(body, pos, ang)
		if not IsValid(magazine) then return end
		if self.CatPoserKeyframe then
			if not self.CatPoserKeyframe.magHidden then drawMagazine(self, donor, magazine, "Magazine") end
			return
		end

		local progress = self.reload and self.StaminaReloadTime and
			(1.15 - (self.reload - 0.05 - CurTime()) / self.StaminaReloadTime) or 0
		local empty = self.P228EmptyReload
		local preview = self.CatPoserPreview
		if preview then
			empty = preview.action == "reload_empty"
			progress = (empty or preview.action == "reload") and preview.fraction or 0
			if preview.captureAnimation then preview.magazineVisible = false end
		end
		if not preview and empty and progress >= 0.35 and not self.P228MagDropped then
			self.P228MagDropped = true
			hg.CreateMag(self, dropVelocity, nil, true)
		end

		if empty and progress >= 0.35 and progress < 0.5 then return end
		if empty or progress < 0.15 or progress >= 0.36 then
			drawMagazine(self, donor, magazine, "Magazine")
		end
		if not empty and progress >= 0.15 and progress < 0.9 then
			drawMagazine(self, donor, magazine, "MagazineSwap")
		end
	end

	function SWEP:GetMuzzleAtt(ent, trueAtt, supressorAdd)
		local donor = self:GetWM()
		if IsValid(donor) and IsValid(self:GetOwner()) and (not IsValid(ent) or ent == donor) then
			local pos, ang = receiverPose(donor)
			if pos then
				local muzzle, direction = LocalToWorld(muzzlePos, angle_zero, pos, ang)
				return {Pos = muzzle, Ang = direction}
			end
		end
		return self.BaseClass.GetMuzzleAtt(self, ent, trueAtt, supressorAdd)
	end
end

-- BEGIN CATATONIA POSER
SWEP.WorldPos = Vector(2.9000, -1.2000, -2.2000)
SWEP.WorldAng = Angle(0.0000, 0.0000, 0.0000)
SWEP.ZoomPos = Vector(-9.0000, -0.0138, 2.8327)
SWEP.ZoomAng = Angle(0.0000, 0.0000, 0.0000)
SWEP.MagPos = Vector(0.0000, 0.0000, 0.0000)
SWEP.MagAng = Angle(0.0000, 0.0000, 0.0000)
SWEP.LHIKPos = Vector(0.0000, -0.4849, 0.0000)
SWEP.LHIKAng = Angle(0.0000, 0.0000, 0.0000)
SWEP.RHIKPos = Vector(0.0000, -0.2014, 0.0000)
SWEP.RHIKAng = Angle(0.0000, 0.0000, 0.0000)
SWEP.PoserAnimationSource = "weapon_hk_usp"
SWEP.PoserZoomReference = Vector(-9.0000, -0.0138, 2.8327)
SWEP.PoserHands = {
	lock = false,
	referencePos = {2.9000, -1.2000, -2.2000},
	referenceAng = {0.0000, 0.0000, 0.0000},
	rightElbow = 0.0000,
	rightFingers = {
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
	},
	leftElbow = 0.0000,
	leftFingers = {
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
		{0.0000, 0.0000},
	},
}
SWEP.PoserAttachmentPoses = {
	["laser1"] = {
		Pos = Vector(-0.5235, -0.1297, -0.6960),
		Ang = Angle(0.0000, 0.0000, 0.0000),
	},
	["laser2"] = {
		Pos = Vector(-1.1793, -0.1993, -0.5808),
		Ang = Angle(0.0000, 0.0000, 0.0000),
	},
	["laser3"] = {
		Pos = Vector(-0.4435, -0.1374, -0.5791),
		Ang = Angle(0.0000, 0.0000, 0.0000),
	},
	["laser5"] = {
		Pos = Vector(-0.5888, -0.0816, 0.9687),
		Ang = Angle(0.0000, 0.0000, 0.0000),
	},
	["supressor3"] = {
		Pos = Vector(-0.4469, 1.3031, 2.3563),
		Ang = Angle(0.0000, 0.0000, 90.0000),
	},
	["supressor4"] = {
		Pos = Vector(0.0788, 0.0000, 0.9723),
		Ang = Angle(0.0000, 0.0000, 0.0000),
	},
	["supressor6"] = {
		Pos = Vector(0.5972, -0.0501, -3.3737),
		Ang = Angle(0.0000, 0.0000, 0.0000),
	},
}
-- END CATATONIA POSER
