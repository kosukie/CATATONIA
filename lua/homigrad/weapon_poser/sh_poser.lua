hg.weaponPoser = hg.weaponPoser or {}
local poser = hg.weaponPoser

poser.directory = "catatonia_poser"
poser.maxJSON = 32768
poser.maxAttachmentPoses = 128
poser.fields = {
	{"WorldPos", Vector}, {"WorldAng", Angle},
	{"ZoomPos", Vector}, {"ZoomAng", Angle},
	{"MagPos", Vector}, {"MagAng", Angle},
	{"LHIKPos", Vector}, {"LHIKAng", Angle},
	{"RHIKPos", Vector}, {"RHIKAng", Angle},
}
poser.defaults = {MagPos = Vector(0, 5, 0)}
poser.saved = poser.saved or {}

local gripFields = {"RHPos", "LHPos", "LHAng", "HoldType", "hold_type", "OneHanded"}
local trackFields = {
	"ReloadAnimLH", "ReloadAnimLHAng", "ReloadAnimRH", "ReloadAnimRHAng", "ReloadAnimWepAng",
	"ReloadSlideAnim", "InspectAnimLH", "InspectAnimLHAng", "InspectAnimRH", "InspectAnimRHAng", "InspectAnimWepAng",
}

function poser.IsClass(class)
	return isstring(class) and #class <= 80 and class:match("^[a-z0-9_%-]+$") ~= nil
end

function poser.IsWeaponClass(class)
	return poser.IsClass(class) and weapons.IsBasedOn(class, "homigrad_base")
end

function poser.ActiveWeapon(ply)
	if not IsValid(ply) or not ply:IsAdmin() or not ply:Alive() or ply:InVehicle() or IsValid(ply.FakeRagdoll) then return end
	local wep = ply:GetActiveWeapon()
	if IsValid(wep) and poser.IsWeaponClass(wep:GetClass()) and wep.WorldModel_Transform then return wep end
end

function poser.GetPreset(class)
	if not poser.IsWeaponClass(class) then return end
	local source = weapons.Get(class)
	if source and source.Spawnable and isstring(source.Category) and source.Category:StartWith("Weapons - ") then return source end
end

function poser.GetValue(wep, name)
	if name == "MagPos" then return wep.MagPos or wep.lmagpos2 or poser.defaults.MagPos end
	if name == "MagAng" then return wep.MagAng or wep.lmagang2 or angle_zero end
	return wep[name] or (name:sub(-3) == "Ang" and angle_zero or vector_origin)
end

local function components(input, limit, count)
	if not istable(input) or table.Count(input) ~= count then return end
	local values = {}
	for i = 1, count do
		local value = input[i] or input[tostring(i)]
		if not isnumber(value) or value ~= value or math.abs(value) > limit then return end
		values[i] = math.Round(value, 4)
	end
	return values
end

local function triplet(input, limit)
	return components(input, limit, 3)
end

local function attachmentPoses(input, angleLimit)
	if not istable(input) or table.Count(input) > poser.maxAttachmentPoses then return end
	local clean = {}
	for id, offset in pairs(input) do
		if not poser.IsClass(id) or id == "empty" or not istable(offset) then return end
		local pos, ang = triplet(offset.Pos, 512), triplet(offset.Ang, angleLimit)
		if not pos or not ang then return end
		clean[id] = {Pos = pos, Ang = ang}
	end
	return clean
end

poser.fingerJointCount = 15
local jointWeights = {0.44, 0.35, 0.21}

function poser.FingerJoints(values, side)
	if istable(values[1]) then return values end
	local joints = {}
	local sign = side == "right" and 1 or -1
	for finger, curl in ipairs(values) do
		for joint, weight in ipairs(jointWeights) do
			local bend = curl * sign * weight
			joints[(finger - 1) * 3 + joint] = finger == 1 and {bend, 0} or {0, bend}
		end
	end
	return joints
end

local function validateFingers(values, side)
	if not istable(values) then return end
	if table.Count(values) == 5 then
		local legacy = components(values, 120, 5)
		values = legacy and poser.FingerJoints(legacy, side)
	end
	if not values or table.Count(values) ~= poser.fingerJointCount then return end
	local clean = {}
	for i = 1, poser.fingerJointCount do
		clean[i] = components(values[i] or values[tostring(i)], 60, 2)
		if not clean[i] then return end
	end
	return clean
end

