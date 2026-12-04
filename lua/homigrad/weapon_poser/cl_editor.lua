hg.weaponPoser = hg.weaponPoser or {}
local poser = hg.weaponPoser
local channel = "CatatoniaWeaponPoser"
local modes = {
	{"world", "Посадка оружия", "WorldPos", "WorldAng"},
	{"zoom", "Точка прицеливания", "ZoomPos", "ZoomAng"},
	{"mag", "Позиция магазина", "MagPos", "MagAng"},
	{"rhik", "Right Hand IK", "RHIKPos", "RHIKAng", "rightElbow"},
	{"lhik", "Left Hand IK", "LHIKPos", "LHIKAng", "leftElbow"},
}
local fingerPresets = {
	{"Pistol Grip", {15, -20, 42, 48, 52}},
	{"Rifle Foregrip", {18, 30, 35, 40, 45}},
	{"C-Clamp", {-24, -45, -28, 16, 25}},
	{"Fist", {36, 68, 72, 76, 80}},
	{"Trigger", {14, 14, 46, 52, 58}},
}
local categories = {
	["Assault Rifles"] = "Rifles", ["Carbines"] = "Rifles", ["Machine-Pistols"] = "SMGs",
	["Machineguns"] = "Machine Guns", ["Sniper Rifles"] = "Sniper Rifles",
}
local colors = {Color(240, 91, 87), Color(102, 213, 125), Color(98, 167, 255)}
local highlight = Color(255, 228, 123)
local textColor = Color(230, 235, 239)
local muted = Color(159, 173, 186)
local accent = Color(108, 199, 224)
local panelColor = Color(22, 27, 35, 249)
local buttonColor = Color(46, 58, 72)
local buttonHover = Color(63, 83, 101)
local beam = Material("color")
local defaultAttachment = {Pos = {0, 0, 0}, Ang = {0, 0, 0}}

local function close(state)
	if IsValid(state.panel) then state.panel:Remove() end
end

function poser.IsEditing(ply)
	return poser.session and poser.ActiveWeapon(ply) == poser.session.wep
end

local function modeValues(state)
	if state.attachment then
		local id = state.attachment
		local offset = state.attachmentDraft[id] or state.data.attachmentPoses[id]
			or state.animator and state.animationBase.attachmentPoses[id] or defaultAttachment
		return offset.Pos, offset.Ang
	end
	for _, mode in ipairs(modes) do
		if mode[1] == state.mode then return state.data.pose[mode[3]], state.data.pose[mode[4]], mode[5] end
	end
end

local function beginPoseEdit(state)
	local animator = state.animator
	if not animator then return true end
	if animator.playing or animator.importJob then return false end
	animator.previewWeight = nil
	return true
end

local function setModeValue(state, rotation, axis, value)
	if not beginPoseEdit(state) then return end
	local pos, ang = modeValues(state)
	local values = rotation and ang or pos
	if state.attachment then
		-- A new entry lets the save acknowledgement distinguish subsequent edits.
		values = {unpack(values)}
		state.attachmentDraft[state.attachment] = {Pos = rotation and pos or values, Ang = rotation and values or ang}
	end
	values[axis] = value
end

function poser.GetView(ply, zfar)
	local state = poser.session
	if not poser.IsEditing(ply) then return end
	local origin, angles, fov
	local zoom = state.frames.zoom
	if state.animator then
		if not state.flyOrigin then
			local angles = Angle(state.pitch, state.yaw, 0)
			state.flyOrigin = state.focus + state.pan - angles:Forward() * state.distance
			state.flyAngles = angles
		end
		origin, angles, fov = state.flyOrigin, state.flyAngles, 55
	elseif state.ads and zoom then
		origin = LocalToWorld(Vector(unpack(state.data.pose.ZoomPos)), angle_zero, zoom[1], zoom[2])
		local _, sightAngle = LocalToWorld(vector_origin, Angle(unpack(state.data.pose.ZoomAng)), vector_origin, zoom[3])
		angles = sightAngle
		fov = 53
	else
		local pivot = (state.attachment and state.attachmentFocus or state.focus) + state.pan
		angles = Angle(state.pitch, state.yaw, 0)
		local trace = util.TraceLine({start = pivot, endpos = pivot - angles:Forward() * state.distance,
			filter = ply, mask = MASK_SOLID_BRUSHONLY})
		origin = trace.Hit and trace.HitPos + trace.HitNormal * 1.5 or trace.HitPos
		fov = 55
	end
	state.viewOrigin, state.viewAngles = origin, angles
	return {origin = origin, angles = angles, fov = fov, znear = 1, zfar = zfar, drawviewer = true}
end

local function axes(ang)
	return {ang:Forward(), -ang:Right(), ang:Up()}
end

local function drawLine(a, b, width, color)
	render.DrawBeam(a, b, width, 0, 1, color)
end

