local poser = hg.weaponPoser

poser.animationSlots = {
	{"reload", "Reload"}, {"reload_empty", "Reload Empty"}, {"deploy", "Deploy / Draw"},
	{"inspect", "Inspect"}, {"easter_egg_reload", "Easter Egg Reload"},
}
poser.animationFPS = 30
poser.animationMaxFrames = 600
poser.animationImportInterval = 0.08
poser.animationBlendTime = 0.18
poser.animationMaxKeys = 251
poser.animationMaxEvents = 8
poser.animationAngleLimit = 1440
poser.animationMaxJSON = 2 * 1024 * 1024
local chunkSize, maxChunks = 48 * 1024, 4
poser.animationChannel = "CatatoniaWeaponAnimator"
poser.animationDirectory = poser.directory .. "/animations"
poser.savedAnimations = poser.savedAnimations or {}

local slotIDs = {}
for index, slot in ipairs(poser.animationSlots) do slotIDs[slot[1]] = index end

local function numberInRange(value, minimum, maximum)
	return isnumber(value) and value >= minimum and value <= maximum
end

local function arraySize(value, limit)
	if not istable(value) then return end
	local count = table.Count(value)
	if count > limit then return end
	for index = 1, count do
		if value[index] == nil then return end
	end
	return count
end

function poser.AnimationSoundPath(path)
	return isstring(path) and #path <= 180 and path:match("^[%w_%. /%-]+$") ~= nil
		and path:sub(1, 1) ~= "/" and not path:find("..", 1, true) and not path:find("//", 1, true)
		and (path:sub(-4):lower() == ".wav" or path:sub(-4):lower() == ".mp3" or path:sub(-4):lower() == ".ogg")
end

local vorbisChannel = "CatatoniaWeaponAnimator.Vorbis"
local function playVorbis(path, position, volume)
	sound.PlayFile("sound/" .. path, position and "3d mono noplay" or "noplay", function(channel)
		if not IsValid(channel) then return end
		channel:SetVolume(volume)
		if position then
			channel:SetPos(position)
			channel:Set3DFadeDistance(48, 450)
		end
		channel:Play()
		timer.Simple(math.max(channel:GetLength(), 0.1) + 0.25, function()
			if IsValid(channel) then channel:Stop() end
		end)
	end)
end

if SERVER then
	util.AddNetworkString(vorbisChannel)
else
	net.Receive(vorbisChannel, function()
		local path, pos, volume = net.ReadString(), net.ReadVector(), net.ReadFloat()
		if poser.AnimationSoundPath(path) and path:sub(-4):lower() == ".ogg" then playVorbis(path, pos, volume) end
	end)
end

function poser.PlayAnimationSound(path, emitter, level, pitch, volume)
	if path:sub(-4):lower() == ".ogg" then
		if SERVER then
			if not IsValid(emitter) then return end
			local pos = emitter:GetPos()
			net.Start(vorbisChannel)
			net.WriteString(path)
			net.WriteVector(pos)
			net.WriteFloat(volume or 1)
			net.SendPAS(pos)
		else
			playVorbis(path, nil, volume or 1)
		end
	elseif SERVER then
		if IsValid(emitter) then emitter:EmitSound(path, level or 65, pitch or 100, volume or 1, CHAN_AUTO) end
	else
		surface.PlaySound(path)
	end
end

function poser.IsReloadAnimation(slot)
	return slot == "reload" or slot == "reload_empty" or slot == "easter_egg_reload"
end

function poser.ReplacesOriginalSounds(clip)
	if clip.muteOriginalSounds then return true end
	for _, key in ipairs(clip.keys) do
		for _, event in ipairs(key.events) do
			if event.kind == "sound" then return true end
		end
	end
	return false
end

function poser.ReloadSoundProgress(elapsed, duration)
	return 0.15 + (elapsed + 0.05) / duration
end

