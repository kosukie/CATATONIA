hg.weaponPoser = hg.weaponPoser or {}
local poser = hg.weaponPoser

local rightHand = "ValveBiped.Bip01_R_Hand"
local leftHand = "ValveBiped.Bip01_L_Hand"
local sequences = {
	idle = {"idle", "base_idle", "idle01"},
	fire = {"fire", "shoot", "fire1", "shoot1", "base_fire", "base_fire_1", "base_shoot"},
	reload = {"reload", "base_reload"},
	reload_empty = {"reload_empty", "base_reload_empty", "reload"},
	inspect = {"inspect", "inspect1", "base_inspect"},
	start = {"start", "sgreload_start"},
	insert = {"insert", "sgreload_insert"},
	finish = {"finish", "sgreload_finish"},
	finish_empty = {"finish_empty", "sgreload_finish_empty", "finish", "sgreload_finish"},
}

local function lookup(model, animList, action)
	for _, key in ipairs(sequences[action] or {}) do
		local name = animList and animList[key] or key
		local id = isnumber(name) and name or model:LookupSequence(name)
		if id and id >= 0 and id < model:GetSequenceCount() then return id end
	end
end

local function findSequence(model, animList, action, fraction)
	if not IsValid(model) then return end
	-- Tube-fed weapons animate one insertion between their start and finish sequences.
	if action == "reload" or action == "reload_empty" then
		local start = lookup(model, animList, "start")
		local insert = lookup(model, animList, "insert")
		local finish = lookup(model, animList, action == "reload_empty" and "finish_empty" or "finish")
		if start and insert and finish then
			local index = math.min(math.floor(fraction * 3), 2)
			return ({start, insert, finish})[index + 1], fraction * 3 - index
		end
	end
	return lookup(model, animList, action), fraction
end

local function getDonor(wep, source)
	local path = source and source.WorldModelFake
	if not path or path == wep.WorldModelFake then return end
	if not IsValid(wep.CatPoserDonor) or wep.CatPoserDonor:GetModel() ~= path then
		if IsValid(wep.CatPoserDonor) then wep.CatPoserDonor:Remove() end
		wep.CatPoserDonor = ClientsideModel(path)
		if not IsValid(wep.CatPoserDonor) then return end
		wep.CatPoserDonor:SetNoDraw(true)
		wep.CatPoserDonor:SetModelScale(source.FakeScale or 1, 0)
		wep:CallOnRemove("CatatoniaWeaponPoser.Donor", function(ent)
			if IsValid(ent.CatPoserDonor) then ent.CatPoserDonor:Remove() end
		end)
	end
	return wep.CatPoserDonor
end

local function applyDonorHands(wep, ent, rh, lh, source)
	local rig = getDonor(wep, source)
	if not IsValid(rig) then return end
	local preview = wep.CatPoserPreview
	local action, fraction
	if wep.CatPoserKeyframe then
		action, fraction = "idle", 0
	elseif preview and preview.action ~= "deploy" then
		action, fraction = preview.action, preview.fraction
	elseif preview then
		action, fraction = "idle", 0
	elseif wep.reload then
		local time = math.max(wep.StaminaReloadTime or wep.ReloadTime or 1, 0.1)
		action = wep:Clip1() == 0 and "reload_empty" or "reload"
		fraction = 1 - math.Clamp((wep.reload - CurTime()) / time, 0, 1)
	elseif wep.inspect then
		action, fraction = "inspect", 1 - math.Clamp((wep.inspect - CurTime()) / 5, 0, 1)
	elseif CurTime() - wep:LastShootTime() < 0.3 then
		action, fraction = "fire", math.Clamp((CurTime() - wep:LastShootTime()) / 0.3, 0, 1)
	else
		action, fraction = "idle", 0
	end
	local sequence, cycle = findSequence(rig, source.AnimList, action, fraction)
	if not sequence then return end
	local donorRight, donorLeft = rig:LookupBone(rightHand), rig:LookupBone(leftHand)
	local nativeRight = ent:GetBoneMatrix(rh)
	if not (donorRight and donorLeft and nativeRight) then return end
	rig:SetSequence(sequence)
	rig:SetCycle(cycle)
	rig:InvalidateBoneCache()
	rig:SetupBones()
	local reference = rig:GetBoneMatrix(donorRight)
	if not reference then return end
	local inverse = reference:GetInverse()
	if not inverse then return end
	-- The target's right wrist anchors the donor animation to the held model.
	local retarget = nativeRight * inverse
	if wep.lhandik and hg.CanUseLeftHand(wep:GetOwner()) then
		local donorPalm = rig:GetBoneMatrix(donorLeft)
		if donorPalm then hg.bone_apply_matrix(ent, lh, retarget * donorPalm) end
	end
	for index = 0, rig:GetBoneCount() - 1 do
		local name = rig:GetBoneName(index)
		local left = name:StartWith("ValveBiped.Bip01_L_Finger")
		local right = name:StartWith("ValveBiped.Bip01_R_Finger")
		if (left and wep.lhandik and hg.CanUseLeftHand(wep:GetOwner())) or (right and wep.rhandik) then
			local bone = ent:LookupBone(name)
			local matrix = bone and rig:GetBoneMatrix(index)
			if matrix then ent:SetBoneMatrix(bone, retarget * matrix) end
		end
	end
