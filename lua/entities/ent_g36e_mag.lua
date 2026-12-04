AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "ammo_base"
ENT.PrintName = "G36E Magazine (30 rounds)"
ENT.Category = "ZCity Magazines"
ENT.Spawnable = true
ENT.Model = "models/weapons/catatonia/g36e/w_g36e_mag.mdl"
ENT.IconOverride = "entities/ent_g36e_mag.png"
ENT.AmmoType = "5.56x45 mm"
ENT.AmmoCount = 30

if SERVER then
	function ENT:Initialize()
		self.BaseClass.Initialize(self)
		local physics = self:GetPhysicsObject()
		if IsValid(physics) then physics:SetMass(0.45) end
	end

	-- Each physical magazine holds a single load.
	function ENT:PhysicsCollide() end
end