local function handSettings(pose, hands, angleLimit)
	if hands == nil then
		return {lock = false, referencePos = table.Copy(pose.WorldPos), referenceAng = table.Copy(pose.WorldAng),
			rightElbow = 0, leftElbow = 0, rightFingers = poser.FingerJoints({0, 0, 0, 0, 0}, "right"),
			leftFingers = poser.FingerJoints({0, 0, 0, 0, 0}, "left")}
	end
	if not istable(hands) or not isbool(hands.lock)
		or (hands.lockWeapon ~= nil and not isbool(hands.lockWeapon))
		or (hands.leftIK ~= nil and not isbool(hands.leftIK)) then return end
	local referencePos = triplet(hands.referencePos, 512)
	local referenceAng = triplet(hands.referenceAng, angleLimit or 360)
	local rightFingers = validateFingers(hands.rightFingers, "right")
	local leftFingers = validateFingers(hands.leftFingers, "left")
	local elbows = components({hands.rightElbow, hands.leftElbow}, 180, 2)
	if not (referencePos and referenceAng and rightFingers and leftFingers and elbows) then return end
	return {lock = hands.lock, lockWeapon = hands.lockWeapon, leftIK = hands.leftIK, referencePos = referencePos, referenceAng = referenceAng,
		rightElbow = elbows[1], leftElbow = elbows[2], rightFingers = rightFingers, leftFingers = leftFingers}
end

function poser.DefaultLeftHandIK(wep)
	local original = wep.CatatoniaOriginalGrip and wep.CatatoniaOriginalGrip.OneHanded
	if original then return not original[1] end
	return not wep.OneHanded
end

function poser.LeftHandIKEnabled(hands, default)
	if hands.leftIK ~= nil then return hands.leftIK end
	return default == true
end

function poser.Validate(data, class, angleLimit)
	if not istable(data) or data.version ~= 1 or data.class ~= class or not poser.IsWeaponClass(class) then return end
	if not istable(data.pose) then return end
	local clean = {version = 1, class = class, pose = {}}
	for _, field in ipairs(poser.fields) do
		local name = field[1]
		local value = data.pose[name]
		if value == nil and data.hands == nil and name:StartWith("RHIK") then value = {0, 0, 0} end
		clean.pose[name] = triplet(value, field[2] == Angle and (angleLimit or 360) or 512)
		if not clean.pose[name] then return end
	end
	clean.zoomReference = triplet(data.zoomReference or data.pose.ZoomPos, 512)
	if not clean.zoomReference then return end
	clean.hands = handSettings(clean.pose, data.hands, angleLimit)
	if not clean.hands then return end
	if data.attachmentPoses ~= nil then
		clean.attachmentPoses = attachmentPoses(data.attachmentPoses, angleLimit or 360)
		if not clean.attachmentPoses then return end
	end
	if data.animationSource ~= nil then
		if data.animationSource == class or not poser.GetPreset(data.animationSource) then return end
		clean.animationSource = data.animationSource
	end
	return clean
end

function poser.Snapshot(wep)
	local data = {version = 1, class = wep:GetClass(), pose = {}, animationSource = wep.PoserAnimationSource}
	for _, field in ipairs(poser.fields) do
		local value = poser.GetValue(wep, field[1])
		data.pose[field[1]] = {value[1], value[2], value[3]}
	end
	local reference = wep.PoserZoomReference or poser.GetValue(wep, "ZoomPos")
	data.zoomReference = {reference[1], reference[2], reference[3]}
	data.hands = handSettings(data.pose, wep.PoserHands) or handSettings(data.pose)
	data.attachmentPoses = {}
	for id, offset in pairs(wep.PoserAttachmentPoses or {}) do
		local pos, ang = offset.Pos, offset.Ang
		data.attachmentPoses[id] = {Pos = {pos[1], pos[2], pos[3]}, Ang = {ang[1], ang[2], ang[3]}}
	end
	return data
end

function poser.ApplyFields(wep, data)
	for _, field in ipairs(poser.fields) do
		local name, constructor = field[1], field[2]
		wep[name] = constructor(unpack(data.pose[name]))
	end
	wep.PoserAnimationSource = data.animationSource
	wep.PoserZoomReference = Vector(unpack(data.zoomReference))
	wep.PoserHands = table.Copy(data.hands)
	if data.attachmentPoses then
		local offsets = {}
		for id, offset in pairs(data.attachmentPoses) do
			offsets[id] = {Pos = Vector(unpack(offset.Pos)), Ang = Angle(unpack(offset.Ang))}
		end
		wep.PoserAttachmentPoses = offsets
	end
end

function poser.HasLeftHandPose(wep)
	local hands = wep.PoserHands
	if hands.lock or hands.leftElbow ~= 0 or wep.LHIKPos ~= nil and wep.LHIKPos ~= vector_origin
		or wep.LHIKAng ~= nil and wep.LHIKAng ~= angle_zero then return true end
	for _, joint in ipairs(poser.FingerJoints(hands.leftFingers, "left")) do
		if joint[1] ~= 0 or joint[2] ~= 0 then return true end
	end
	return false