end

function poser.HandDelta(wep)
	local hands = wep.PoserHands
	if not hands or not wep.handPos or not wep.handAng then return end
	local referencePos, referenceAng = Vector(unpack(hands.referencePos)), Angle(unpack(hands.referenceAng))
	if referencePos == wep.WorldPos and referenceAng == wep.WorldAng then return end
	local extra = wep.WorldAng2 or angle_zero
	local fromPos, fromAng = LocalToWorld(referencePos, referenceAng + extra, wep.handPos, wep.handAng)
	local toPos, toAng = LocalToWorld(wep.WorldPos, wep.WorldAng + extra, wep.handPos, wep.handAng)
	local from, to = Matrix(), Matrix()
	from:SetTranslation(fromPos)
	from:SetAngles(fromAng)
	to:SetTranslation(toPos)
	to:SetAngles(toAng)
	-- Model-space animation is the same at both placements, so it cancels from the world delta.
	return to * from:GetInverseTR()
end

function poser.MoveHandTarget(transform, pos, ang)
	local target = Matrix()
	target:SetTranslation(pos)
	target:SetAngles(ang)
	target = transform * target
	return target:GetTranslation(), target:GetAngles()
end

local jointSuffixes = {"", "1", "2"}

local function fingerBone(ent, side, index)
	local finger, joint = math.floor((index - 1) / 3), (index - 1) % 3 + 1
	return ent:LookupBone("ValveBiped.Bip01_" .. side .. "_Finger" .. finger .. jointSuffixes[joint]), finger
end

local function adjustFingers(ent, side, fingers, baked, bakedWeight)
	if not fingers then return end
	for i, value in ipairs(poser.FingerJoints(fingers, side == "R" and "right" or "left")) do
		local x, y = value[1], value[2]
		if not baked and x == 0 and y == 0 then continue end
		local index, finger = fingerBone(ent, side, i)
		local matrix = index and ent:GetBoneMatrix(index)
		if matrix then
			local pose = baked and baked[i]
			local parent = pose and ent:GetBoneMatrix(ent:GetBoneParent(index))
			if parent then
				local pos, ang = LocalToWorld(Vector(pose[1], pose[2], pose[3]), Angle(pose[4], pose[5], pose[6]),
					parent:GetTranslation(), parent:GetAngles())
				matrix:SetTranslation(LerpVector(bakedWeight or 1, matrix:GetTranslation(), pos))
				matrix:SetAngles(LerpAngle(bakedWeight or 1, matrix:GetAngles(), ang))
			end
			local turn = Matrix()
			-- Sandbox maps the thumb's two axes in the opposite order.
			turn:SetAngles(finger == 0 and Angle(y, x, 0) or Angle(x, y, 0))
			hg.bone_apply_matrix(ent, index, matrix * turn)
		end
	end
end

