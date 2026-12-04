function hg.GetCurrentArmor(ply)
	return ply:GetNetVar("Armor",{})
end

if CLIENT then
	local whitelist = {
		weapon_physgun = true,
		gmod_tool = true,
		gmod_camera = true,
		weapon_crowbar = true,
		weapon_pistol = true,
		weapon_crossbow = true
	}
	
	local models_female = {
		["models/player/group01/female_01.mdl"] = true,
		["models/player/group01/female_02.mdl"] = true,
		["models/player/group01/female_03.mdl"] = true,
		["models/player/group01/female_04.mdl"] = true,
		["models/player/group01/female_05.mdl"] = true,
		["models/player/group01/female_06.mdl"] = true,
		["models/player/group03/female_01.mdl"] = true,
		["models/player/group03/female_02.mdl"] = true,
		["models/player/group03/female_03.mdl"] = true,
		["models/player/group03/female_04.mdl"] = true,
		["models/player/group03/female_05.mdl"] = true,
		["models/player/group03/police_fem.mdl"] = true
	}
	
	local PixVis
	hook.Add("Initialize", "SetupPixVis", function() PixVis = util.GetPixelVisibleHandle() end)
	local islply
	
	local blmodels = {
		["models/monolithservers/kerry/swat_male_02.mdl"] = true,
		["models/monolithservers/kerry/swat_male_04.mdl"] = true,
		["models/monolithservers/kerry/swat_male_07.mdl"] = true,
		["models/monolithservers/kerry/swat_male_08.mdl"] = true,
		["models/monolithservers/kerry/swat_male_09.mdl"] = true,
		["models/dejtriyev/smo/ukr_soldier.mdl"] = true,
		["models/dejtriyev/smo/zuperzoldat.mdl"] = true,
		["models/pms/quantum_break/characters/operators/monarchoperator01playermodel.mdl"] = true,
	}

	local blVestmodels = {
		["models/player/group03m/male_01.mdl"] = true,
    	["models/player/group03m/male_02.mdl"] = true,
    	["models/player/group03m/male_03.mdl"] = true,
    	["models/player/group03m/male_04.mdl"] = true,
    	["models/player/group03m/male_05.mdl"] = true,
    	["models/player/group03m/male_06.mdl"] = true,
    	["models/player/group03m/male_07.mdl"] = true,
    	["models/player/group03m/male_08.mdl"] = true,
    	["models/player/group03m/male_09.mdl"] = true,
    	["models/player/group03m/female_01.mdl"] = true,
    	["models/player/group03m/female_02.mdl"] = true,
    	["models/player/group03m/female_03.mdl"] = true,
    	["models/player/group03m/female_04.mdl"] = true,
    	["models/player/group03m/female_05.mdl"] = true,
    	["models/player/group03m/female_06.mdl"] = true,
		["models/player/group03/male_01.mdl"] = true,
    	["models/player/group03/male_02.mdl"] = true,
    	["models/player/group03/male_03.mdl"] = true,
    	["models/player/group03/male_04.mdl"] = true,
    	["models/player/group03/male_05.mdl"] = true,
    	["models/player/group03/male_06.mdl"] = true,
    	["models/player/group03/male_07.mdl"] = true,
    	["models/player/group03/male_08.mdl"] = true,
    	["models/player/group03/male_09.mdl"] = true,
    	["models/player/group03/female_01.mdl"] = true,
    	["models/player/group03/female_02.mdl"] = true,
    	["models/player/group03/female_03.mdl"] = true,
    	["models/player/group03/female_04.mdl"] = true,
    	["models/player/group03/female_05.mdl"] = true,
    	["models/player/group03/female_06.mdl"] = true,

        ["models/1000shells/hl2rp/rebels/rebels_standart/van.mdl"] = true,
        ["models/1000shells/hl2rp/rebels/rebels_standart/ted.mdl"] = true,
        ["models/1000shells/hl2rp/rebels/rebels_standart/joe.mdl"] = true,
        ["models/1000shells/hl2rp/rebels/rebels_standart/eric.mdl"] = true,
        ["models/1000shells/hl2rp/rebels/rebels_standart/art.mdl"] = true,
        ["models/1000shells/hl2rp/rebels/rebels_standart/sandro.mdl"] = true,
        ["models/1000shells/hl2rp/rebels/rebels_standart/mike.mdl"] = true,
        ["models/1000shells/hl2rp/rebels/rebels_standart/vance.mdl"] = true,
        ["models/1000shells/hl2rp/rebels/rebels_standart/erdim.mdl"] = true,

		["models/romka/player/combine_super_soldier.mdl"] = true,
		["models/romka/player/combine_soldier.mdl"] = true
	}

	function RenderArmors(ply, armors, ent)

		if not IsValid(ply) or not armors then return end
	
		--if armors and #armors < 1 then return end
		
		local wep = ply:IsPlayer() and ply:GetActiveWeapon()
		
		islply = ((ply:IsRagdoll() and hg.RagdollOwner(ply)) or ply) == (LocalPlayer():Alive() and LocalPlayer() or LocalPlayer():GetNWEntity("spect",LocalPlayer())) and GetViewEntity() == (LocalPlayer():Alive() and LocalPlayer() or LocalPlayer():GetNWEntity("spect",LocalPlayer()))
	
		if islply and IsValid(wep) and whitelist[wep:GetClass()] then
			if not ent.modelArmor then return end
			for k,v in ipairs(ent.modelArmor) do
				if IsValid(v) then
					v:Remove()
					v = nil
				end
			end
			return
		end
		
	
		if not ent.shouldTransmit or ent.NotSeen then
			if not ent.modelArmor then return end
			for k,v in ipairs(ent.modelArmor) do
				if IsValid(v) then
					v:Remove()
					v = nil
				end
			end
			return
		end
		
		DrawArmors(ply,armors,ent)

	end	

	function DrawArmors(ply, armors, ent, preview)
		if not IsValid(ply) or not armors then return end
		if blmodels[ply:GetModel()] then return end
		local lply = LocalPlayer():Alive() and LocalPlayer() or LocalPlayer():GetNWEntity("spect")
		local islply = not preview and ((ply:IsRagdoll() and hg.RagdollOwner(ply)) or ply) == lply and (LocalPlayer():Alive() and (GetViewEntity() == lply) or (viewmode == 1))
		
		local modelOwner = preview and ent or ply
		for placement, armor in pairs(armors) do
			if placement == "torso" and blVestmodels[ply:GetModel()] then continue end
			local armorSet = hg.armor and hg.armor[placement]
			local armorData = armorSet and armorSet[armor]

			if not armorData or not armorData.model or armorData.model == "" then continue end

			modelOwner.modelArmor = modelOwner.modelArmor or {}
			local fem = ThatPlyIsFemale(ent)

			if not IsValid(modelOwner.modelArmor[armor]) then
				modelOwner.modelArmor[armor] = ClientsideModel(armorData["model"])
				local model = modelOwner.modelArmor[armor]
				if not IsValid(model) then continue end
				model:SetNoDraw(true)
				model:SetModelScale( (fem and armorData.femscale) or armorData.scale or 1 )
				local fallback_mat = istable(armorData.material) and armorData.material[1] or armorData.material
				if model.materialset != ply:GetNWString("ArmorMaterials" .. armor, fallback_mat) then
					model.materialset = ply:GetNWString("ArmorMaterials" .. armor, fallback_mat)
					model:SetSubMaterial(0, ply:GetNWString("ArmorMaterials" .. armor, fallback_mat))
				end

				if ent:GetNWInt("ArmorSkins" .. armor, 0) and not model.skinset then
					model.skinset = true
					model:SetSkin(ply:GetNWInt("ArmorSkins" .. armor, 0))
				end
				if not armorData.nobonemerge then
					model:AddEffects(EF_BONEMERGE)
				end
				
				if not preview then
					ply:CallOnRemove("removearmors"..placement,function()
						if ply.modelArmor and IsValid(model) then
							model:Remove()
							model = nil
						end
					end)
					ent:CallOnRemove("removearmors"..placement,function()
						if ent.modelArmor and IsValid(model) then
							model:Remove()
							model = nil
						end
					end)
				end
			end
			
			local ent = preview and ent or hg.GetCurrentCharacter(ply)
	
			if not IsValid(ent) then return end
	
			local model = modelOwner.modelArmor[armor]
			
			if not IsValid(model) then return end
			
			if not preview and (ent.NotSeen or not ent.shouldTransmit) then
				return
			end

			local mdl = string.Split(string.sub(ent:GetModel(),1,-5),"/")[#string.Split(string.sub(ent:GetModel(),1,-5),"/")]
			if mdl and model:GetFlexIDByName(mdl) then
				model:SetFlexWeight(model:GetFlexIDByName(mdl),1)
			end
			
			local bone = ent:LookupBone(armorData.bone)
			local matrix = bone and ent:GetBoneMatrix(bone)
			if not matrix then
				return
			end
			
			local bonePos, boneAng = matrix:GetTranslation(), matrix:GetAngles()
			bonePos:Add(boneAng:Forward() * (fem and armorData.femPos[1] or 0) + boneAng:Up() * (fem and armorData.femPos[2] or 0) + boneAng:Right() * (fem and armorData.femPos[3] or 0))
			local pos, ang = LocalToWorld(armorData[3], armorData[4], bonePos, boneAng)
			model:SetRenderOrigin(pos)
			model:SetRenderAngles(ang)

			model:SetParent(ent, bone)
			
			--model:SetupBones()
			
			if not (islply and armorData.norender) then
				model:DrawModel()
			end
		end
	end
	
	hook.Add("OnNetVarSet","ArmorVarSet",function(index, key, var)
		if key == "Armor" then
			timer.Simple(.1,function()
				local ent = Entity(index)

				local armors = ent.armors or {}

				for k,v in pairs(ent.modelArmor or {}) do
					if IsValid(ent.modelArmor[k]) then
						ent.modelArmor[k]:Remove()
					end
					ent.modelArmor[k] = nil
				end

				ent.armors = var
			end)
		end
	end)
	
	local mat = Material("sprites/mat_jack_hmcd_helmover")
	loopingsound = nil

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

	local BlurAfterNVG = 5
	local CustomSndPlayed = false
	local NVGEnabled = false
	local cd = 0

	hook.Add( "Think", "NVGEnabling", function( )
		--print(lply:GetNWBool("NVG_Enabled", false))
		if lply:GetNWBool("NVG_Enabled", false) != NVGEnabled then
			--if cd > CurTime() then return end
			--cd = CurTime() + 1
			local armors = LocalPlayer().armors
			if armors and armors["face"] and hg.armor.face[armors["face"]].NVGRender then
				BlurAfterNVG = 5
				NVGEnabled = lply:GetNWBool("NVG_Enabled", false)
			end
		end
	end )

	local white = Material("color/white")
	local brainhemorrhage = Material( "overlays/brainhemorrhageoverlay.png" )

	local hg_gopro = ConVarExists("hg_gopro") and GetConVar("hg_gopro") or CreateClientConVar("hg_gopro", "0", true, false, "Toggle GoPro-like first-person camera view", 0, 1)
	hook.Add("Post Pre Post Processing", "renderHelmetThingy", function()
		cam.IgnoreZ(true)
		//cam.Start2D()
		local armors = lply.armors

		if lply.soundhuy and not (armors["face"] and hg.armor.face[armors["face"]].loopsound) then
			lply:StopSound(lply.soundhuy)
			lply.soundhuy = nil
		end

		if GetViewEntity() != lply then
			return
		end
	
		lply.NVGEnabled = NVGEnabled

		if armors and armors["face"] then

			if hg.armor.face[armors["face"]].NVGRender and NVGEnabled then
				hg.armor.face[armors["face"]].NVGRender()

				if BlurAfterNVG > 0.01 then
					BlurScreen(BlurAfterNVG,BlurAfterNVG*125)
					local color = color_black
					color.a = BlurAfterNVG*75
					draw.RoundedBox(0,-1,-1,ScrW()+2, ScrH()+2,color)
					BlurAfterNVG = Lerp(0.5*FrameTime(),BlurAfterNVG,0)
				end
			end
			if hg.armor.face[armors["face"]].CustomSnd and not CustomSndPlayed and NVGEnabled then
				surface.PlaySound("snds_jack_gmod/equip2.wav")
				timer.Simple(0.6,function()
					surface.PlaySound(hg.armor.face[armors["face"]].CustomSnd)
					ViewPunch2(Angle(1,1,-2))
				end)
				CustomSndPlayed = true
			end

			if hg.armor.face[armors["face"]].viewmaterial and !hg_gopro:GetBool() then
				local custommat = hg.armor.face[armors["face"]].viewmaterial

				surface.SetDrawColor(255,255,255,255)
				surface.SetMaterial(custommat or mat)
				surface.DrawTexturedRect(-1, -1, ScrW()+1, ScrH()+1)
				
				if lply:GetNetVar("zableval_masku", false) and lply.organism and not lply.organism.otrub then
					draw.NoTexture()
					surface.SetDrawColor(100,0,0,240)
					surface.DrawTexturedRect(0, 0, ScrW(), ScrH())
					surface.SetDrawColor(255,255,255,255)
					surface.SetMaterial(brainhemorrhage)
					surface.DrawTexturedRect(0, 0, ScrW(), ScrH())
				end
			end

			if hg.armor.face[armors["face"]].loopsound and (lply.organism and lply.organism.pulse <= 85) then
				if not lply.soundhuy then
					//lply.soundhuy = lply.organism and lply.organism.pulse > 80 and "scp cb/breath1gas.wav" or hg.armor.face[armors["face"]].loopsound
					lply.soundhuy = hg.armor.face[armors["face"]].loopsound
					lply:StartLoopingSound(lply.soundhuy)
				end
			end
		end
		
		//local shouldplaysnd = lply.organism and lply.organism.pulse > 80 and "scp cb/breath1gas.wav" or hg.armor.face[armors["face"]].loopsound
		if lply.soundhuy and ((not (armors["face"] and hg.armor.face[armors["face"]].loopsound)) or (lply.organism and lply.organism.pulse > 85)) then// or shouldplaysnd != lply.soundhuy) then
			lply:StopSound(lply.soundhuy)
			lply.soundhuy = nil
		end

		if armors and armors["head"] then
			local custommat = hg.armor.head[armors["head"]].viewmaterial
			
			if custommat != false then
				surface.SetDrawColor(255,255,255,255)
				surface.SetMaterial(custommat or mat)
				surface.DrawTexturedRect(-1, -1, ScrW()+1, ScrH()+1)
			end
			
			local customviewfunc = armors["head"] and hg.armor.head[armors["head"]].customviewrender
			if customviewfunc then
				customviewfunc(lply)
			end
		end

		if IsValid(lply.EZNVGlamp) and armors and ((not armors["face"]) or (armors["face"] and !NVGEnabled)) then
			CustomSndPlayed = false
			lply.EZNVGlamp:Remove()
			surface.PlaySound("snds_jack_gmod/equip1.wav")
			BlurAfterNVG = 5
			NVGEnabled = false
			ViewPunch2(Angle(-2,-1,2))
			hook.Add("RenderScreenspaceEffects","renderblur",function()
				BlurScreen(BlurAfterNVG,BlurAfterNVG*55)
				local color = color_black
				color.a = BlurAfterNVG*55
				draw.RoundedBox(0,-1,-1,ScrW()+2, ScrH()+2,color)
				BlurAfterNVG = Lerp(0.5*FrameTime(),BlurAfterNVG,0)
				if BlurAfterNVG <= 0.01 or IsValid(lply.EZNVGlamp) then
					hook.Remove("RenderScreenspaceEffects","renderblur")
					BlurAfterNVG = 5
				end
			end)
		end
		cam.IgnoreZ(false)
		//cam.End2D()
	end)

	hook.Add("Player_Death", "stopgasmasksound", function(ply)
		if ply == lply and lply.soundhuy then
			lply:StopSound(lply.soundhuy)
			lply.soundhuy = nil
		end
	end)
	
	local inventoryEquipment = {
		hg_flashlight = "LIGHT",
		hg_sling = "SLING",
		hg_melee_sling = "SLING",
		hg_brassknuckles = "KNUCKLES"
	}

	local function GetEquipmentItems(ply)
		local items = {}
		local inventory = ply:GetNetVar("Inventory", {})
		local weapons = inventory.Weapons or {}

		for slot, class in pairs(hg.GetCurrentArmor(ply)) do
			local name = hg.armorNames[class]
			if name then
				items[#items + 1] = {
					class = class,
					name = name,
					icon = hg.armorIcons[class],
					mark = string.upper(slot)
				}
			end
		end

		for class, mark in pairs(inventoryEquipment) do
			if weapons[class] then
				local ent = scripted_ents.Get(class)
				items[#items + 1] = {
					class = class,
					name = ent and ent.PrintName or string.NiceName(class),
					icon = ent and ent.IconOverride,
					mark = mark
				}
			end
		end

		for index, entIndex in ipairs(ply:GetEquipments()) do
			local equipment = Entity(entIndex)
			if IsValid(equipment) and equipment.DropEquipmentMark then
				items[#items + 1] = {
					class = equipment:GetClass(),
					name = equipment.PrintName,
					icon = equipment.IconOverride,
					mark = equipment.DropEquipmentMark,
					equipmentIndex = index,
					entIndex = entIndex,
				}
			end
		end

		return items
	end

	local function equipmentMenu()
		RunConsoleCommand("hg_get_equipment")

		return 0
	end

	hook.Add("radialOptions", "equipment", function()
		local ply = LocalPlayer()
		local organism = ply.organism or {}
		if organism.otrub or #GetEquipmentItems(ply) == 0 then return end

		hg.radialOptions = hg.radialOptions or {}
		hg.radialOptions[#hg.radialOptions + 1] = {equipmentMenu, "Drop Equipment"}
	end)

	concommand.Add("hg_add_equipment", function(ply, cmd, args)
		local att = args[1]
		net.Start("hg_add_equipment")
		net.WriteString(att)
		net.SendToServer()
	end)

	concommand.Add("hg_drop_equipment", function(ply, cmd, args)
		local att = args[1]
		net.Start("hg_drop_equipment")
		net.WriteString(att)
		net.SendToServer()
	end)

	local chalk = Color(235, 235, 235)
	local ash = Color(158, 158, 158)
	local titleFont = "CatatoniaDropEquipmentTitle"
	local noteFont = "CatatoniaDropEquipmentNote"
	local dropHint = "LMB — DROP EQUIPMENT"
	local fontScale

	local function CreateEquipmentCard(scroll, item, s)
		local card = vgui.Create("DButton")
		scroll:AddItem(card)
		card:Dock(TOP)
		card:DockMargin(0, 0, 0, s(6))
		card:SetTall(s(54))
		card:SetText(item.name)
		card:SetFont("ZCity_Tiny")
		card:SetContentAlignment(4)
		card:SetTextInset(s(92), 0)
		card:SetTextColor(chalk)

		function card:UpdateColours()
			return self:SetTextStyleColor(chalk)
		end

		local model
		if item.class == "hg_melee_sling" then
			model = hg.CreateMeleeSlingIcon(card)
			if IsValid(model) and not IsValid(model:GetEntity()) then model:Remove() end
			if IsValid(model) then
				model:SetSize(s(48), s(40))
				model:SetPos(s(16), s(7))
				-- The shared preview normally applies the sling's inventory tint.
				model.PreDrawModel = nil
			end
		end

		local icon = item.icon and Material(item.icon)
		function card:Paint(w, h)
			local active = self:IsHovered() or self:IsDown()
			local shade = active and 42 or 24
			surface.SetDrawColor(shade, shade, shade, 245)
			surface.DrawRect(0, 0, w, h)
			hg.VGUI.DrawWONFrame(0, 0, w, h, active and 255 or 124, true)

			local centerX, centerY = s(40), h * 0.5
			if not IsValid(model) and not (icon and hg.WeaponSelector.DrawMonochromeIcon(icon, centerX, centerY, s(38), self)) then
				draw.SimpleText(item.mark, noteFont, centerX, centerY, ash, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
			surface.SetDrawColor(255, 255, 255, active and 110 or 42)
			surface.DrawRect(s(79), s(10), 1, h - s(20))
			return false
		end

		function card:DoClick()
			if item.equipmentIndex then
				RunConsoleCommand("hg_drop_new_equipment", item.equipmentIndex, item.entIndex)
			else
				RunConsoleCommand("hg_drop_equipment", item.class)
			end
		end
	end

	local function CreateEquipmentMenu()
		if IsValid(hg.armorMenuPanel) then hg.armorMenuPanel:Remove() end

		local scale = math.Clamp(math.min(ScrH() / 1080, ScrW() / 960), 0.4, 1.6)
		local function s(px) return math.Round(px * scale) end

		if fontScale ~= scale then
			fontScale = scale
			surface.CreateFont(titleFont, {
				font = hg.CatatoniaMenuFont,
				size = math.max(16, s(30)),
				weight = 600,
				extended = true
			})
			surface.CreateFont(noteFont, {
				font = "Consolas",
				size = math.max(10, s(14)),
				weight = 700,
				extended = true
			})
		end

		local frame = vgui.Create("EditablePanel")
		hg.armorMenuPanel = frame
		frame:SetSize(s(570), s(530))
		frame:DockPadding(s(18), s(14), s(18), s(14))
		frame:Center()
		frame:MakePopup()
		frame:SetKeyboardInputEnabled(false)
		frame:SetAlpha(0)
		frame:AlphaTo(255, 0.2)

		function frame:Paint(w, h)
			surface.SetDrawColor(9, 9, 9, 180)
			surface.DrawRect(0, 0, w, h)
			hg.VGUI.DrawWONFrame(0, 0, w, h, 180, true)
		end

		local header = vgui.Create("DPanel", frame)
		header:Dock(TOP)
		header:SetTall(s(44))
		header:DockMargin(0, 0, 0, s(10))
		function header:Paint(w, h)
			draw.SimpleText("DROP EQUIPMENT", titleFont, 0, s(18), chalk, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			surface.SetDrawColor(255, 255, 255, 78)
			surface.DrawRect(0, h - 1, w, 1)
		end

		local close = vgui.Create("DButton", header)
		close:Dock(RIGHT)
		close:DockMargin(0, 0, 0, s(12))
		close:SetWide(s(72))
		close:SetText("")
		function close:Paint(w, h)
			hg.VGUI.PaintWONPanel(w, h, self:IsHovered() or self:IsDown())
			draw.SimpleText("CLOSE", noteFont, w * 0.5, h * 0.5, chalk, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
		function close:DoClick()
			frame:Remove()
		end

		local footer = vgui.Create("DPanel", frame)
		footer:Dock(BOTTOM)
		footer:SetTall(s(34))
		footer:DockMargin(0, s(10), 0, 0)
		function footer:Paint(w, h)
			surface.SetDrawColor(255, 255, 255, 78)
			surface.DrawRect(0, 0, w, 1)
			if frame.HasEquipment then
				surface.SetFont(noteFont)
				local hintWidth, hintHeight = surface.GetTextSize(dropHint)
				local keyWidth = surface.GetTextSize("LMB")
				local x = math.floor((w - hintWidth) * 0.5)
				local y = math.floor((h - hintHeight) * 0.5)
				local padding = s(3)
				surface.SetDrawColor(255, 255, 255, 140)
				surface.DrawOutlinedRect(x - padding, y - padding, keyWidth + padding * 2, hintHeight + padding * 2)
				draw.SimpleText(dropHint, noteFont, x, y, chalk)
			end
		end

		local scroll = vgui.Create("DScrollPanel", frame)
		scroll:Dock(FILL)
		function scroll:Paint(w, h)
			if not frame.HasEquipment then
				draw.SimpleText("NO EQUIPMENT", noteFont, w * 0.5, h * 0.5, ash, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
		end

		local bar = scroll:GetVBar()
		bar:SetWide(s(8))
		bar:SetHideButtons(true)
		function bar:Paint(w, h)
			surface.SetDrawColor(23, 23, 23, 255)
			surface.DrawRect(0, 0, w, h)
		end
		function bar.btnGrip:Paint(w, h)
			local shade = (self:IsHovered() or bar.Dragging) and 235 or 108
			surface.SetDrawColor(shade, shade, shade, 255)
			surface.DrawRect(0, 0, w, h)
		end

		function frame:RefreshTbl()
			local items = GetEquipmentItems(LocalPlayer())
			table.sort(items, function(a, b)
				if a.name == b.name then return a.class < b.class end
				return a.name < b.name
			end)

			self.HasEquipment = #items > 0
			scroll:Clear()
			for _, item in ipairs(items) do
				CreateEquipmentCard(scroll, item, s)
			end
		end

		frame:RefreshTbl()
	end

	hook.Add("OnNetVarSet", "equipmentPanelRefresh", function(index, key)
		if key ~= "Armor" and key ~= "Inventory" and key ~= "zc_equipment" then return end
		local frame = hg.armorMenuPanel
		if IsValid(frame) and Entity(index) == LocalPlayer() then frame:RefreshTbl() end
	end)

	hook.Add("OnScreenSizeChanged", "CatatoniaDropEquipmentResize", function()
		if IsValid(hg.armorMenuPanel) then CreateEquipmentMenu() end
	end)

	concommand.Add("hg_get_equipment", function(ply)
		if ply == LocalPlayer() then CreateEquipmentMenu() end
	end)

	hook.Add("radialOptions", "9NVG", function()
		local ply = LocalPlayer()
		local organism = ply.organism or {}
		if not ply:Alive() or organism.otrub then return end

		local goggles = hg.GetEquippedNVG(ply)
		local armors = ply.armors
		local label
		if goggles then
			label = goggles:GetEnabled() and "Disable NVG" or "Enable NVG"
		elseif armors and armors.face and hg.armor.face[armors.face].NVGRender then
			label = ply:GetNWBool("NVG_Enabled", false) and "Disable NVG" or "Enable NVG"
		end
		if not label then return end

		hg.radialOptions[#hg.radialOptions + 1] = {
			function() RunConsoleCommand("hg_enable_nvg") end,
			label,
		}
	end)
end

if SERVER then
	concommand.Add("hg_enable_nvg", function( ply, cmd, args )
		if not IsValid(ply) or not ply:Alive() or not ply.organism or ply.organism.otrub then return end
		local goggles = hg.GetEquippedNVG(ply)
		if goggles then
			goggles:Enable(ply)
			return
		end

		if ply.NVG_CD and ply.NVG_CD > CurTime() then return end
		local armors = ply.armors
		if !armors or !armors["face"] or !hg.armor.face[armors["face"]].NVGRender then return end

		ply.NVG_CD = CurTime() + 1
		hg.RunZManipAnim( ply, "visordown", ply:GetNWBool("NVG_Enabled", false), ply:GetNWBool("NVG_Enabled", false) and 1 or 1.5 )
		local face = armors.face
		timer.Simple(0.5,function()
			if not IsValid(ply) or not ply:Alive() or hg.GetEquippedNVG(ply)
				or not ply.armors or ply.armors.face ~= face then return end
			ply:SetNWBool("NVG_Enabled", !ply:GetNWBool("NVG_Enabled", false))
		end)
	end)

	hook.Add("PlayerDeath","NVG_DisableAfterDeath",function(ply)
		if ply:GetNWBool("NVG_Enabled", false) then
			ply:SetNWBool("NVG_Enabled", false)
		end
	end)
end
