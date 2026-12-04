AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "ammo_base"
ENT.PrintName = "P228 Magazine (13 rounds)"
ENT.Category = "ZCity Magazines"
ENT.Spawnable = true
ENT.LootPhysical = true
ENT.Model = "models/weapons/catatonia/p228/w_p228_mag.mdl"
ENT.IconOverride = "entities/ent_p228_mag.png"
ENT.AmmoType = "9x19 mm Parabellum"
ENT.AmmoCount = 13

if SERVER then
	function ENT:Initialize()
		self.BaseClass.Initialize(self)
		local physics = self:GetPhysicsObject()
		if IsValid(physics) then physics:SetMass(0.16) end
	end

	function ENT:PhysicsCollide() end
end