local function adjustHand(ent, bone, active, offset, rotation, correction, preview, side, hands, grip)
	local matrix = bone and ent:GetBoneMatrix(bone)
	if not matrix then return end
	if active and correction then
		matrix = correction * matrix
		hg.bone_apply_matrix(ent, bone, matrix)
	end
	local pos, ang = matrix:GetTranslation(), matrix:GetAngles()
	if preview then preview[side == "R" and "rhik" or "lhik"] = {pos, ang} end
	if not active then return end
	if grip then grip.pos, grip.ang = pos, ang end
	offset, rotation = offset or vector_origin, rotation or angle_zero
	if offset ~= vector_origin or rotation ~= angle_zero then
		local newPos, newAng = LocalToWorld(offset, rotation, pos, ang)
		local target = Matrix()
		target:SetTranslation(newPos)
		target:SetAngles(newAng)
		target:SetScale(matrix:GetScale())
		hg.bone_apply_matrix(ent, bone, target)
	end
	local hand = side == "R" and "right" or "left"
	if hands then adjustFingers(ent, side, hands[hand .. "Fingers"], hands[hand .. "FingerPose"], hands.bakedFingerWeight) end
end

function poser.AdjustHands(wep, ent, rh, lh, correction)
	local preview, hands = wep.CatPoserPreview, wep.PoserHands
	local source = preview and preview.source or wep.CatPoserSource
	if source then applyDonorHands(wep, ent, rh, lh, source) end
	local owner = wep:GetOwner()
	adjustHand(ent, rh, wep.rhandik and hg.CanUseRightHand(owner), wep.RHIKPos, wep.RHIKAng,
		correction, preview, "R", hands, wep.CatPoserGrip)
	adjustHand(ent, lh, wep.lhandik and hg.CanUseLeftHand(owner), wep.LHIKPos, wep.LHIKAng,
		correction, preview, "L", hands)
end

function poser.RollElbow(wep, segments, side)
	local hands = IsValid(wep) and wep.PoserHands
	local roll = hands and hands[side .. "Elbow"]
	if not roll or roll == 0 then return end
	local shoulder = segments[1].Pos
	local axis = segments[3].Pos - shoulder
	if axis:LengthSqr() < 0.0001 then return end
	local rotation = Angle()
	rotation:RotateAroundAxis(axis:GetNormalized(), roll)
	local pole = segments[2].Pos - shoulder
	pole:Rotate(rotation)
	segments[2].Pos = shoulder + pole
end

function poser.StartAnimation(state, action)
	state.action, state.elapsed = action, 0
end

local function prepareAnimation(wep, state, preview, set, job)
	local action = job and job.clip.slot or state.action
	local model = wep:GetWM()
	local reload = action == "reload" or action == "reload_empty"
	local duration = reload and math.Clamp(wep.ReloadTime or 3, 0.2, 20) or (action == "fire" and 0.28 or 5)
	if job then duration = job.duration end
	if not job and action ~= "idle" and state.elapsed >= duration then
		poser.StartAnimation(state, "idle")
		action, reload = "idle", false
	end
	local fraction = action == "idle" and (state.elapsed % 1) or math.Clamp(state.elapsed / duration, 0, 1)
	if job then fraction = job.sampleTime / job.duration end
	preview.action, preview.fraction = action, fraction
	local sequence, cycle
	if wep:ShouldUseFakeModel() then sequence, cycle = findSequence(model, wep.AnimList, action, fraction) end
	local nativeSequence = sequence ~= nil
	if not sequence then sequence, cycle = findSequence(model, wep.AnimList, "idle", 0) end
	preview.sequence, preview.cycle = sequence, cycle
	preview.kickPos = vector_origin
	set("LHPosOffset", Vector())
	set("LHAngOffset", Angle())
	set("RHPosOffset", Vector())
	set("RHAngOffset", Angle())
	set("WepAngOffset", Angle())
	set("angvel", Angle())
	set("ReloadSlideOffset", 0)
	set("reload", nil)
	if job then
		set("deploy", action == "deploy" and CurTime() + duration * (1 - fraction) or nil)
		set("inspect", action == "inspect" and CurTime() + duration * (1 - fraction) or nil)
	end

	if reload and (not wep:ShouldUseFakeModel() or job) then
		set("StaminaReloadTime", duration)
		set("reload", CurTime() + duration * (1.15 - fraction) + 0.05)
		if (not wep:ShouldUseFakeModel() or not nativeSequence)
			and wep:AnimationReload(math.ease.InOutQuad(fraction), duration, {empty = action == "reload_empty"}) and not job then
			poser.StartAnimation(state, "idle")
		end
	elseif action == "inspect" and (job or not nativeSequence) then
		wep:AnimationInspect(math.ease.InOutQuad(fraction), true)
		if not job and wep.WepAngOffset == angle_zero and #wep.InspectAnimWepAng == 1 then
			wep.WepAngOffset = Angle(-12, 16, -25) * math.sin(fraction * math.pi) ^ 2
		end
	elseif action == "fire" then
		local kick = math.sin(math.pi * math.sqrt(fraction)) ^ 2
		local force = math.Clamp((wep.Primary.Force or 50) / 55, 0.35, 3) * (wep.AnimShootMul or 1)
		preview.kickPos = Vector(-1.35 * kick * force, 0, 0)
		wep.WepAngOffset = Angle(-7 * kick * force, 0, 2 * kick * force)
	end
