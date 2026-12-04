local poser = hg.weaponPoser
local channel = "CatatoniaWeaponPoser"
util.AddNetworkString(channel)

local function sendPose(data, target)
	local json = util.TableToJSON(data)
	net.Start(channel)
	net.WriteUInt(1, 2)
	net.WriteString(json)
	if IsValid(target) then net.Send(target) else net.Broadcast() end
end

local function saveResult(ply, ok, message)
	net.Start(channel)
	net.WriteUInt(2, 2)
	net.WriteBool(ok)
	net.WriteString(message)
	net.Send(ply)
end

hook.Add("InitPostEntity", "CatatoniaWeaponPoser.Load", function()
	for _, name in ipairs(file.Find(poser.directory .. "/*.json", "DATA") or {}) do
		local class = name:sub(1, -6)
		local path = poser.directory .. "/" .. name
		local length = file.Size(path, "DATA")
		if length > 0 and length <= poser.maxJSON then
			local json = file.Read(path, "DATA")
			local data = json and poser.Validate(util.JSONToTable(json), class)
			if data then poser.ApplyClass(class, data) end
		end
	end
end)

concommand.Add("cat_weapon_poser", function(ply)
	if not IsValid(ply) or not ply:IsAdmin() then return end
	local wep = poser.ActiveWeapon(ply)
	if not wep then
		ply:ChatPrint("Weapon Poser: держите оружие Catatonia вне транспорта и режима ragdoll.")
		return
	end
	net.Start(channel)
	net.WriteUInt(0, 2)
	net.WriteEntity(wep)
	net.Send(ply)
end)

net.Receive(channel, function(bits, ply)
	if bits < 2 then return end
	local request = net.ReadUInt(2)
	if request == 0 then
		if bits > 8 or (ply.CatPoserSyncAt or 0) > RealTime() then return end
		ply.CatPoserSyncAt = RealTime() + 10
		for _, data in pairs(poser.saved) do sendPose(data, ply) end
		return
	end
	if request ~= 1 or not ply:IsAdmin() or bits > (poser.maxJSON + 1) * 8 + 2 then return end
	if (ply.CatPoserSaveAt or 0) > RealTime() then
		saveResult(ply, false, "Повторите сохранение через секунду.")
		return
	end
	ply.CatPoserSaveAt = RealTime() + 1
	local wep = poser.ActiveWeapon(ply)
	local json = net.ReadString()
	local data = wep and #json <= poser.maxJSON and poser.Validate(util.JSONToTable(json), wep:GetClass())
	if not data then
		saveResult(ply, false, "Оружие сменилось или поза содержит недопустимые значения.")
		return
	end
	-- A draft only submits its edited attachments. Keep offsets saved from other loadouts.
	local offsets = poser.Snapshot(wep).attachmentPoses
	for id, offset in pairs(data.attachmentPoses or {}) do offsets[id] = offset end
	if table.Count(offsets) > poser.maxAttachmentPoses then
		saveResult(ply, false, "Достигнут предел сохранённых поз обвесов.")
		return
	end
	data.attachmentPoses = next(offsets) and offsets or nil
	local encoded = util.TableToJSON(data)
	if #encoded > poser.maxJSON then
		saveResult(ply, false, "Файл позы превышает допустимый размер.")
		return
	end
	file.CreateDir(poser.directory)
	local path = poser.directory .. "/" .. data.class .. ".json"
	if not file.Write(path, encoded) then
		saveResult(ply, false, "Не удалось записать data/" .. path)
		return
	end
	poser.ApplyClass(data.class, data)
	sendPose(data)
	saveResult(ply, true, "Сохранено в data/" .. path)
end)