function poser.GetStockReloadSounds(wep, slot, duration)
	local result = {}
	if not poser.IsReloadAnimation(slot) or not wep.GetReloadSoundCues then return result end
	local empty = slot == "reload_empty" or (slot == "easter_egg_reload" and wep:Clip1() <= 0)
	local start = poser.ReloadSoundProgress(0, duration)
	local finish = poser.ReloadSoundProgress(duration, duration)
	for _, cue in ipairs(wep:GetReloadSoundCues(empty)) do
		if cue[1] <= finish and poser.AnimationSoundPath(cue[2]) and file.Exists("sound/" .. cue[2], "GAME") then
			result[#result + 1] = {
				frame = math.max(0, (cue[1] - start) * duration) * poser.animationFPS,
				events = {{kind = "sound", sound = cue[2]}},
			}
		end
	end
	return result
end

function poser.ImportStockReloadSounds(wep, clip)
	if poser.ReplacesOriginalSounds(clip) then return 0 end
	local count = 0
	for _, cue in ipairs(poser.GetStockReloadSounds(wep, clip.slot, clip.durationFrames / poser.animationFPS)) do
		local nearest, distance
		for _, key in ipairs(clip.keys) do
			local delta = math.abs(key.frame - cue.frame)
			if #key.events < poser.animationMaxEvents and (not distance or delta < distance) then
				nearest, distance = key, delta
			end
		end
		if nearest then
			nearest.events[#nearest.events + 1] = cue.events[1]
			count = count + 1
		end
	end
	return count
end

function poser.ValidateAnimation(data, class, slot)
	if not istable(data) or data.version ~= 1 or data.class ~= class or not poser.IsWeaponClass(class)
		or data.slot ~= slot or not slotIDs[slot] then return end
	local duration = data.durationFrames
	if not numberInRange(duration, 1, poser.animationMaxFrames) or duration % 1 ~= 0 then return end
	local count = arraySize(data.keys, poser.animationMaxKeys)
	if not count then return end
	local clean = {version = 1, class = class, slot = slot, durationFrames = duration, keys = {}}
	if data.muteOriginalSounds ~= nil then
		if not isbool(data.muteOriginalSounds) then return end
		clean.muteOriginalSounds = data.muteOriginalSounds
	end
	if slot == "easter_egg_reload" then
		if not numberInRange(data.chance, 0, 100) then return end
		clean.chance = math.Round(data.chance, 2)
	end
	local previous = -1
	for index = 1, count do
		local key = data.keys[index]
		if not istable(key) or not numberInRange(key.frame, 0, duration)
			or key.frame % 1 ~= 0 or key.frame <= previous then return end
		local snapshot = poser.Validate({version = 1, class = class, pose = key.pose, hands = key.hands,
			attachmentPoses = key.attachmentPoses}, class, poser.animationAngleLimit)
		if not snapshot then return end
		for _, side in ipairs({"right", "left"}) do
			local name = side .. "FingerPose"
			local joints = key.hands and key.hands[name]
			if joints ~= nil then
				if arraySize(joints, poser.fingerJointCount) ~= poser.fingerJointCount then return end
				local cleanJoints = {}
				for i, joint in ipairs(joints) do
					if arraySize(joint, 6) ~= 6 then return end
					cleanJoints[i] = {}
					for axis, value in ipairs(joint) do
						local limit = axis <= 3 and 64 or 360
						if not numberInRange(value, -limit, limit) then return end
						cleanJoints[i][axis] = math.Round(value, 4)
					end
				end
				snapshot.hands[name] = cleanJoints
			end
		end
		local events = {}
		local eventCount = arraySize(key.events, poser.animationMaxEvents)
		if not eventCount then return end
		for i = 1, eventCount do
			local event = key.events[i]
			if not istable(event) then return end
			if event.kind == "sound" and poser.AnimationSoundPath(event.sound) then
				events[i] = {kind = "sound", sound = event.sound}
			elseif event.kind == "mag_out" or event.kind == "mag_in" then
				events[i] = {kind = event.kind}
			else
				return
			end
		end
		clean.keys[index] = {frame = key.frame, pose = snapshot.pose, hands = snapshot.hands,
			attachmentPoses = snapshot.attachmentPoses or {}, events = events}
		previous = key.frame
	end
	return clean
end

function poser.StoreAnimation(data)
	local clips = poser.savedAnimations[data.class] or {}
	poser.savedAnimations[data.class] = clips
	clips[data.slot] = data
end

function poser.GetAnimation(wep, slot, includeEmpty)
	local saved = poser.savedAnimations[wep:GetClass()]
	local clip = saved and saved[slot] or wep.PoserAnimations and wep.PoserAnimations[slot]
	if clip and (includeEmpty or #clip.keys > 0) then return clip end
end

local zero = {0, 0, 0}
local function smoothStep(t)
	t = math.Clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

function poser.AnimationBlendWeight(elapsed, duration)
	local window = math.min(poser.animationBlendTime, duration * 0.5)
	if window <= 0 then return 0 end
	return smoothStep(math.min(elapsed, duration - elapsed) / window)
end

local function lerpValues(fraction, first, last)
	local result = {}
	for index, value in ipairs(first) do result[index] = Lerp(fraction, value, last[index]) end
	return result
end

local function splineSegment(keys, low, high, frame)
	local previous, first, last, following = keys[low - 1], keys[low], keys[high], keys[high + 1]
	local span = last.frame - first.frame
	local t = (frame - first.frame) / span
	local t2, t3 = t * t, t * t * t
	local h00, h10 = 2 * t3 - 3 * t2 + 1, t3 - 2 * t2 + t
	local h01, h11 = -2 * t3 + 3 * t2, t3 - t2
	local before = previous and first.frame - previous.frame
	local after = following and following.frame - last.frame
	return function(a, b, c, d, wrap)
		if wrap then
			c = b + math.AngleDifference(c, b)
			if a then a = b + math.AngleDifference(a, b) end
			if d then d = c + math.AngleDifference(d, c) end
		end
		-- Use slopes in frames so both sides of a key share the same velocity after dragging it.
		local slope = (c - b) / span
		local m1 = a and ((b - a) / before * span + slope * before) / (before + span) or slope
		local m2 = d and (slope * after + (d - c) / after * span) / (span + after) or slope
		local value = h00 * b + h10 * span * m1 + h01 * c + h11 * span * m2
		return wrap and math.NormalizeAngle(value) or value
	end, previous, following, t
end

local function curveValues(curve, a, b, c, d, angleStart)
	local result = {}
	for index, value in ipairs(b) do
		result[index] = curve(a and a[index], value, c[index], d and d[index], angleStart and index >= angleStart)
	end
	return result
end

function poser.SampleAnimation(clip, frame, defaultLeftIK)
	local keys = clip.keys
	local first, last = keys[1], keys[#keys]
	if not first then return end
	if frame <= first.frame then return first end
	if frame >= last.frame then return last end
	local low, high = 1, #keys
	while high - low > 1 do
		local middle = math.floor((low + high) / 2)
		if keys[middle].frame <= frame then low = middle else high = middle end
	end
	first, last = keys[low], keys[high]
	if frame == first.frame then return first end
	local curve, previous, following, t = splineSegment(keys, low, high, frame)
	local previousPose, followingPose = previous and previous.pose, following and following.pose
	local sample = {pose = {}, hands = {}, attachmentPoses = {}}
	for _, field in ipairs(poser.fields) do
		local name = field[1]
		-- Use authored Euler components so a 360-degree key retains its winding.
		sample.pose[name] = curveValues(curve, previousPose and previousPose[name], first.pose[name],
			last.pose[name], followingPose and followingPose[name])
	end
	local a, b = first.hands, last.hands
	local hands = sample.hands
	local leftStart = poser.LeftHandIKEnabled(a, defaultLeftIK) and 1 or 0
	local leftEnd = poser.LeftHandIKEnabled(b, defaultLeftIK) and 1 or 0
	local influence = smoothStep(t)
	sample.leftIKWeight = Lerp(influence, leftStart, leftEnd)
	hands.leftIK = sample.leftIKWeight >= 0.5
	hands.lock = a.lock
	sample.weaponLockWeight = Lerp(influence, a.lockWeapon and 1 or 0, b.lockWeapon and 1 or 0)
	hands.lockWeapon = sample.weaponLockWeight >= 0.5
	local beforeHands, afterHands = previous and previous.hands, following and following.hands
	for _, field in ipairs({"referencePos", "referenceAng"}) do
		hands[field] = curveValues(curve, beforeHands and beforeHands[field], a[field], b[field], afterHands and afterHands[field])
	end
	for _, side in ipairs({"right", "left"}) do
		local elbow, fingers = side .. "Elbow", side .. "Fingers"
		hands[elbow] = curve(beforeHands and beforeHands[elbow], a[elbow], b[elbow], afterHands and afterHands[elbow])
		hands[fingers] = {}
		for index = 1, poser.fingerJointCount do
			hands[fingers][index] = curveValues(curve, beforeHands and beforeHands[fingers][index],
				a[fingers][index], b[fingers][index], afterHands and afterHands[fingers][index])
		end
		local name = side .. "FingerPose"
		local from, to = a[name], b[name]
		if from and to then
			hands[name] = {}
			local prev = beforeHands and beforeHands[name]
			local nextPose = afterHands and afterHands[name]
			for index = 1, poser.fingerJointCount do
				hands[name][index] = curveValues(curve, prev and prev[index], from[index], to[index],
					nextPose and nextPose[index], 4)
			end
		else
			hands[name] = from
		end
	end
	local function attachment(id, left, right)
		local prev = previous and (previous.attachmentPoses[id] or {})
		local nextPose = following and (following.attachmentPoses[id] or {})
		local result = {}
		for _, field in ipairs({"Pos", "Ang"}) do
			result[field] = curveValues(curve, prev and (prev[field] or zero), left and left[field] or zero,
				right and right[field] or zero, nextPose and (nextPose[field] or zero))
		end
		sample.attachmentPoses[id] = result
	end
	for id, offset in pairs(first.attachmentPoses) do attachment(id, offset, last.attachmentPoses[id]) end
	for id, offset in pairs(last.attachmentPoses) do
		if not first.attachmentPoses[id] then attachment(id, nil, offset) end
	end
	for _, key in ipairs({previous or first, following or last}) do
		for id in pairs(key.attachmentPoses) do
			if not sample.attachmentPoses[id] then attachment(id, nil, nil) end
		end
	end
	return sample
end

local function blendAngles(weight, idle, keyed, reference)
	local result = {}
	for i, value in ipairs(idle) do
		local anchor = reference and reference[i] or keyed[i]
		local equivalent = anchor + math.AngleDifference(value, anchor)
		result[i] = Lerp(weight, equivalent, keyed[i])
	end
	return result
end

function poser.BlendAnimationPose(idle, keyed, weight, defaultLeftIK, endpoint)
	if weight >= 1 then return keyed end
	if weight <= 0 then return idle end
	local pose = {pose = {}, hands = {}, attachmentPoses = {}}
	for _, field in ipairs(poser.fields) do
		local name, constructor = field[1], field[2]
		local blend = constructor == Angle and blendAngles or lerpValues
		pose.pose[name] = blend(weight, idle.pose[name], keyed.pose[name], endpoint and endpoint.pose[name])
	end
	local a, b = idle.hands, keyed.hands
	local hands = pose.hands
	local leftStart = poser.LeftHandIKEnabled(a, defaultLeftIK) and 1 or 0
	local leftEnd = keyed.leftIKWeight or (poser.LeftHandIKEnabled(b, defaultLeftIK) and 1 or 0)
	pose.leftIKWeight = Lerp(weight, leftStart, leftEnd)
	hands.leftIK = pose.leftIKWeight >= 0.5
	pose.weaponLockWeight = Lerp(weight, a.lockWeapon and 1 or 0, keyed.weaponLockWeight or (b.lockWeapon and 1 or 0))
	hands.lockWeapon = pose.weaponLockWeight > 0
	hands.lock = (weight < 0.5 and a or b).lock
	hands.referencePos = lerpValues(weight, a.referencePos, b.referencePos)
	hands.referenceAng = blendAngles(weight, a.referenceAng, b.referenceAng, endpoint and endpoint.hands.referenceAng)
	hands.bakedFingerWeight = weight
	for _, side in ipairs({"right", "left"}) do
		local elbow, fingers, baked = side .. "Elbow", side .. "Fingers", side .. "FingerPose"
		hands[elbow] = Lerp(weight, a[elbow], b[elbow])
		hands[fingers], hands[baked] = {}, b[baked]
		for i = 1, poser.fingerJointCount do
			hands[fingers][i] = lerpValues(weight, a[fingers][i], b[fingers][i])
		end
	end
	for id, offset in pairs(idle.attachmentPoses) do pose.attachmentPoses[id] = offset end
	for id, offset in pairs(keyed.attachmentPoses) do
		local original = idle.attachmentPoses[id]
		local reference = endpoint and endpoint.attachmentPoses[id]
		pose.attachmentPoses[id] = {
			Pos = lerpValues(weight, original and original.Pos or zero, offset.Pos),
			Ang = blendAngles(weight, original and original.Ang or zero, offset.Ang, reference and reference.Ang),
		}
	end
	return pose
end

function poser.SmoothAnimationAngles(clip)
	local original = table.Copy(clip.keys)
	for i = 2, #original - 1 do
		local previous, current, following = original[i - 1], original[i], original[i + 1]
		local weight = (current.frame - previous.frame) / (following.frame - previous.frame)
		local key = clip.keys[i]
		local function smooth(target, a, b, c, start, limit, wrap)
			for axis = start, #b do
				local before = wrap and math.AngleDifference(a[axis], b[axis]) or a[axis] - b[axis]
				local after = wrap and math.AngleDifference(c[axis], b[axis]) or c[axis] - b[axis]
				local value = b[axis] + Lerp(weight, before, after) * 0.5
				target[axis] = wrap and math.NormalizeAngle(value) or math.Clamp(value, -limit, limit)
			end
		end
		for _, field in ipairs(poser.fields) do
			local name = field[1]
			if field[2] == Angle then
				smooth(key.pose[name], previous.pose[name], current.pose[name], following.pose[name],
					1, poser.animationAngleLimit)
			end
		end
		smooth(key.hands.referenceAng, previous.hands.referenceAng, current.hands.referenceAng,
			following.hands.referenceAng, 1, poser.animationAngleLimit)
		for _, side in ipairs({"right", "left"}) do
			local fingers, baked, elbow = side .. "Fingers", side .. "FingerPose", side .. "Elbow"
			key.hands[elbow] = Lerp(0.5, current.hands[elbow], Lerp(weight, previous.hands[elbow], following.hands[elbow]))
			for joint = 1, poser.fingerJointCount do
				smooth(key.hands[fingers][joint], previous.hands[fingers][joint], current.hands[fingers][joint],
					following.hands[fingers][joint], 1, 60)
				if previous.hands[baked] and current.hands[baked] and following.hands[baked] then
					smooth(key.hands[baked][joint], previous.hands[baked][joint], current.hands[baked][joint],
						following.hands[baked][joint], 4, 360, true)
				end
			end
		end
		for id, offset in pairs(current.attachmentPoses) do
			local before, after = previous.attachmentPoses[id], following.attachmentPoses[id]
			if before and after then
				smooth(key.attachmentPoses[id].Ang, before.Ang, offset.Ang, after.Ang, 1, poser.animationAngleLimit)
			end
		end
	end
end

function poser.AnimationEvents(clip, cursor, frame, callback)
	local keys = clip.keys
	while keys[cursor] and keys[cursor].frame <= frame do
		local key = keys[cursor]
		for _, event in ipairs(key.events) do callback(event, key) end
		cursor = cursor + 1
	end
	return cursor
end

function poser.EncodeAnimation(data)
	local json = util.TableToJSON(data)
	if not json or #json > poser.animationMaxJSON then return end
	local compressed = util.Compress(json)
	if compressed and #compressed <= chunkSize * maxChunks then return compressed, json end
end

function poser.SendAnimationPackets(compressed, kind, send)
	local total = math.ceil(#compressed / chunkSize)
	for index = 1, total do
		local chunk = compressed:sub((index - 1) * chunkSize + 1, index * chunkSize)
		net.Start(poser.animationChannel)
		net.WriteBool(kind)
		net.WriteUInt(index, 3)
		net.WriteUInt(total, 3)
		net.WriteUInt(#chunk, 16)
		net.WriteData(chunk, #chunk)
		send()
	end
end

function poser.ReadAnimationPacket(bits, transfer)
	if bits < 22 then return end
	local index, total = net.ReadUInt(3), net.ReadUInt(3)
	local size = net.ReadUInt(16)
	if index < 1 or index > total or total > maxChunks or size == 0 or size > chunkSize
		or (index < total and size ~= chunkSize) or bits ~= 22 + size * 8 then
		transfer.parts = nil
		return
	end
	if index == 1 then
		transfer.parts, transfer.total, transfer.expires = {}, total, RealTime() + 3
	end
	local parts = transfer.parts
	if not parts or #parts + 1 ~= index or transfer.total ~= total or transfer.expires < RealTime() then
		transfer.parts = nil
		return
	end
	parts[index] = net.ReadData(size)
	if index < total then return nil, true end
	transfer.parts = nil
	local json = util.Decompress(table.concat(parts), poser.animationMaxJSON)
	return json and util.JSONToTable(json, true)
end

function poser.AnimationSlotID(slot)
	return slotIDs[slot] or 0
end

function poser.SelectReloadAnimation(wep)
	local rare = poser.GetAnimation(wep, "easter_egg_reload")
	if rare and rare.chance > 0 and math.Rand(0, 100) <= rare.chance then return rare end
	if wep:Clip1() <= 0 then
		return poser.GetAnimation(wep, "reload_empty") or poser.GetAnimation(wep, "reload")
	end
	return poser.GetAnimation(wep, "reload")
end

function poser.StartKeyframePlayback(wep, slot, started, duration)
	local clip = poser.GetAnimation(wep, slot)
	if not clip then
		wep.CatPoserPlayback = nil
		return
	end
	local action = poser.IsReloadAnimation(slot) and "reload" or slot
	wep.CatPoserPlayback = {clip = clip, action = action, start = started, duration = duration,
		cursor = 1, drops = {}, replacesOriginalSounds = poser.ReplacesOriginalSounds(clip)}
	return true
end

function poser.CancelKeyframePlayback(wep, action)
	local playback = wep.CatPoserPlayback
	if playback and (not action or playback.action == action) then wep.CatPoserPlayback = nil end
end

function poser.PlaybackFrame(playback, time)
	return math.Clamp((time - playback.start) / playback.duration, 0, 1) * playback.clip.durationFrames
end

function poser.AdvanceKeyframePlayback(wep, action, time)
	local playback = wep.CatPoserPlayback
	if not playback or playback.action ~= action then return end
	if time < playback.start then return true end
	playback.cursor = poser.AnimationEvents(playback.clip, playback.cursor, poser.PlaybackFrame(playback, time), function(event, key)
		if event.kind == "sound" and SERVER then
			local owner = wep:GetOwner()
			poser.PlayAnimationSound(event.sound, IsValid(owner) and owner or wep)
		elseif event.kind == "mag_out" and CLIENT then
			playback.magHidden = true
			playback.drops[#playback.drops + 1] = key
		elseif event.kind == "mag_in" then
			playback.magHidden = false
		end
	end)
	return true
end