end

local function setKeyframePose(wep, data, set, live)
	for _, field in ipairs(poser.fields) do
		set(field[1], field[2](unpack(data.pose[field[1]])))
	end
	set("PoserHands", data.hands)
	set("CatPoserWeaponLockWeight", data.weaponLockWeight)
	if not live then
		set("LHPosOffset", Vector())
		set("LHAngOffset", Angle())
		set("RHPosOffset", Vector())
		set("RHAngOffset", Angle())
		set("WepAngOffset", Angle())
		set("angvel", Angle())
		set("ReloadSlideOffset", 0)
	end
	local offsets = {}
	for id, offset in pairs(wep.PoserAttachmentPoses or {}) do offsets[id] = offset end
	for id, offset in pairs(data.attachmentPoses) do
		offsets[id] = {Pos = Vector(unpack(offset.Pos)), Ang = Angle(unpack(offset.Ang))}
	end
	set("PoserAttachmentPoses", offsets)
end

function poser.SetAnimationIdleSequence(wep, model, live)
	local sequence, cycle = findSequence(model, wep.AnimList, "idle", 0)
	sequence, cycle = sequence or 0, cycle or 0
	if live then
		local duration = model:SequenceDuration(sequence)
		if wep.seq == sequence and wep.cycling and wep.animspeed and wep.animspeed > 0 then
			cycle = ((CurTime() - (wep.animtime or CurTime())) / wep.animspeed) % 1
		elseif duration > 0 then
			cycle = (CurTime() / duration) % 1
		end
	end
	model:SetSequence(sequence)
	model:SetCycle(cycle)
	model:InvalidateBoneCache()
end

