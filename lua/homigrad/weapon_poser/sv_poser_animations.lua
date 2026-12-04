local poser = hg.weaponPoser
local channel = poser.animationChannel
util.AddNetworkString(channel)

local function sendClip(packet, target)
	poser.SendAnimationPackets(packet, false, function()
		if IsValid(target) then net.Send(target) else net.Broadcast() end
	end)
end

local function result(ply, ok, message)
	net.Start(channel)
	net.WriteBool(true)
	net.WriteBool(ok)
	net.WriteString(message)
	net.Send(ply)
end

hook.Add("InitPostEntity", "CatatoniaWeaponAnimator.Load", function()
	local _, classes = file.Find(poser.animationDirectory .. "/*", "DATA")
	for _, class in ipairs(classes or {}) do
		if not poser.IsWeaponClass(class) then continue end
		for _, entry in ipairs(poser.animationSlots) do
			local slot = entry[1]
			local path = poser.animationDirectory .. "/" .. class .. "/" .. slot .. ".json"
			if not file.Exists(path, "DATA") then file.Rename(path .. ".backup.json", path) end
			local size = file.Size(path, "DATA")
			if size <= 0 or size > poser.animationMaxJSON then continue end
			local json = file.Read(path, "DATA")
			local data = json and poser.ValidateAnimation(util.JSONToTable(json, true), class, slot)
			if data and poser.EncodeAnimation(data) then poser.StoreAnimation(data) end
		end
	end
end)

local function writeClip(path, json)
	local pending, backup = path .. ".pending.json", path .. ".backup.json"
	file.Write(pending, json)
	if file.Read(pending, "DATA") ~= json then return false end
	local hadClip = file.Exists(path, "DATA")
	if hadClip then
		file.Delete(backup)
		if not file.Rename(path, backup) then return false end
	end
	if not file.Rename(pending, path) then
		if hadClip then file.Rename(backup, path) end
		return false
	end
	if hadClip then file.Delete(backup) end
	return true
end

net.Receive(channel, function(bits, ply)
	if bits < 1 then return end
	if not net.ReadBool() then
		if bits ~= 1 or (ply.CatAnimatorSyncAt or 0) > RealTime() then return end
		ply.CatAnimatorSyncAt = RealTime() + 10
		local queue = {}
		for class, clips in pairs(poser.savedAnimations) do
			for slot in pairs(clips) do
				queue[#queue + 1] = {class, slot}
			end
		end
		if #queue > 0 then
			local timerName = "CatatoniaWeaponAnimator.Sync." .. ply:UserID()
			local index = 0
			timer.Create(timerName, 0.06, #queue, function()
				if not IsValid(ply) then timer.Remove(timerName) return end
				index = index + 1
				local entry = queue[index]
				local data = poser.savedAnimations[entry[1]][entry[2]]
				local packet = poser.EncodeAnimation(data)
				if packet then sendClip(packet, ply) end
			end)
		end
		return
	end
	if not ply:IsAdmin() then return end
	local wep = poser.ActiveWeapon(ply)
	if not wep then result(ply, false, "Нет активного оружия Catatonia.") return end
	local transfer = ply.CatAnimatorUpload or {}
	ply.CatAnimatorUpload = transfer
	if transfer.parts and transfer.expires < RealTime() then transfer.parts = nil end
	if not transfer.parts and (ply.CatAnimatorSaveAt or 0) > RealTime() then
		result(ply, false, "Повторите сохранение через секунду.")
		return
	end
	if not transfer.parts then transfer.weapon = wep end
	if transfer.weapon ~= wep then
		transfer.parts = nil
		result(ply, false, "Оружие сменилось во время сохранения.")
		return
	end
	local input, pending = poser.ReadAnimationPacket(bits - 1, transfer)
	if pending then return end
	ply.CatAnimatorSaveAt = RealTime() + 1
	local data = istable(input) and poser.ValidateAnimation(input, wep:GetClass(), input.slot)
	if not data then result(ply, false, "Проверьте ключи и события клипа.") return end
	for _, key in ipairs(data.keys) do
		for _, event in ipairs(key.events) do
			if event.kind == "sound" and not file.Exists("sound/" .. event.sound, "GAME") then
				result(ply, false, "Сервер не нашёл звук " .. event.sound)
				return
			end
		end
	end
	local packet, json = poser.EncodeAnimation(data)
	if not packet then result(ply, false, "Клип превышает допустимый размер.") return end
	local directory = poser.animationDirectory .. "/" .. data.class
	file.CreateDir(directory)
	local path = directory .. "/" .. data.slot .. ".json"
	if not writeClip(path, json) then
		file.Delete(path .. ".pending.json")
		result(ply, false, "Не удалось записать data/" .. path)
		return
	end
	poser.StoreAnimation(data)
	sendClip(packet)
	result(ply, true, "Клип применён. data/" .. path)
end)