local function addHandle(state, handle, a, b)
	local pa, pb = a:ToScreen(), b:ToScreen()
	if not pa.visible or not pb.visible then return end
	state.handles[#state.handles + 1] = {handle = handle, x = pa.x, y = pa.y, dx = pb.x - pa.x, dy = pb.y - pa.y}
end

local function drawGizmo(state)
	local frame = state.attachment and state.attachmentFrames[state.attachment] or state.frames[state.mode]
	if not frame or not state.viewOrigin or state.ads then return end
	local position, rotation = modeValues(state)
	local pos = LocalToWorld(Vector(unpack(position)), angle_zero, frame[1], frame[2])
	local scale = math.Clamp(pos:Distance(state.viewOrigin) * 0.15, 2, 45)
	local directions = axes(frame[2])
	render.SetMaterial(beam)
	cam.IgnoreZ(true)
	if not state.rotate then
		for i, dir in ipairs(directions) do
			local color = state.drag and state.drag.axis == i and highlight or colors[i]
			local tip = pos + dir * scale
			local back = tip - dir * (scale * 0.25)
			local side = directions[i % 3 + 1] * (scale * 0.095)
			local width = scale * 0.032
			drawLine(pos + dir * (scale * 0.12), tip, width, color)
			drawLine(tip, back + side, width, color)
			drawLine(tip, back - side, width, color)
			addHandle(state, {axis = i, amount = scale * 0.88}, pos + dir * (scale * 0.12), tip)
		end
	else
		local base = frame[3] or frame[2]
		local _, pitch = LocalToWorld(vector_origin, Angle(0, rotation[2], 0), vector_origin, base)
		local _, roll = LocalToWorld(vector_origin, Angle(rotation[1], rotation[2], 0), vector_origin, base)
		local normals = {-pitch:Right(), base:Up(), roll:Forward()}
		for i, normal in ipairs(normals) do
			local color = state.drag and state.drag.axis == i and highlight or colors[i]
			local u = normal:Cross(math.abs(normal.z) < 0.9 and vector_up or Vector(1, 0, 0)):GetNormalized()
			local v = normal:Cross(u)
			local radius = scale * (0.82 + i * 0.09)
			local previous = pos + u * radius
			for step = 1, 40 do
				local theta = step * math.pi / 20
				local point = pos + (u * math.cos(theta) + v * math.sin(theta)) * radius
				drawLine(previous, point, scale * 0.026, color)
				addHandle(state, {axis = i, amount = 9}, previous, point)
				previous = point
			end
		end
	end
	cam.IgnoreZ(false)
end

hook.Add("PostDrawTranslucentRenderables", "CatatoniaWeaponPoser.Gizmo", function(depth, sky, sky3d)
	local state = poser.session
	if not state or depth or sky or sky3d or RENDERING_SCOPE then return end
	state.handles = {}
	if state.animator and (state.animator.importJob or state.animator.previewWeight ~= nil) then return end
	if state.mode == "mag" and state.magPos and state.magPath and not state.flying
		and (not state.animator or state.animator.magHidden and not state.animator.playing) then
		if not IsValid(state.magazine) then
			state.magazine = ClientsideModel(state.magPath)
			if IsValid(state.magazine) then state.magazine:SetNoDraw(true) end
		end
		if IsValid(state.magazine) then
			local mag = state.magazine
			mag:SetPos(state.magPos)
			mag:SetAngles(state.magAng)
			mag:SetupBones()
			render.SetColorModulation(0.35, 0.85, 1)
			render.SetBlend(0.55)
			mag:DrawModel()
			render.SetBlend(1)
			render.SetColorModulation(1, 1, 1)
		end
	end
	if not state.flying then drawGizmo(state) end
end)

local function pickHandle(state, mx, my)
	local best, distance = nil, 9 ^ 2
	for _, segment in ipairs(state.handles) do
		local length = segment.dx ^ 2 + segment.dy ^ 2
		if length > 6 then
			local x, y = mx - segment.x, my - segment.y
			local t = math.Clamp((x * segment.dx + y * segment.dy) / length, 0, 1)
			local delta = (x - segment.dx * t) ^ 2 + (y - segment.dy * t) ^ 2
			if delta < distance then best, distance = segment, delta end
		end
	end
	return best
end

local function addLabel(parent, title, size, color)
	local label = parent:Add("DLabel")
	label:Dock(TOP)
	label:DockMargin(0, 5, 0, 3)
	label:SetTall(size or 20)
	label:SetFont("DermaDefaultBold")
	label:SetTextColor(color or textColor)
	label:SetText(title)
	return label
end

local function addButton(parent, title, callback)
	local button = parent:Add("DButton")
	button:Dock(TOP)
	button:DockMargin(0, 0, 0, 4)
	button:SetTall(26)
	button:SetText(title)
	button:SetTextColor(textColor)
	button.Paint = function(self, w, h)
		draw.RoundedBox(4, 0, 0, w, h, self:IsHovered() and buttonHover or buttonColor)
	end
	button.DoClick = callback
	return button
end

local function setStatus(state, message, ok)
	state.status:SetText(message)
	state.status:SetTextColor(ok and accent or colors[1])
end

local function refreshSliders(state)
	local pos, ang, elbowName = modeValues(state)
	state.syncing = true
	for i = 1, 3 do
		local angleLimit = state.animator and poser.animationAngleLimit or 360
		state.sliders[i + 3]:SetMinMax(-angleLimit, angleLimit)
		state.sliders[i]:SetValue(pos[i])
		state.sliders[i + 3]:SetValue(ang[i])
	end
	state.elbow:SetVisible(elbowName ~= nil)
	if elbowName then state.elbow:SetValue(state.data.hands[elbowName]) end
	state.syncing = false
end

local function refreshModes(state, selector)
	local frames = state.attachmentFrames
	if not state.attachmentChoices or table.Count(frames) ~= table.Count(state.attachmentChoices) then
		state.attachmentChoices = nil
	else
		for id in pairs(frames) do
			if not state.attachmentChoices[id] then state.attachmentChoices = nil break end
		end
	end
	if state.attachmentChoices then return end

	if state.attachment and not frames[state.attachment] then
		state.attachment = nil
		state.mode = "world"
		refreshSliders(state)
	end
	state.attachmentChoices = {}
	selector:Clear()
	for _, mode in ipairs(modes) do
		local choice = selector:AddChoice(mode[2], mode[1])
		if not state.attachment and state.mode == mode[1] then selector:ChooseOptionID(choice) end
	end
	for id in SortedPairs(frames) do
		state.attachmentChoices[id] = true
		local name = hg.attachmentslaunguage[id] or id
		local choice = selector:AddChoice("Attachment: " .. name, id)
		if state.attachment == id then selector:ChooseOptionID(choice) end
	end
end

local function paintFingerJoint(marker, w, h)
	local value = marker:GetValue()
	local x = math.Clamp((0.5 + value[1]) * w, 4, w - 4)
	local y = math.Clamp((0.5 + value[2]) * h, 4, h - 4)
	surface.SetDrawColor(marker.HoveredFingerVar and color_white or color_black)
	surface.DrawLine(w * 0.5, h * 0.5, x, y)
	draw.RoundedBox(3, x - 4, y - 4, 8, 8, color_black)
	draw.RoundedBox(2, x - 2, y - 2, 4, 4, highlight)
end

local function addFingerControls(state, content)
	local category = content:Add("DCollapsibleCategory")
	category:Dock(TOP)
	category:DockMargin(0, 4, 0, 4)
	category:SetLabel("Fingers")
	local panel = vgui.Create("DPanel", category)
	panel:SetPaintBackground(false)
	category:SetContents(panel)
	category:SetExpanded(false)
	category.OnToggle = function(_, expanded) state.fingersOpen = expanded end
	state.fingerSide = "right"
	local toolbar = panel:Add("DPanel")
	toolbar:Dock(TOP)
	toolbar:DockMargin(0, 3, 0, 3)
	toolbar:SetTall(24)
	toolbar:SetPaintBackground(false)
	local side = toolbar:Add("DComboBox")
	side:Dock(LEFT)
	side:DockMargin(0, 0, 5, 0)
	side:SetWide(112)
	side:SetValue("Right Hand")
	side:AddChoice("Right Hand", "right")
	side:AddChoice("Left Hand", "left")
	local preset = toolbar:Add("DComboBox")
	preset:Dock(FILL)
	preset:SetValue("Grip Presets")
	for _, entry in ipairs(fingerPresets) do preset:AddChoice(entry[1], entry[2]) end
	local widget = panel:Add("fingerposer")
	widget:Dock(TOP)
	widget.Label:SetTextColor(textColor)
	widget:SetTooltip("ЛКМ — перетащить фалангу, Shift — точнее, ПКМ — сбросить")
	widget:SetTall(280)
	panel:SetTall(310)
	widget.OnSizeChanged = function(_, width, height)
		panel:SetTall(height + 30)
		category:InvalidateLayout()
	end
	local function refresh()
		local values = state.data.hands[state.fingerSide .. "Fingers"]
		widget:ControlValues({hand = state.fingerSide == "right" and 1 or 0, numvars = poser.fingerJointCount * 2})
		for i = 1, poser.fingerJointCount do
			local value = values[i]
			widget.FingerVars[i - 1].Value = {value[1], value[2]}
		end
	end
	for i = 1, poser.fingerJointCount do
		local marker = widget.FingerVars[i - 1]
		local setValue = marker.SetValue
		-- Keep native hit testing and mouse capture, but bind this marker to the weapon draft.
		marker:SetVarName(nil)
		marker:SetRestrictX(false)
		marker.Paint = paintFingerJoint
		marker.UpdateConVar = function() end
		marker.Think = function(self)
			local shift = input.IsShiftDown()
			if self.Dragging and self.LastShiftState ~= shift then
				self.LastShiftState = shift
				self:OnCursorMoved(self:LocalCursorPos())
			end
		end
		marker.SetValue = function(self, x, y)
			if not beginPoseEdit(state) then return end
			setValue(self, x, y)
			state.data.hands[state.fingerSide .. "Fingers"][i] = {self.Value[1], self.Value[2]}
		end
	end
	preset.OnSelect = function(box, _, _, values)
		if not beginPoseEdit(state) then box:SetValue("Grip Presets") return end
		state.data.hands[state.fingerSide .. "Fingers"] = poser.FingerJoints(values, state.fingerSide)
		refresh()
		box:SetValue("Grip Presets")
	end
	side.OnSelect = function(_, _, _, selected)
		state.fingerSide = selected
		refresh()
	end
	state.RefreshFingers = refresh
	refresh()
end

local function presetMenu(state, button)
	local items = {}
	for _, entry in ipairs(weapons.GetList()) do
		local class = entry.ClassName
		if entry.Spawnable and class ~= state.data.class then
			local source = poser.GetPreset(class)
			if source then
				local group = source.Category:sub(#"Weapons - " + 1)
				group = categories[group] or group
				items[group] = items[group] or {}
				items[group][#items[group] + 1] = {class = class, source = source}
			end
		end
	end
	local menu = DermaMenu()
	for category, list in SortedPairs(items) do
		local submenu = menu:AddSubMenu(category)
		table.sort(list, function(a, b) return (a.source.PrintName or a.class) < (b.source.PrintName or b.class) end)
		for _, item in ipairs(list) do
			local name = item.source.PrintName or item.class
			submenu:AddOption(name, function()
				state.data.animationSource = item.class
				state.source = item.source
				setStatus(state, "Кинематика и хват · " .. name, true)
			end)
		end
	end
	local x, y = button:LocalToScreen(0, button:GetTall())
	menu:Open(x, y, false, button)
end

local function stopFlying(state, closing)
	if not state.flying then return end
	state.flying = false
	if IsValid(state.viewport) then
		state.viewport:MouseCapture(false)
		state.viewport:SetCursor("arrow")
	end
	if not closing and system.HasFocus() then
		input.SetCursorPos(state.cursorX, state.cursorY)
	end
end

local function releaseFrozenCharacter(state)
	local frozen = state.frozenCharacter
	state.frozenCharacter = nil
	if frozen and IsValid(frozen.entity) then frozen.entity:InvalidateBoneCache() end
end

local function flyCamera(state)
	if not state.flying then return end
	if not input.IsMouseDown(MOUSE_RIGHT) or gui.IsGameUIVisible() or gui.IsConsoleVisible() or not system.HasFocus() then
		stopFlying(state)
		return
	end
	if not state.flyAngles then return end
	local x, y = input.GetCursorPos()
	local centerX, centerY = state.flyCenterX, state.flyCenterY
	if x ~= centerX or y ~= centerY then
		state.flyAngles.y = math.NormalizeAngle(state.flyAngles.y - (x - centerX) * 0.18)
		state.flyAngles.p = math.Clamp(state.flyAngles.p + (y - centerY) * 0.18, -89.9, 89.9)
		input.SetCursorPos(centerX, centerY)
	end
	local move = Vector()
	local function axis(positive, negative)
		return (input.IsKeyDown(positive) and 1 or 0) - (input.IsKeyDown(negative) and 1 or 0)
	end
	move:Add(state.flyAngles:Forward() * axis(KEY_W, KEY_S))
	move:Add(state.flyAngles:Right() * axis(KEY_D, KEY_A))
	move.z = move.z + (input.IsKeyDown(KEY_SPACE) and 1 or 0)
		- ((input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)) and 1 or 0)
	local speed = input.IsShiftDown() and 165 or 48
	state.flyOrigin = state.flyOrigin + move:GetNormalized() * speed * RealFrameTime()
end

local function viewportControls(state, viewport)
	state.viewport = viewport
	function viewport:OnMousePressed(code)
		if state.flying then return end
		if code == MOUSE_RIGHT and state.animator then
			state.cursorX, state.cursorY = input.GetCursorPos()
			state.drag, state.ads, state.flying = nil, false, true
			state.flyCenterX, state.flyCenterY = self:LocalToScreen(math.floor(self:GetWide() / 2), math.floor(self:GetTall() / 2))
			state.panel:RequestFocus()
			self:MouseCapture(true)
			self:SetCursor("blank")
			input.SetCursorPos(state.flyCenterX, state.flyCenterY)
			return
		end
		if code ~= MOUSE_LEFT and code ~= MOUSE_MIDDLE then return end
		local x, y = gui.MousePos()
		local segment = code == MOUSE_LEFT and not state.ads and pickHandle(state, x, y)
		if state.animator and (not segment or state.animator.playing) then return end
		state.drag = {button = code, x = x, y = y, kind = code == MOUSE_MIDDLE and "pan" or "orbit"}
		if segment then
			local handle = segment.handle
			local pos, ang = modeValues(state)
			state.drag.kind, state.drag.axis = "gizmo", handle.axis
			state.drag.rotation = state.rotate
			state.drag.mode, state.drag.attachment = state.mode, state.attachment
			state.drag.value = (state.rotate and ang or pos)[handle.axis]
			local pixels = segment.dx ^ 2 + segment.dy ^ 2
			state.drag.dx = segment.dx * handle.amount / pixels
			state.drag.dy = segment.dy * handle.amount / pixels
		else
			state.ads = false
		end
		self:MouseCapture(true)
	end
	function viewport:OnMouseReleased(code)
		if code == MOUSE_RIGHT and state.flying then stopFlying(state) return end
		if state.drag and state.drag.button == code then
			state.drag = nil
			self:MouseCapture(false)
		end
	end
	function viewport:OnCursorMoved()
		local drag = state.drag
		if not drag then return end
		local x, y = gui.MousePos()
		local dx, dy = x - drag.x, y - drag.y
		if drag.kind == "gizmo" then
			if drag.mode ~= state.mode or drag.attachment ~= state.attachment then return end
			local scale = state.attachment and input.IsShiftDown() and 0.1 or 1
			drag.value = drag.value + (dx * drag.dx + dy * drag.dy) * scale
			if drag.rotation then
				local limit = poser.animationAngleLimit
				drag.value = state.animator and math.Clamp(drag.value, -limit, limit) or math.NormalizeAngle(drag.value)
			else
				drag.value = math.Clamp(drag.value, -512, 512)
			end
			drag.x, drag.y = x, y
			setModeValue(state, drag.rotation, drag.axis, drag.value)
			refreshSliders(state)
			return
		end
		drag.x, drag.y = x, y
		if drag.kind == "orbit" then
			state.yaw = math.NormalizeAngle(state.yaw - dx * 0.35)
			state.pitch = math.Clamp(state.pitch - dy * 0.35, -89, 89)
		elseif state.viewAngles then
			local units = state.distance / math.max(ScrH(), 1)
			state.pan = state.pan - state.viewAngles:Right() * dx * units + state.viewAngles:Up() * dy * units
		end
	end
	function viewport:OnMouseWheeled(delta)
		if state.animator then return end
		state.ads = false
		state.distance = math.Clamp(state.distance * 0.86 ^ delta, 6, 250)
		return true
	end
end

local function open(wep)
	if not IsValid(wep) or poser.ActiveWeapon(LocalPlayer()) ~= wep then return end
	if poser.session then close(poser.session) return end
	local ply = LocalPlayer()
	local eye = ply:EyeAngles()
	local state = {wep = wep, data = poser.Snapshot(wep), eyeAngles = eye, mode = "world", action = "idle",
		focus = ply:EyePos() + eye:Forward() * 18 - eye:Up() * 6, pan = Vector(), pitch = 11,
		yaw = eye.y - 115, distance = 46, frames = {}, attachmentFrames = {}, attachmentDraft = {},
		handles = {}, sliders = {}, elapsed = 0}
	state.defaultLeftIK = poser.DefaultLeftHandIK(wep)
	state.source = poser.GetPreset(state.data.animationSource)
	poser.session = state

	local panel = vgui.Create("EditablePanel")
	state.panel = panel
	panel:SetSize(ScrW(), ScrH())
	panel:MakePopup()
	if gui.IsConsoleVisible() then RunConsoleCommand("hideconsole") end
	panel.OnRemove = function()
		stopFlying(state, true)
		releaseFrozenCharacter(state)
		poser.CloseAnimator(state)
		if IsValid(state.magazine) then state.magazine:Remove() end
		if IsValid(wep) and IsValid(wep.CatPoserDonor) and state.data.animationSource ~= wep.PoserAnimationSource then
			wep.CatPoserDonor:Remove()
		end
		if poser.session == state then poser.session = nil end
	end
	panel.Think = function()
		if poser.ActiveWeapon(ply) ~= wep or (input.IsKeyDown(KEY_ESCAPE) and not gui.IsConsoleVisible()) then close(state) return end
		state.elapsed = state.elapsed + RealFrameTime() * (state.slow and 0.3 or 1)
		poser.UpdateAnimator(state)
		flyCamera(state)
		if panel:GetWide() ~= ScrW() or panel:GetTall() ~= ScrH() then panel:SetSize(ScrW(), ScrH()) end
		if state.saveTime and RealTime() - state.saveTime > 5 then
			state.saveTime, state.pendingAttachments = nil, nil
			setStatus(state, "Сервер не подтвердил сохранение.", false)
		end
	end

	poser.CreateAnimatorTimeline(state, panel)
	local sidebar = panel:Add("DPanel")
	sidebar:Dock(RIGHT)
	sidebar:DockMargin(0, 14, 14, 14)
	sidebar:SetWide(math.Clamp(math.Round(ScrW() * 0.17), 310, 348))
	sidebar:DockPadding(12, 8, 12, 8)
	sidebar.Paint = function(_, w, h)
		if state.animator then
			surface.SetDrawColor(9, 9, 9, 180)
			surface.DrawRect(0, 0, w, h)
			hg.VGUI.DrawWONFrame(0, 0, w, h, 120, true)
		else
			draw.RoundedBox(6, 0, 0, w, h, panelColor)
		end
	end
	local viewport = panel:Add("DPanel")
	viewport:Dock(FILL)
	viewport:SetMouseInputEnabled(true)
	viewport.Paint = function(self, w, h)
		local hint = "ЛКМ  орбита / ось     СКМ  панорама     Колесо  зум"
		if state.animator then hint = "ПКМ  обзор     WASD  полёт     Space / Ctrl  высота     Shift  ускорение" end
		if state.attachment then hint = hint .. "     Shift  точное перетаскивание" end
		draw.SimpleText(hint, "DermaDefaultBold", 18, h - 26, textColor)
	end
	viewportControls(state, viewport)

	local tabs = sidebar:Add("DPanel")
	tabs:Dock(TOP)
	tabs:SetTall(28)
	tabs:SetPaintBackground(false)
	local poserTab = poser.AnimatorButton(tabs, "Weapon Poser", function() state.SwitchTab(false) end)
	poserTab:Dock(LEFT)
	poserTab:SetWide(140)
	poserTab:DockMargin(0, 0, 6, 0)
	poserTab.AnimatorActive = true
	local animatorTab = poser.AnimatorButton(tabs, "Weapon Animator", function() state.SwitchTab(true) end)
	animatorTab:Dock(FILL)
	poserTab:SetFont("ZCity_SuperTiny")
	animatorTab:SetFont("ZCity_SuperTiny")
	addLabel(sidebar, (wep.PrintName or wep:GetClass()) .. "  ·  " .. wep:GetClass(), 19, muted)
	addButton(sidebar, "Закрыть  [Esc]", function() close(state) end):Dock(BOTTOM)
	local scroll = sidebar:Add("DScrollPanel")
	scroll:Dock(FILL)
	local content = scroll:GetCanvas()
	local modeSelect = content:Add("DComboBox")
	modeSelect:Dock(TOP)
	modeSelect:DockMargin(0, 4, 0, 4)
	modeSelect:SetTall(27)
	modeSelect:SetSortItems(false)
	modeSelect.OnSelect = function(_, _, _, mode)
		local frame = state.attachmentFrames[mode]
		local previous = state.attachment
		if state.mode ~= mode and previous ~= mode then state.handles = {} end
		state.attachment = frame and mode or nil
		state.mode = frame and "attachment" or mode
		if frame and previous ~= mode then
			state.ads = false
			state.pan = Vector()
			local pos = modeValues(state)
			state.attachmentFocus = LocalToWorld(Vector(unpack(pos)), angle_zero, frame[1], frame[2])
		end
		refreshSliders(state)
		content:InvalidateLayout()
	end
	local lock = content:Add("DCheckBoxLabel")
	lock:Dock(TOP)
	lock:DockMargin(0, 3, 0, 6)
	lock:SetText("Lock Hands IK to Weapon")
	lock:SetTextColor(textColor)
	lock:SetValue(state.data.hands.lock and 1 or 0)
	lock.OnChange = function(_, value)
		if state.syncing or not beginPoseEdit(state) then return end
		state.data.hands.lock = value
	end
	local lockWeapon = content:Add("DCheckBoxLabel")
	lockWeapon:Dock(TOP)
	lockWeapon:DockMargin(0, 0, 0, 6)
	lockWeapon:SetText("Lock Weapon to Right Hand IK")
	lockWeapon:SetTextColor(Color(235, 235, 235))
	lockWeapon:SetChecked(state.data.hands.lockWeapon == true)
	lockWeapon.OnChange = function(box, value)
		if not beginPoseEdit(state) then
			box:SetChecked(state.data.hands.lockWeapon == true)
			return
		end
		state.data.hands.lockWeapon = value
		state.data.weaponLockWeight = nil
	end
	lockWeapon.Think = function(box)
		if state.animator and state.animator.playing then
			box:SetChecked(state.data.hands.lockWeapon == true)
		end
	end
	local leftIK = content:Add("DCheckBoxLabel")
	leftIK:Dock(TOP)
	leftIK:DockMargin(0, 0, 0, 6)
	leftIK:SetText("Enable Left Hand IK")
	leftIK:SetTextColor(Color(235, 235, 235))
	leftIK:SetValue(poser.LeftHandIKEnabled(state.data.hands, state.defaultLeftIK) and 1 or 0)
	function state.SetLeftHandIK(value)
		if not beginPoseEdit(state) then return end
		state.data.hands.leftIK = value
		state.data.leftIKWeight = nil
	end
	leftIK.OnChange = function(_, value)
		if not state.syncing and not state.animator then state.SetLeftHandIK(value) end
	end
	local freeze = content:Add("DCheckBoxLabel")
	freeze:Dock(TOP)
	freeze:DockMargin(0, 0, 0, 6)
	freeze:SetText("Freeze Character")
	freeze:SetTextColor(Color(235, 235, 235))
	freeze:SetTooltip("Остановить дыхание и покачивание персонажа в предпросмотре")
	freeze.OnChange = function(_, value)
		state.freezeCharacter = value
		if not value then releaseFrozenCharacter(state) end
	end
	addButton(content, "Gizmo  ·  Перемещение", function(button)
		state.rotate = not state.rotate
		button:SetText(state.rotate and "Gizmo  ·  Вращение" or "Gizmo  ·  Перемещение")
	end)
	for i, name in ipairs({"X", "Y", "Z", "Pitch", "Yaw", "Roll"}) do
		if i == 1 then addLabel(content, "Позиция", 16, muted) end
		if i == 4 then addLabel(content, "Угол", 16, muted) end
		local slider = content:Add("DNumSlider")
		slider:Dock(TOP)
		slider:SetTall(24)
		slider:SetText(name)
		slider.Label:SetTextColor(colors[(i - 1) % 3 + 1])
		slider:GetTextArea():SetWide(65)
		slider:SetDecimals(4)
		local staticLimit = i <= 3 and 512 or 360
		slider:SetMinMax(-staticLimit, staticLimit)
		slider.OnValueChanged = function(_, value)
			if state.syncing then return end
			local limit = i > 3 and state.animator and poser.animationAngleLimit or staticLimit
			setModeValue(state, i > 3, (i - 1) % 3 + 1, math.Clamp(value, -limit, limit))
		end
		state.sliders[i] = slider
	end
	local elbow = content:Add("DNumSlider")
	elbow:Dock(TOP)
	elbow:SetTall(24)
	elbow:SetText("Elbow Roll")
	elbow.Label:SetTextColor(textColor)
	elbow:SetDecimals(1)
	elbow:SetMinMax(-180, 180)
	elbow.OnValueChanged = function(_, value)
		local _, _, key = modeValues(state)
		if key and not state.syncing and beginPoseEdit(state) then
			state.data.hands[key] = math.Clamp(value, -180, 180)
		end
	end
	state.elbow = elbow
	refreshModes(state, modeSelect)
	modeSelect.Think = function() refreshModes(state, modeSelect) end
	addFingerControls(state, content)

	local staticControls = content:Add("DPanel")
	staticControls:Dock(TOP)
	staticControls:SetPaintBackground(false)
	staticControls.Think = function(self) if self:IsVisible() then self:SizeToChildren(false, true) end end
	addButton(staticControls, "Copy Animation / Kinematics From...", function(button) presetMenu(state, button) end)
	addLabel(staticControls, "Test Anim", 20, accent)
	for _, row in ipairs({{{"Idle", "idle"}, {"Fire", "fire"}}, {{"Reload", "reload"}, {"Reload Empty", "reload_empty"}}, {{"Inspect", "inspect"}}}) do
		local strip = staticControls:Add("DPanel")
		strip:Dock(TOP)
		strip:SetTall(29)
		strip:SetPaintBackground(false)
		for index, action in ipairs(row) do
			local button = addButton(strip, action[1], function() poser.StartAnimation(state, action[2]) end)
			button:Dock(index == 1 and #row == 2 and LEFT or FILL)
			if index == 1 and #row == 2 then button:SetWide(130) button:DockMargin(0, 0, 4, 4) end
		end
	end
	local ads = addButton(staticControls, "Toggle ADS (Прицел)", function() state.ads = not state.ads end)
	ads.Think = function(self) self:SetText(state.ads and "Toggle ADS (Прицел)  ·  ON" or "Toggle ADS (Прицел)") end
	local slow = staticControls:Add("DCheckBoxLabel")
	slow:Dock(TOP)
	slow:DockMargin(0, 2, 0, 8)
	slow:SetText("Slow-Mo 0.3x")
	slow:SetTextColor(textColor)
	slow.OnChange = function(_, value) state.slow = value end
	addButton(staticControls, "Save Pose", function()
		if state.saveTime then return end
		local draft = table.Copy(state.data)
		draft.attachmentPoses = state.attachmentDraft
		local data = poser.Validate(draft, wep:GetClass())
		if not data then setStatus(state, "Проверьте значения позы.", false) return end
		state.pendingAttachments = {}
		for id, offset in pairs(state.attachmentDraft) do
			state.pendingAttachments[id] = offset
		end
		state.saveTime = RealTime()
		setStatus(state, "Сохранение на сервере…", true)
		net.Start(channel)
		net.WriteUInt(1, 2)
		net.WriteString(util.TableToJSON(data))
		net.SendToServer()
	end)
	addButton(staticControls, "Copy Lua", function()
		local draft = table.Copy(state.data)
		for id, offset in pairs(state.attachmentDraft) do draft.attachmentPoses[id] = offset end
		local data = poser.Validate(draft, wep:GetClass())
		if not data then setStatus(state, "Проверьте значения позы.", false) return end
		SetClipboardText(poser.ToLua(data))
		setStatus(state, "Код SWEP скопирован.", true)
	end)
	state.status = addLabel(staticControls, "", 42, accent)
	state.status:SetWrap(true)
	if state.source then setStatus(state, "Кинематика и хват · " .. (state.source.PrintName or state.data.animationSource), true) end

	local function refreshPoseControls()
		refreshSliders(state)
		state.syncing = true
		lock:SetValue(state.data.hands.lock and 1 or 0)
		lockWeapon:SetChecked(state.data.hands.lockWeapon == true)
		leftIK:SetValue(poser.LeftHandIKEnabled(state.data.hands, state.defaultLeftIK) and 1 or 0)
		state.syncing = false
		state.RefreshFingers()
	end
	function state.ApplyAnimatorPose(sample, editing, refresh)
		local base = state.animationBase
		if not sample then sample = base end
		local draft = (editing or state.animator.playing) and sample or table.Copy(sample)
		state.data = {class = base.class, animationSource = base.animationSource, zoomReference = base.zoomReference,
			pose = draft.pose, hands = draft.hands, attachmentPoses = draft.attachmentPoses,
			leftIKWeight = draft.leftIKWeight, weaponLockWeight = draft.weaponLockWeight}
		state.attachmentDraft = state.data.attachmentPoses
		if refresh then refreshPoseControls() end
	end
	function state.SwitchTab(active)
		if active == (state.animator ~= nil) then return end
		state.ads, state.drag, state.handles = false, nil, {}
		viewport:MouseCapture(false)
		stopFlying(state)
		if active then
			state.staticData, state.staticAttachmentDraft = state.data, state.attachmentDraft
			state.animationBase = table.Copy(state.data)
			for id, offset in pairs(state.attachmentDraft) do state.animationBase.attachmentPoses[id] = table.Copy(offset) end
		else
			state.data, state.attachmentDraft = state.staticData, state.staticAttachmentDraft
		end
		poser.ShowAnimator(state, active)
		staticControls:SetVisible(not active)
		leftIK:SetVisible(not active)
		poserTab.AnimatorActive = not active
		animatorTab.AnimatorActive = active
		refreshPoseControls()
		content:InvalidateLayout()
		panel:InvalidateLayout(true)
	end
end

hook.Add("StartCommand", "CatatoniaWeaponPoser.Input", function(ply, cmd)
	local state = poser.session
	if state and ply == LocalPlayer() and poser.ActiveWeapon(ply) == state.wep then
		cmd:ClearButtons()
		cmd:ClearMovement()
		cmd:SetMouseWheel(0)
		cmd:SetImpulse(0)
		cmd:SetViewAngles(state.eyeAngles)
	end
end)

hook.Add("PlayerBindPress", "CatatoniaWeaponPoser.Input", function(ply, bind)
	if not poser.session or ply ~= LocalPlayer() then return end
	if bind:match("^slot%d") or bind == "invnext" or bind == "invprev" or bind == "lastinv" then return true end
end)

hook.Add("InitPostEntity", "CatatoniaWeaponPoser.Sync", function()
	net.Start(channel)
	net.WriteUInt(0, 2)
	net.SendToServer()
end)

net.Receive(channel, function()
	local message = net.ReadUInt(2)
	if message == 0 then
		open(net.ReadEntity())
	elseif message == 1 then
		local data = util.JSONToTable(net.ReadString())
		local clean = data and poser.Validate(data, data.class)
		if clean then
			poser.ApplyClass(clean.class, clean)
			local state = poser.session
			if state and state.data.class == clean.class and clean.attachmentPoses then
				local draft = state.animator and state.staticData or state.data
				draft.attachmentPoses = clean.attachmentPoses
				if not state.animator and not state.drag then refreshSliders(state) end
			end
		end
	elseif message == 2 then
		local ok, status = net.ReadBool(), net.ReadString()
		local state = poser.session
		if state then
			if ok then
				local draft = state.animator and state.staticAttachmentDraft or state.attachmentDraft
				for id, offset in pairs(state.pendingAttachments or {}) do
					if draft[id] == offset then draft[id] = nil end
				end
				if not state.animator and not state.drag then refreshSliders(state) end
			end
			state.saveTime, state.pendingAttachments = nil, nil
			setStatus(state, status, ok)
		end
	end
end)