function poser.DrawAnimationMagazine(wep, model, playback)
	for _, key in ipairs(playback.drops) do
		local pos, ang = wep:GetMagazinePose(Vector(unpack(key.pose.MagPos)), Angle(unpack(key.pose.MagAng)))
		local dropped = hg.CreateMag and hg.CreateMag(wep, wep.PoserMagazineVelocity or Vector(0, -20, -35),
			nil, true, pos, ang)
		if IsValid(dropped) then
			SafeRemoveEntityDelayed(dropped, 8)
			if playback.previewDrops then playback.previewDrops[#playback.previewDrops + 1] = dropped end
		end
	end
	table.Empty(playback.drops)
	if playback.magHidden or not wep.MagModel or wep.DrawWorldModelGeometry or wep:GetPoserMagazineBone(model) then return end
	if not IsValid(model.CatAnimatorMagazine) then
		local magazine = ClientsideModel(wep.MagModel)
		if not IsValid(magazine) then return end
		magazine:SetNoDraw(true)
		model.CatAnimatorMagazine = magazine
		model:CallOnRemove("CatatoniaWeaponAnimator.Magazine", function() SafeRemoveEntity(magazine) end)
	end
	local magazine = model.CatAnimatorMagazine
	local pos, ang = wep:GetMagazinePose()
	magazine:SetPos(pos)
	magazine:SetAngles(ang)
	magazine:SetupBones()
	magazine:DrawModel()
end

local function applyTemporarily(wep, callback)
	local original = {}
	local function set(name, value)
		if not original[name] then original[name] = {wep[name]} end
		wep[name] = value
	end
	local ok, failure = xpcall(function() callback(set) end, debug.traceback)
	for name, value in pairs(original) do wep[name] = value[1] end
	return ok, failure
end

function poser.ApplyWeaponRightHandLock(wep, model, ent, ply, bonesReady)
	local preview = wep.CatPoserPreview
	local grip = {}
	local ok, failure = applyTemporarily(wep, function(set)
		set("CatPoserGrip", grip)
		if not bonesReady then ent:SetupBones() end
		hg.MainTPIKFunction(ent, ply, wep, function(wrist)
			if not grip.pos then return end
			local base, solved = Matrix(), Matrix()
			base:SetTranslation(grip.pos)
			base:SetAngles(grip.ang)
			local weight = wep.CatPoserWeaponLockWeight or 1
			solved:SetTranslation(LerpVector(weight, grip.pos, wrist:GetTranslation()))
			solved:SetAngles(LerpAngle(weight, grip.ang, wrist:GetAngles()))
			-- Preserve the model's transform relative to the wrist before applying RHIK.
			local delta = solved * base:GetInverseTR()
			local pos, ang = poser.MoveHandTarget(delta, model:GetPos(), model:GetAngles())
			model:SetPos(pos)
			model:SetAngles(ang)
			model:SetRenderOrigin(pos)
			model:SetRenderAngles(ang)
			model:InvalidateBoneCache()
			model:SetupBones()
			wep.desiredPos, wep.desiredAng = pos, ang
			if preview then preview.weaponGripDelta = delta end
			return delta
		end)
	end)
	if not ok then error(failure, 0) end
	return true
end

function poser.WithAnimatedWeapon(wep, drawWeapon)
	if not IsValid(wep) or wep.CatPoserPreview or wep.CatPoserKeyframe then return drawWeapon() end
	local playback = wep.CatPoserPlayback
	if not playback then return drawWeapon() end
	local owner = wep:GetOwner()
	local time = CurTime()
	local ending = playback.start + playback.duration
	if not IsValid(owner) or owner.GetActiveWeapon and owner:GetActiveWeapon() ~= wep or time > ending + 0.1 then
		return drawWeapon()
	end
	poser.AdvanceKeyframePlayback(wep, playback.action, time)
	if time >= ending and #playback.drops == 0 then return drawWeapon() end
	local frame = poser.PlaybackFrame(playback, time)
	local default = poser.DefaultLeftHandIK(wep)
	if playback.sampleFrame ~= frame then
		playback.sampleFrame = frame
		playback.sample = poser.SampleAnimation(playback.clip, frame, default)
	end
	local weight = poser.AnimationBlendWeight(time - playback.start, playback.duration)
	local pose = playback.sample
	if weight < 1 then
		local keys = playback.clip.keys
		local endpoint = frame < playback.clip.durationFrames * 0.5 and keys[1] or keys[#keys]
		pose = poser.BlendAnimationPose(poser.Snapshot(wep), pose, weight, default, endpoint)
	end
	local ok, failure = applyTemporarily(wep, function(set)
		set("CatPoserKeyframe", playback)
		local leftIK = pose.leftIKWeight
		if leftIK == nil then
			leftIK = poser.LeftHandIKEnabled(pose.hands, default) and 1 or 0
		end
		set("CatPoserLeftIK", leftIK)
		setKeyframePose(wep, pose, set, true)
		drawWeapon()
	end)
	if not ok then
		poser.CancelKeyframePlayback(wep)
		ErrorNoHalt("[Weapon Animator] " .. failure .. "\n")
	end
end

local function captureFrames(wep, ent, state, preview)
	local model = wep:GetWM()
	if not IsValid(model) or not wep.handPos or not wep.handAng then return end
	state.frames.world = {wep.handPos, wep.handAng}
	if preview.weaponGripDelta then
		state.frames.world = {poser.MoveHandTarget(preview.weaponGripDelta, wep.handPos, wep.handAng)}
	end
	local pos, ang = model:GetPos(), model:GetAngles()
	if wep:ShouldUseFakeModel() then
		local fake = Matrix()
		fake:SetTranslation(wep.FakePos)
		fake:SetAngles(wep.FakeAng)
		local inverse = fake:GetInverse()
		pos, ang = LocalToWorld(inverse:GetTranslation(), inverse:GetAngles(), pos, ang)
	end
	local muzzlePos, muzzleAng = LocalToWorld(wep.LocalMuzzlePos, wep.LocalMuzzleAng, pos, ang)
	local sight = wep:GetCameraOverride({origin = wep:GetOwner():EyePos(), angles = state.eyeAngles})
	if sight then
		pos = LocalToWorld(-Vector(unpack(state.data.zoomReference)), angle_zero, sight, muzzleAng)
	end
	state.frames.zoom = {pos, muzzleAng, state.eyeAngles}
	local magPos, magAng, magBase, magAxes = wep:GetMagazinePose()
	if magPos then
		state.frames.mag = {magBase, magAxes}
		state.magPos, state.magAng = magPos, magAng
		state.magPath = wep.MagModel or "models/weapons/upgrades/w_magazine_m1a1_30.mdl"
	end
	state.frames.rhik, state.frames.lhik = preview.rhik, preview.lhik
	local wrist = ent:LookupBone(rightHand)
	local hand = wrist and ent:GetBoneMatrix(wrist)
	local focus = hand and hand:GetTranslation() or wep.handPos
	if muzzlePos:DistToSqr(focus) < 80 ^ 2 then focus = LerpVector(0.35, focus, muzzlePos) end
	state.focus = focus
end

local function freezeCharacter(ent, state)
	local origin, model = ent:GetPos(), ent:GetModel()
	local frozen = state.frozenCharacter
	if not frozen or frozen.entity ~= ent or frozen.model ~= model then
		local bones = {}
		for bone = 0, ent:GetBoneCount() - 1 do
			local matrix = ent:GetBoneMatrix(bone)
			if matrix then bones[bone] = Matrix(matrix) end
		end
		if not next(bones) then return end
		frozen = {entity = ent, model = model, origin = origin, bones = bones}
		state.frozenCharacter = frozen
	end

	local movement = origin - frozen.origin
	for bone, matrix in pairs(frozen.bones) do
		if not movement:IsZero() then
			matrix = Matrix(matrix)
			matrix:SetTranslation(matrix:GetTranslation() + movement)
		end
		ent:SetBoneMatrix(bone, matrix)
	end
	return frozen
end

local function matrixOf(ent, name)
	local bone = ent:LookupBone(name)
	local matrix = bone and ent:GetBoneMatrix(bone)
	return matrix and Matrix(matrix)
end

local function saveTransform(pose, prefix, pos, ang, previous)
	local name = prefix .. "Ang"
	local prior = previous and previous[name]
	local angles = {ang.p, ang.y, ang.r}
	if prior then
		for i, value in ipairs(angles) do angles[i] = prior[i] + math.AngleDifference(value, prior[i]) end
	end
	pose[prefix .. "Pos"], pose[name] = {pos.x, pos.y, pos.z}, angles
end

local function captureFingerPose(ent, side)
	local joints = {}
	for index = 1, poser.fingerJointCount do
		local bone = fingerBone(ent, side, index)
		local joint = bone and ent:GetBoneMatrix(bone)
		local parent = joint and ent:GetBoneMatrix(ent:GetBoneParent(bone))
		if not parent then return end
		local pos, ang = WorldToLocal(joint:GetTranslation(), joint:GetAngles(), parent:GetTranslation(), parent:GetAngles())
		joints[index] = {pos.x, pos.y, pos.z, ang.p, ang.y, ang.r}
	end
	return joints
end

local function importFrame(wep, ent, preview, job)
	local model = wep:GetWM()
	if not IsValid(model) or not wep.handPos or not wep.handAng then
		job.failure = "Не удалось считать положение модели оружия."
		return
	end
	local previous = job.clip.keys[#job.clip.keys]
	local priorPose = previous and previous.pose
	if job.sample then
		local sample = job.sample
		for prefix, matrix in pairs(sample.wrists) do
			local base = preview[prefix:lower()]
			if base then
				local pos, ang = WorldToLocal(matrix:GetTranslation(), matrix:GetAngles(), base[1], base[2])
				saveTransform(sample.key.pose, prefix, pos, ang, priorPose)
			end
		end
		if sample.magazine then
			local pos, ang = wep:GetImportedMagazineOffset(model, sample.magazine)
			if pos then saveTransform(sample.key.pose, "Mag", pos, ang, priorPose) end
		elseif sample.magazinePose then
			local _, _, base, axes = wep:GetMagazinePose()
			if base then
				local pos, ang = WorldToLocal(sample.magazinePose[1], sample.magazinePose[2], base, axes)
				saveTransform(sample.key.pose, "Mag", pos, ang, priorPose)
			end
		end
		job.clip.keys[#job.clip.keys + 1] = sample.key
		job.sample = nil
		if job.frame == job.clip.durationFrames then
			job.done = true
		else
			job.sampleIndex = job.sampleIndex + 1
			job.sampleTime = math.min(job.duration, job.sampleIndex * poser.animationImportInterval)
			job.frame = math.Round(job.sampleTime * poser.animationFPS)
			if job.frame == job.clip.durationFrames then job.sampleTime = job.duration end
		end
		return
	end

	local pos, ang = model:GetPos(), model:GetAngles()
	if wep:ShouldUseFakeModel() then
		local fake = Matrix()
		fake:SetTranslation(wep.FakePos)
		fake:SetAngles(wep.FakeAng)
		local inverse = fake:GetInverseTR()
		pos, ang = LocalToWorld(inverse:GetTranslation(), inverse:GetAngles(), pos, ang)
	end
	ang:RotateAroundAxis(ang:Forward(), 180)
	pos, ang = WorldToLocal(pos, ang, unpack(job.anchor))
	local data = table.Copy(job.source)
	saveTransform(data.pose, "World", pos, ang - (wep.WorldAng2 or angle_zero), priorPose)
	local hands = data.hands
	hands.referencePos, hands.referenceAng = table.Copy(data.pose.WorldPos), table.Copy(data.pose.WorldAng)
	hands.leftIK = job.leftIK
	-- The native weapon motion is already baked into WorldPos and WorldAng.
	hands.lockWeapon = false
	hands.rightFingerPose = captureFingerPose(ent, "R")
	hands.leftFingerPose = captureFingerPose(ent, "L")
	if hands.rightFingerPose then hands.rightFingers = poser.FingerJoints({0, 0, 0, 0, 0}, "right") end
	if hands.leftFingerPose then hands.leftFingers = poser.FingerJoints({0, 0, 0, 0, 0}, "left") end
	data.pose.RHIKPos, data.pose.RHIKAng = {0, 0, 0}, {0, 0, 0}
	data.pose.LHIKPos, data.pose.LHIKAng = {0, 0, 0}, {0, 0, 0}
	local events = {}
	local visible = preview.magazineVisible ~= false
	if visible ~= job.magazineVisible then events[1] = {kind = visible and "mag_in" or "mag_out"} end
	job.magazineVisible = visible
	local magazinePose
	if not preview.magazineMatrix and wep.MagModel then
		local magPos, magAng = wep:GetMagazinePose()
		if magPos then
			magAng:RotateAroundAxis(magAng:Up(), 90)
			magazinePose = {magPos, magAng}
		end
	end
	job.sample = {
		key = {frame = job.frame, pose = data.pose, hands = hands, attachmentPoses = data.attachmentPoses, events = events},
		wrists = {RHIK = matrixOf(ent, rightHand), LHIK = matrixOf(ent, leftHand)},
		magazine = preview.magazineMatrix,
		magazinePose = magazinePose,
	}
end

function poser.RenderPreview(ent, ply, wep)
	local state = poser.session
	if not state or ply ~= LocalPlayer() or wep ~= state.wep or poser.ActiveWeapon(ply) ~= wep then return false end
	local job = state.animator and state.animator.importJob
	if state.rendering then return state.freezeCharacter or job ~= nil end
	if job and (job.done or job.failure) then job = nil end
	local sample = job and job.sample
	local capture = job and job.renderFrame ~= FrameNumber()
	state.rendering = true
	local ok, failure = applyTemporarily(wep, function(set)
		local preview = {source = state.source, attachmentFrames = {}, attachmentDraft = state.attachmentDraft}
		set("CatPoserPreview", preview)
		local animator = state.animator
		local data = state.data
		local previewWeight = animator and animator.previewWeight
		local live = not job and previewWeight ~= nil
		if live then
			local clip = animator.clip
			local endpoint = animator.frame < clip.durationFrames * 0.5 and clip.keys[1] or clip.keys[#clip.keys]
			data = poser.BlendAnimationPose(state.animationBase, data, previewWeight, state.defaultLeftIK, endpoint)
		end
		local leftIK = poser.LeftHandIKEnabled(data.hands, state.defaultLeftIK) and 1 or 0
		if data.leftIKWeight ~= nil or live then
			state.leftIKWeight = data.leftIKWeight or leftIK
		elseif state.leftIKFrame ~= FrameNumber() then
			state.leftIKWeight = math.Approach(state.leftIKWeight or leftIK, leftIK, RealFrameTime() * 5)
		end
		state.leftIKFrame = FrameNumber()
		set("CatPoserLeftIK", state.leftIKWeight or leftIK)
		if not state.animator or job and not sample then
			local data = job and job.source or state.data
			set("PoserHands", data.hands)
			for _, field in ipairs(poser.fields) do
				set(field[1], field[2](unpack(data.pose[field[1]])))
			end
		end
		if state.source then
			for name, value in pairs(poser.PresetFields(wep, state.source)) do set(name, value) end
		end
		if not IsValid(wep:GetWM()) then wep:CreateWorldModel() end
		if job then
			preview.importAnchor = job.anchor
			preview.captureAnimation = not sample
			preview.attachmentDraft = job.source.attachmentPoses
			-- Measure the offset from the engaged rig so the key stays editable when IK is enabled later.
			local enabled = sample ~= nil
			if not sample then
				local action = job.clip.slot
				enabled = action == "reload" or action == "reload_empty"
					or poser.LeftHandIKEnabled(job.source.hands, state.defaultLeftIK)
			end
			set("CatPoserLeftIK", enabled and 1 or 0)
		end
		if state.animator and (not job or sample) then
			preview.kickPos = vector_origin
			preview.sequence = findSequence(wep:GetWM(), wep.AnimList, "idle", 0) or 0
			preview.cycle = 0
			set("reload", nil)
			set("inspect", nil)
			set("deploy", nil)
			set("CatPoserKeyframe", sample and job.baseline or state.animator)
			if live then preview.attachmentDraft = data.attachmentPoses end
			preview.liveIdle = live and not state.freezeCharacter
			setKeyframePose(wep, sample and sample.key or data, set, preview.liveIdle)
		else
			prepareAnimation(wep, state, preview, set, job)
		end
		-- Freeze the base skeleton before solving the weapon's current hand targets.
		if job then
			ent:SetupBones()
			freezeCharacter(ent, job)
		elseif state.freezeCharacter then
			ent:SetupBones()
			preview.frozenCharacter = freezeCharacter(ent, state)
		end
		local bonesReady = state.freezeCharacter or job ~= nil
		if not hg.RenderWeapons(ent, ply, bonesReady) then
			if not bonesReady then ent:SetupBones() end
			hg.MainTPIKFunction(ent, ply, wep)
		end
		captureFrames(wep, ent, state, preview)
		state.attachmentFrames = preview.attachmentFrames
		if capture then
			importFrame(wep, ent, preview, job)
			job.renderFrame = FrameNumber()
			job.lastSample = RealTime()
		end
	end)
	state.rendering = false
	if not ok then
		ErrorNoHalt("[Weapon Poser] " .. failure .. "\n")
		if job then
			job.failure = "Не удалось считать штатную анимацию."
			return true
		end
		state.panel:Remove()
		return false
	end
	return true
end