end

function poser.PresetFields(wep, source)
	local values = {}
	for _, name in ipairs(gripFields) do values[name] = source[name] end
	values.OneHanded = source.OneHanded or false
	values.hold_type = source.hold_type or ((source.IsPistol or source.HoldType == "pistol" or source.HoldType == "revolver") and "pistol_hold2" or "ak_hold")
	for _, name in ipairs(trackFields) do values[name] = source[name] end
	if wep.WorldModelFake and source.WorldModelFake == wep.WorldModelFake then
		values.AnimList = source.AnimList
	end
	return values
end

function poser.ApplySaved(wep)
	if not IsValid(wep) or not wep:IsWeapon() then return end
	local class = wep:GetClass()
	local data = poser.saved[class]
	if data and (not data.hands or not istable(data.hands.rightFingers[1])) then
		data = poser.Validate(data, class)
		poser.saved[class] = data
	end
	if not data and not wep.PoserAnimationSource then return end
	if data then poser.ApplyFields(wep, data) end
	local sourceClass = wep.PoserAnimationSource
	if wep.CatatoniaAppliedAnimationSource == sourceClass then return end

	for name, original in pairs(wep.CatatoniaOriginalGrip or {}) do wep[name] = original[1] end
	wep.CatatoniaOriginalGrip = {}
	local source = poser.GetPreset(sourceClass)
	if source then
		for name, value in pairs(poser.PresetFields(wep, source)) do
			wep.CatatoniaOriginalGrip[name] = {wep[name]}
			wep[name] = istable(value) and table.Copy(value) or value
		end
	end
	wep.CatPoserSource = source
	wep.CatatoniaAppliedAnimationSource = sourceClass
end

function poser.ApplyClass(class, data)
	poser.saved[class] = data
	for _, wep in ipairs(ents.FindByClass(class)) do poser.ApplySaved(wep) end
end

function poser.ToLua(data)
	local lines = {"-- BEGIN CATATONIA POSER"}
	for _, field in ipairs(poser.fields) do
		local name = field[1]
		local constructor = field[2] == Angle and "Angle" or "Vector"
		local x, y, z = unpack(data.pose[name])
		lines[#lines + 1] = string.format("SWEP.%s = %s(%.4f, %.4f, %.4f)", name, constructor, x, y, z)
	end
	if data.animationSource then
		lines[#lines + 1] = string.format("SWEP.PoserAnimationSource = %q", data.animationSource)
	end
	lines[#lines + 1] = string.format("SWEP.PoserZoomReference = Vector(%.4f, %.4f, %.4f)", unpack(data.zoomReference))
	local hands = data.hands
	lines[#lines + 1] = "SWEP.PoserHands = {"
	lines[#lines + 1] = "\tlock = " .. tostring(hands.lock) .. ","
	if hands.lockWeapon ~= nil then lines[#lines + 1] = "\tlockWeapon = " .. tostring(hands.lockWeapon) .. "," end
	if hands.leftIK ~= nil then lines[#lines + 1] = "\tleftIK = " .. tostring(hands.leftIK) .. "," end
	lines[#lines + 1] = string.format("\treferencePos = {%.4f, %.4f, %.4f},", unpack(hands.referencePos))
	lines[#lines + 1] = string.format("\treferenceAng = {%.4f, %.4f, %.4f},", unpack(hands.referenceAng))
	for _, side in ipairs({"right", "left"}) do
		lines[#lines + 1] = string.format("\t%sElbow = %.4f,", side, hands[side .. "Elbow"])
		lines[#lines + 1] = "\t" .. side .. "Fingers = {"
		for _, joint in ipairs(hands[side .. "Fingers"]) do
			lines[#lines + 1] = string.format("\t\t{%.4f, %.4f},", joint[1], joint[2])
		end
		lines[#lines + 1] = "\t},"
	end
	lines[#lines + 1] = "}"
	if data.attachmentPoses and next(data.attachmentPoses) then
		lines[#lines + 1] = "SWEP.PoserAttachmentPoses = {"
		for id, offset in SortedPairs(data.attachmentPoses) do
			lines[#lines + 1] = string.format("\t[%q] = {", id)
			lines[#lines + 1] = string.format("\t\tPos = Vector(%.4f, %.4f, %.4f),", unpack(offset.Pos))
			lines[#lines + 1] = string.format("\t\tAng = Angle(%.4f, %.4f, %.4f),", unpack(offset.Ang))
			lines[#lines + 1] = "\t},"
		end
		lines[#lines + 1] = "}"
	end
	lines[#lines + 1] = "-- END CATATONIA POSER"
	return table.concat(lines, "\n") .. "\n"
end
