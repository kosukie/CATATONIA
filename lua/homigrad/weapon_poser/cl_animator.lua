hg.weaponPoser = hg.weaponPoser or {}
local poser = hg.weaponPoser

local chalk = Color(235, 235, 235)
local muted = Color(158, 158, 158)
local disabled = Color(114, 114, 114)
local font = "ZCity_Tiny"
local smallFont = "ZCity_SuperTiny"
local eventLabels = {mag_out = "Mag Out", mag_in = "Mag In", sound = "Play Sound"}

local function framePaint(_, w, h)
	surface.SetDrawColor(9, 9, 9, 180)
	surface.DrawRect(0, 0, w, h)
	hg.VGUI.DrawWONFrame(0, 0, w, h, 120, true)
end

local function buttonPaint(button, w, h)
	local active = button:IsEnabled() and (button:IsHovered() or button.AnimatorActive)
	local shade = active and 42 or 24
	surface.SetDrawColor(shade, shade, shade, 235)
	surface.DrawRect(0, 0, w, h)
	hg.VGUI.DrawWONFrame(0, 0, w, h, active and 255 or 88, false)
	button:SetTextColor(button:IsEnabled() and chalk or disabled)
end

local function bounds(panel, x, y, w, h)
	panel:SetPos(x, y)
	panel:SetSize(w, h)
end

function poser.AnimatorButton(parent, title, action)
	local button = parent:Add("DButton")
	button:SetFont(font)
	button:SetText(title)
	button.Paint = buttonPaint
	button.DoClick = action
	return button
end

local function openMenu(button)
	local menu = DermaMenu()
	menu.Paint = framePaint
	local x, y = button:LocalToScreen(0, button:GetTall())
	return menu, x, y
end

local function addOption(menu, label, action)
	local option = menu:AddOption(label, action)
	option:SetFont(font)
	option.Paint = buttonPaint
	return option
end

local function resetDrops(animator)
	for _, prop in ipairs(animator.previewDrops) do SafeRemoveEntity(prop) end
	animator.previewDrops = {}
	animator.drops = {}
end

local function updateEvents(animator, frame, play)
	animator.cursor = poser.AnimationEvents(animator.clip, animator.cursor, frame, function(event, key)
		if event.kind == "sound" and play then
			poser.PlayAnimationSound(event.sound)
		elseif event.kind == "mag_out" then
			animator.magHidden = true
			if play then animator.drops[#animator.drops + 1] = key end
		elseif event.kind == "mag_in" then
			animator.magHidden = false
		end
	end)
	if play and animator.stockSounds then
		animator.stockCursor = poser.AnimationEvents(animator.stockSounds, animator.stockCursor, frame, function(event)
			poser.PlayAnimationSound(event.sound)
		end)
	end
end

local function seek(state, frame, key)
	local animator = state.animation
	animator.playing, animator.frame, animator.key = false, frame, key
	animator.previewWeight = nil
	animator.stockSounds = nil
	animator.dragging, animator.cursor, animator.magHidden = nil, 1, false
	animator.startedFromSeek = true
	resetDrops(animator)
	updateEvents(animator, frame, false)
	state.ApplyAnimatorPose(key or poser.SampleAnimation(animator.clip, frame, state.defaultLeftIK), key ~= nil, true)
end

local function selectSlot(state, slot)
	local animator = state.animation
	if not animator.clips[slot] then
		local saved = poser.GetAnimation(state.wep, slot, true)
		animator.clips[slot] = saved and table.Copy(saved) or {
			version = 1, class = state.wep:GetClass(), slot = slot, durationFrames = 105, keys = {},
			chance = slot == "easter_egg_reload" and 1 or nil,
		}
	end
	animator.clip = animator.clips[slot]
	local first = animator.clip.keys[1]
	seek(state, first and first.frame or 0, first)
end

local function sortKeys(clip)
	table.sort(clip.keys, function(a, b) return a.frame < b.frame end)
end

local function atFrame(clip, frame, except)
	for _, key in ipairs(clip.keys) do
		if key ~= except and key.frame == frame then return key end
	end
end

local function addKey(state)
	local animator = state.animator
	local clip, frame = animator.clip, math.Round(animator.frame)
	local key = atFrame(clip, frame)
	if not key then
		if #clip.keys >= poser.animationMaxKeys then return end
		key = {frame = frame, events = {}}
		clip.keys[#clip.keys + 1] = key
		sortKeys(clip)
	end
	key.pose = table.Copy(state.data.pose)
	key.hands = table.Copy(state.data.hands)
	key.hands.leftIK = poser.LeftHandIKEnabled(key.hands, state.defaultLeftIK)
	key.attachmentPoses = table.Copy(state.data.attachmentPoses)
	animator.status = ""
	seek(state, frame, key)
end

local function addSound(state, key, replace)
	local animator = state.animator
	local old = animator.soundWindow
	if IsValid(old) then old:Remove() end
	local window = vgui.Create("DFrame", state.panel)
	animator.soundWindow = window
	window:SetTitle("Play Sound")
	window:SetSize(math.min(690, ScrW() - 40), math.min(490, ScrH() - 40))
	window:Center()
	window:MakePopup()
	window.Paint = framePaint
	window:DockPadding(14, 30, 14, 14)

	local actions = window:Add("DPanel")
	actions:Dock(BOTTOM)
	actions:DockMargin(0, 6, 0, 0)
	actions:SetTall(28)
	actions:SetPaintBackground(false)
	local path
	local function choose()
		if not path or state.animator ~= animator or animator.key ~= key then return end
		if replace then
			if not table.HasValue(key.events, replace) then return end
			replace.sound = path
		elseif #key.events < poser.animationMaxEvents then
			key.events[#key.events + 1] = {kind = "sound", sound = path}
		end
		window:Remove()
	end
	local use = poser.AnimatorButton(actions, replace and "Replace Sound" or "Add Sound", choose)
	use:Dock(RIGHT)
	use:SetWide(110)
	use:SetEnabled(false)
	local test = poser.AnimatorButton(actions, "Preview Sound", function() if path then poser.PlayAnimationSound(path) end end)
	test:Dock(LEFT)
	test:SetWide(130)
	test:SetEnabled(false)

	local browser = window:Add("DFileBrowser")
	browser:Dock(FILL)
	browser:SetBaseFolder("sound")
	browser:SetFileTypes("*.wav *.mp3 *.ogg")
	browser:SetCurrentFolder(replace and "sound/" .. string.GetPathFromFilename(replace.sound) or "sound/weapons")
	browser:SetOpen(true)
	local function selectSound(_, filePath)
		local selected = filePath:sub(7)
		path = poser.AnimationSoundPath(selected) and selected or nil
		use:SetEnabled(path ~= nil)
		test:SetEnabled(path ~= nil)
	end
	browser.OnSelect = selectSound
	browser.OnDoubleClick = function(self, filePath) selectSound(self, filePath) choose() end
end

local function moveSound(state, key, event)
	local animator = state.animator
	local clip = animator.clip
	Derma_StringRequest("Move Sound", "Введите номер кадра, на котором уже есть ключ.", tostring(key.frame), function(input)
		if state.animator ~= animator or animator.clip ~= clip or animator.playing or animator.importJob
			or not table.HasValue(clip.keys, key) then return end
		local frame = tonumber(input)
		if frame == key.frame then return end
		local target = frame and atFrame(clip, frame)
		if not target or #target.events >= poser.animationMaxEvents then
			animator.status = "Выберите существующий ключ со свободным местом для события."
			return
		end
		if table.HasValue(key.events, event) then
			table.RemoveByValue(key.events, event)
			target.events[#target.events + 1] = event
			seek(state, target.frame, target)
			animator.status = "Звук перенесён на кадр " .. target.frame .. "."
		end
	end)
end

local function eventMenu(state, button)
	local key = state.animator.key
	if not key then return end
	local menu, x, y = openMenu(button)
	if #key.events < poser.animationMaxEvents then
		for _, kind in ipairs({"mag_out", "mag_in", "sound"}) do
			addOption(menu, eventLabels[kind], function()
				if kind == "sound" then addSound(state, key) return end
				key.events[#key.events + 1] = {kind = kind}
				seek(state, key.frame, key)
			end)
		end
	end
	for index, event in ipairs(key.events) do
		if event.kind == "sound" then
			local actions, heading = menu:AddSubMenu(event.sound)
			actions.Paint = framePaint
			heading:SetFont(font)
			heading.Paint = buttonPaint
			addOption(actions, "Move Sound…", function() moveSound(state, key, event) end)
			addOption(actions, "Replace Sound…", function() addSound(state, key, event) end)
			addOption(actions, "Delete Sound", function()
				table.RemoveByValue(key.events, event)
				seek(state, key.frame, key)
			end)
		else
			addOption(menu, "Удалить · " .. eventLabels[event.kind], function()
				table.remove(key.events, index)
				seek(state, key.frame, key)
			end)
		end
	end
	menu:Open(x, y, false, button)
end

local function save(state)
	local animator = state.animator
	if animator.saveTime then return end
	local input = table.Copy(animator.clip)
	for _, key in ipairs(input.keys) do
		key.hands.leftIK = poser.LeftHandIKEnabled(key.hands, state.defaultLeftIK)
	end
	local data = poser.ValidateAnimation(input, input.class, input.slot)
	if not data then animator.status = "Проверьте значения ключей и событий." return end
	local packet = poser.EncodeAnimation(data)
	if not packet then animator.status = "Клип превышает допустимый размер." return end
	animator.saveTime, animator.status = RealTime(), "Сохранение на сервере…"
	poser.SendAnimationPackets(packet, true, net.SendToServer)
end

local function setClipLeftIK(clip, enabled)
	for _, key in ipairs(clip.keys) do key.hands.leftIK = enabled end
end

local function importAnimation(state)
	local animator = state.animator
	local slot = animator.clip.slot
	local leftIK = state.defaultLeftIK
	local existing = poser.GetAnimation(state.wep, slot)
	if existing then
		local clip = table.Copy(existing)
		setClipLeftIK(clip, leftIK)
		local sounds = poser.ImportStockReloadSounds(state.wep, clip)
		animator.clips[slot], animator.clip = clip, clip
		seek(state, clip.keys[1].frame, clip.keys[1])
		animator.status = sounds > 0 and string.format("Текущий клип загружен, добавлено звуков: %d.", sounds) or "Загружен текущий клип оружия."
		return
	end
	if not state.frames.world then
		animator.status = "Подождите, пока появится модель оружия."
		return
	end
	local duration
	if slot == "deploy" then
		duration = state.wep:GetDeployDuration()
	elseif slot == "inspect" then
		duration = 5
	else
		duration = (state.wep.ReloadTime or 3) * (slot == "reload" and 2 / 3 or 1)
	end
	local frames = math.Clamp(math.Round(duration * poser.animationFPS), 1, poser.animationMaxFrames)
	local anchor = state.frames.world
	animator.importJob = {
		clip = {version = 1, class = state.wep:GetClass(), slot = slot, keys = {}, durationFrames = frames},
		anchor = {Vector(anchor[1]), Angle(anchor[2])}, source = table.Copy(state.animationBase),
		duration = frames / poser.animationFPS, frame = 0, sampleIndex = 0, sampleTime = 0,
		leftIK = leftIK, magazineVisible = true, baseline = {drops = {}}, lastSample = RealTime(),
	}
	resetDrops(animator)
end

local function setTimelineInput(state, track)
	local function fromMouse(self)
		local x = self:LocalCursorPos()
		local duration = state.animation.clip.durationFrames
		return math.Clamp(math.Round((x - 6) * duration / math.max(self:GetWide() - 12, 1)), 0, duration), x
	end
	function track:OnMousePressed(code)
		if code ~= MOUSE_LEFT then return end
		local animator = state.animator
		if animator.importJob then return end
		local frame, x = fromMouse(self)
		local hit, nearest = nil, 8
		for _, key in ipairs(animator.clip.keys) do
			local keyX = 6 + key.frame / animator.clip.durationFrames * (self:GetWide() - 12)
			local distance = math.abs(keyX - x)
			if distance < nearest then hit, nearest = key, distance end
		end
		local _, y = self:LocalCursorPos()
		if y < 25 then hit = nil end
		seek(state, hit and hit.frame or frame, hit)
		animator.dragging = {key = hit, offset = hit and frame - hit.frame or 0}
		self:MouseCapture(true)
	end
	function track:OnCursorMoved()
		local animator = state.animator
		local drag = animator and animator.dragging
		if not drag then return end
		local frame = math.Clamp(fromMouse(self) - drag.offset, 0, animator.clip.durationFrames)
		if frame == animator.frame or (drag.key and atFrame(animator.clip, frame, drag.key)) then return end
		if drag.key then
			drag.key.frame = frame
			sortKeys(animator.clip)
		end
		seek(state, frame, drag.key or atFrame(animator.clip, frame))
		animator.dragging = drag
	end
	function track:OnMouseReleased(code)
		if code ~= MOUSE_LEFT then return end
		self:MouseCapture(false)
		state.animation.dragging = nil
	end
end

local function paintTrack(track, w, h)
	local animator = track.Animator
	local clip = animator.clip
	if not clip then return end
	surface.SetDrawColor(24, 24, 24, 215)
	surface.DrawRect(0, 0, w, h)
	hg.VGUI.DrawWONFrame(0, 0, w, h, 82, false)
	local function xAt(frame) return math.Round(6 + frame / clip.durationFrames * (w - 12)) end
	local function tick(frame, height)
		local x = xAt(frame)
		surface.SetDrawColor(158, 158, 158, 135)
		surface.DrawLine(x, 22 - height, x, 22)
	end
	local intervals = {3, 6, 15, 30, 60, 120}
	local step = intervals[#intervals]
	for _, interval in ipairs(intervals) do
		if (w - 12) * interval / clip.durationFrames >= 60 then step = interval break end
	end
	local substep = math.max(1, math.floor(step / 5))
	for frame = 0, clip.durationFrames, substep do tick(frame, 4) end
	local function label(frame, align)
		tick(frame, 8)
		draw.SimpleText(string.format("%.1fs", frame / poser.animationFPS), smallFont,
			xAt(frame), 2, muted, align)
	end
	label(0, TEXT_ALIGN_LEFT)
	for frame = step, clip.durationFrames - step * 0.6, step do label(frame, TEXT_ALIGN_CENTER) end
	label(clip.durationFrames, TEXT_ALIGN_RIGHT)
	surface.SetDrawColor(158, 158, 158, 85)
	surface.DrawLine(5, 23, w - 5, 23)
	local center = math.Round((23 + h) * 0.5)
	for _, key in ipairs(clip.keys) do
		local x = xAt(key.frame)
		local color = animator.key == key and color_white or muted
		draw.NoTexture()
		surface.SetDrawColor(color)
		surface.DrawPoly({{x = x, y = center - 6}, {x = x + 6, y = center},
			{x = x, y = center + 6}, {x = x - 6, y = center}})
		if #key.events > 0 then surface.DrawRect(x - 2, center + 9, 4, 2) end
	end
	surface.SetDrawColor(235, 235, 235, 200)
	local x = xAt(animator.frame)
	surface.DrawLine(x, 23, x, h - 2)
end

function poser.CreateAnimatorTimeline(state, parent)
	local animator = {clips = {}, frame = 0, status = "", previewDrops = {}, drops = {}}
	state.animation = animator
	local panel = parent:Add("DPanel")
	panel:Dock(BOTTOM)
	panel:SetZPos(-10)
	panel:SetVisible(false)
	panel.Paint = framePaint
	animator.panel = panel

	local toolbar = panel:Add("DPanel")
	toolbar:SetPaintBackground(false)
	local clip = poser.AnimatorButton(toolbar, "", function(button)
		local menu, x, y = openMenu(button)
		for _, slot in ipairs(poser.animationSlots) do
			addOption(menu, slot[2], function() selectSlot(state, slot[1]) end)
		end
		menu:Open(x, y, false, button)
	end)
	local import = poser.AnimatorButton(toolbar, "Import Current Anim", function()
		if #animator.clip.keys == 0 then importAnimation(state) return end
		local previous = animator.clip
		Derma_Query("Заменить ключи выбранного клипа текущей анимацией оружия?", "Import Current Anim",
			"Импортировать", function()
				if state.animator == animator and animator.clip == previous and not animator.playing and not animator.saveTime then
					importAnimation(state)
				end
			end, "Отмена")
	end)
	local smooth = poser.AnimatorButton(toolbar, "Smooth Curve", function()
		if animator.playing or animator.importJob or #animator.clip.keys < 3 then return end
		poser.SmoothAnimationAngles(animator.clip)
		seek(state, animator.frame, animator.key)
		animator.status = "Углы между крайними ключами сглажены."
	end)
	smooth:SetFont(smallFont)
	local play = poser.AnimatorButton(toolbar, "Play", function()
		if animator.playing then
			animator.playing = false
			animator.previewWeight = nil
			animator.key = atFrame(animator.clip, animator.frame)
			state.ApplyAnimatorPose(poser.SampleAnimation(animator.clip, animator.frame, state.defaultLeftIK), animator.key ~= nil, true)
			return
		end
		if animator.frame >= animator.clip.durationFrames then seek(state, 0) end
		animator.playing, animator.key = true, nil
		animator.previewWeight = poser.AnimationBlendWeight(animator.frame / poser.animationFPS,
			animator.clip.durationFrames / poser.animationFPS)
		animator.stockSounds = nil
		if not poser.ReplacesOriginalSounds(animator.clip) then
			local duration = animator.clip.durationFrames / poser.animationFPS
			local cues = poser.GetStockReloadSounds(state.wep, animator.clip.slot, duration)
			if #cues > 0 then
				animator.stockSounds = {keys = cues}
				animator.stockCursor = 1
				while cues[animator.stockCursor] do
					local frame = cues[animator.stockCursor].frame
					if frame > animator.frame or (animator.startedFromSeek and frame == animator.frame) then break end
					animator.stockCursor = animator.stockCursor + 1
				end
			end
		end
		if animator.startedFromSeek then
			animator.startedFromSeek = false
			animator.cursor, animator.magHidden = 1, false
			updateEvents(animator, math.ceil(animator.frame) - 1, false)
			updateEvents(animator, animator.frame, true)
		end
	end)
	local loop = poser.AnimatorButton(toolbar, "Loop", function(button)
		animator.loop = not animator.loop
		button.AnimatorActive = animator.loop
	end)
	local slow = poser.AnimatorButton(toolbar, "Slow-Mo 0.3x", function(button)
		animator.slow = not animator.slow
		button.AnimatorActive = animator.slow
	end)
	local add = poser.AnimatorButton(toolbar, "+ Add Keyframe", function() addKey(state) end)
	local delete = poser.AnimatorButton(toolbar, "Delete Keyframe", function()
		local key = animator.key
		if not key then return end
		table.RemoveByValue(animator.clip.keys, key)
		seek(state, animator.frame)
	end)
	local saveButton = poser.AnimatorButton(toolbar, "Save Animation", function() save(state) end)
	local track = panel:Add("DPanel")
	track.Animator = animator
	track.Paint = paintTrack
	setTimelineInput(state, track)

	local details = panel:Add("DPanel")
	details:SetPaintBackground(false)
	local events = poser.AnimatorButton(details, "Events…", function(button) eventMenu(state, button) end)
	local summary = details:Add("DLabel")
	summary:SetFont(smallFont)
	summary:SetTextColor(chalk)
	local time = details:Add("DLabel")
	time:SetFont(smallFont)
	time:SetTextColor(muted)
	time:SetContentAlignment(6)

	local function numberEntry(title, getValue, apply)
		local entry = details:Add("DTextEntry")
		entry:SetFont(smallFont)
		entry:SetTooltip(title)
		entry:SetNumeric(true)
		entry:SetTextColor(chalk)
		local caption = details:Add("DLabel")
		caption:SetFont(smallFont)
		caption:SetTextColor(muted)
		caption:SetText(title)
		caption:SetContentAlignment(6)
		entry.Paint = function(self, w, h)
			surface.SetDrawColor(24, 24, 24, 235)
			surface.DrawRect(0, 0, w, h)
			hg.VGUI.DrawWONFrame(0, 0, w, h, self:HasFocus() and 255 or 88)
			self:DrawTextEntryText(chalk, muted, chalk)
		end
		local function commit(self)
			if not state.animator or animator.playing then return end
			local value = tonumber(self:GetValue())
			if value then apply(value) end
			self:SetText(getValue())
		end
		entry.OnEnter = function(self)
			commit(self)
			self:KillFocus()
		end
		local onLoseFocus = entry.OnLoseFocus
		entry.OnLoseFocus = function(self)
			onLoseFocus(self)
			commit(self)
		end
		entry.Think = function(self)
			if animator.clip and not self:HasFocus() then
				local value = getValue()
				if self:GetValue() ~= value then self:SetText(value) end
			end
		end
		return entry, caption
	end
	local duration, durationLabel = numberEntry("Duration, s", function()
		return string.format("%.2f", animator.clip.durationFrames / poser.animationFPS)
	end, function(value)
		local last = animator.clip.keys[#animator.clip.keys]
		animator.clip.durationFrames = math.Clamp(math.Round(value * poser.animationFPS), last and math.max(1, last.frame) or 1,
			poser.animationMaxFrames)
		if animator.frame > animator.clip.durationFrames then seek(state, animator.clip.durationFrames) end
	end)
	local chance, chanceLabel = numberEntry("Chance, %", function()
		return string.format("%.2f", animator.clip.chance or 0)
	end, function(value)
		if animator.clip.slot == "easter_egg_reload" then animator.clip.chance = math.Round(math.Clamp(value, 0, 100), 2) end
	end)
	local leftTools = panel:Add("DPanel")
	leftTools:SetPaintBackground(false)
	local leftIK = leftTools:Add("DCheckBoxLabel")
	leftIK:SetText("Enable Left Hand IK")
	leftIK.Label:SetFont(smallFont)
	leftIK:SetTextColor(chalk)
	leftIK.OnChange = function(_, enabled)
		if not animator.playing and not animator.importJob then state.SetLeftHandIK(enabled) end
	end
	local function setEverywhere(enabled)
		if animator.playing or animator.importJob or #animator.clip.keys == 0 then return end
		setClipLeftIK(animator.clip, enabled)
		state.SetLeftHandIK(enabled)
		leftIK:SetChecked(enabled)
	end
	local addLeftIK = poser.AnimatorButton(leftTools, "Add Left IK Everywhere", function() setEverywhere(true) end)
	local clearLeftIK = poser.AnimatorButton(leftTools, "Clear Left IK Everywhere", function() setEverywhere(false) end)
	addLeftIK:SetFont(smallFont)
	clearLeftIK:SetFont(smallFont)
	local status = panel:Add("DLabel")
	status:SetFont(smallFont)
	status:SetTextColor(chalk)
	local mute = panel:Add("DCheckBoxLabel")
	mute:SetText("Mute Original Sounds")
	mute.Label:SetFont(smallFont)
	mute:SetTextColor(chalk)
	mute:SetTooltip("Заглушает штатные звуки перезарядки. События Play Sound продолжают работать.")
	mute.OnChange = function(_, value)
		if not animator.playing and not animator.importJob then animator.clip.muteOriginalSounds = value end
	end

	function panel:PerformLayout(w, h)
		local scale = math.Clamp(math.min(ScrW() / 1920, ScrH() / 1080), 0.72, 1.15)
		local pad, gap = math.Round(16 * scale), math.Round(8 * scale)
		local row = math.max(24, math.Round(30 * scale))
		local width = w - pad * 2
		bounds(toolbar, pad, pad, width, row)
		local available = width - 8 * gap
		local x = 0
		for index, button in ipairs({clip, import, smooth, play, loop, slow, add, delete, saveButton}) do
			local ratio = ({0.175, 0.16, 0.105, 0.065, 0.055, 0.10, 0.115, 0.115, 0.11})[index]
			local buttonWidth = index == 9 and width - x or math.floor(available * ratio)
			bounds(button, x, 0, buttonWidth, row)
			x = x + buttonWidth + gap
		end
		local trackHeight = math.max(48, h - pad * 2 - gap * 4 - row * 3 - 16)
		bounds(track, pad, pad + row + gap, width, trackHeight)
		bounds(details, pad, pad + row + trackHeight + gap * 2, width, row)
		local fieldWidth = math.Round(55 * scale)
		local captionWidth = math.Round(82 * scale)
		local eventWidth = math.Round(120 * scale)
		local timeWidth = math.Round(124 * scale)
		bounds(events, 0, 0, eventWidth, row)
		bounds(duration, width - fieldWidth, 0, fieldWidth, row)
		bounds(durationLabel, width - fieldWidth - captionWidth - gap, 0, captionWidth, row)
		local chanceStart = durationLabel:GetX() - gap
		bounds(chance, chanceStart - fieldWidth, 0, fieldWidth, row)
		bounds(chanceLabel, chance:GetX() - gap - captionWidth, 0, captionWidth, row)
		bounds(time, chanceLabel:GetX() - timeWidth - gap, 0, timeWidth, row)
		bounds(summary, eventWidth + gap, 0, math.max(0, time:GetX() - eventWidth - gap * 2), row)
		bounds(leftTools, pad, details:GetY() + row + gap, width, row)
		surface.SetFont(smallFont)
		local leftWidth = surface.GetTextSize(leftIK:GetText()) + 28
		local addWidth = surface.GetTextSize(addLeftIK:GetText()) + 20
		local clearWidth = surface.GetTextSize(clearLeftIK:GetText()) + 20
		bounds(leftIK, 0, 0, leftWidth, row)
		bounds(addLeftIK, leftWidth + gap, 0, addWidth, row)
		bounds(clearLeftIK, leftWidth + addWidth + gap * 2, 0, clearWidth, row)
		local soundWidth = surface.GetTextSize(mute:GetText()) + 28
		local statusY = leftTools:GetY() + row + gap
		bounds(status, pad, statusY, width - soundWidth - gap, 16)
		bounds(mute, pad + width - soundWidth, statusY, soundWidth, 16)
	end

	function panel:Think()
		if not animator.clip then return end
		local busy = animator.importJob ~= nil
		local active = animator.playing or busy
		for _, slot in ipairs(poser.animationSlots) do
			if slot[1] == animator.clip.slot then clip:SetText(slot[2] .. "  ▾") break end
		end
		play:SetText(animator.playing and "Pause" or "Play")
		play:SetEnabled(not busy and #animator.clip.keys > 0)
		clip:SetEnabled(not busy)
		import:SetEnabled(not active and not animator.saveTime and
			(animator.clip.slot ~= "easter_egg_reload" or poser.GetAnimation(state.wep, animator.clip.slot) ~= nil))
		smooth:SetEnabled(not active and #animator.clip.keys >= 3)
		add:SetEnabled(not active and (#animator.clip.keys < poser.animationMaxKeys or animator.key ~= nil))
		delete:SetEnabled(animator.key ~= nil and not active)
		events:SetEnabled(animator.key ~= nil and not active)
		saveButton:SetEnabled(not animator.saveTime and not active)
		duration:SetEditable(not active)
		leftIK:SetChecked(poser.LeftHandIKEnabled(state.data.hands, state.defaultLeftIK))
		leftIK.Button:SetEnabled(not active)
		leftIK.Label:SetMouseInputEnabled(not active)
		addLeftIK:SetEnabled(not active and #animator.clip.keys > 0)
		clearLeftIK:SetEnabled(not active and #animator.clip.keys > 0)
		mute:SetVisible(poser.IsReloadAnimation(animator.clip.slot))
		mute:SetChecked(animator.clip.muteOriginalSounds == true)
		mute.Button:SetEnabled(not active)
		mute.Label:SetMouseInputEnabled(not active)
		chance:SetEditable(not active)
		chance:SetVisible(animator.clip.slot == "easter_egg_reload")
		chanceLabel:SetVisible(chance:IsVisible())
		time:SetText(string.format("%.2fs  /  F%03d", animator.frame / poser.animationFPS, math.Round(animator.frame)))
		local labels = {}
		for _, event in ipairs(animator.key and animator.key.events or {}) do labels[#labels + 1] = event.sound or eventLabels[event.kind] end
		local description = #labels > 0 and table.concat(labels, "  ·  ") or (animator.key and "Нет событий" or "Выберите ключ")
		summary:SetText(description)
		summary:SetTooltip(#labels > 0 and description or nil)
		if animator.saveTime and RealTime() - animator.saveTime > 6 then
			animator.saveTime, animator.status = nil, "Сервер не подтвердил сохранение."
		end
		status:SetText(animator.status)
		status:SetTooltip(animator.status ~= "" and animator.status or nil)
	end
end

function poser.ShowAnimator(state, active)
	local animator = state.animation
	animator.panel:SetVisible(active)
	if active then
		state.animator = animator
		if animator.clip then seek(state, animator.frame, animator.key) else selectSlot(state, "reload") end
	else
		if animator.playing then animator.frame = math.Round(animator.frame) end
		animator.playing = false
		animator.importJob = nil
		resetDrops(animator)
		state.animator = nil
	end
end

function poser.UpdateAnimator(state)
	local animator = state.animator
	if not animator then return end
	local height = math.Clamp(math.Round(ScrH() * 0.19), 155, 220) + 32
	if animator.panel:GetTall() ~= height then animator.panel:SetTall(height) end
	local job = animator.importJob
	if job then
		if job.failure or RealTime() - job.lastSample > 6 then
			animator.importJob = nil
			animator.status = job.failure or "Сэмплирование не завершилось."
		elseif job.done then
			animator.importJob = nil
			local sounds = poser.ImportStockReloadSounds(state.wep, job.clip)
			local clip = poser.ValidateAnimation(job.clip, job.clip.class, job.clip.slot)
			if not clip or not poser.EncodeAnimation(clip) then
				animator.status = "Сэмплы выходят за допустимые пределы клипа."
				return
			end
			animator.clips[clip.slot], animator.clip = clip, clip
			seek(state, 0, clip.keys[1])
			animator.status = string.format("Импортировано ключей: %d · звуков: %d", #clip.keys, sounds)
		else
			animator.status = string.format("Сэмплирование… %d%%", math.floor(100 * job.frame / job.clip.durationFrames))
		end
		return
	end
	if not animator.playing then return end
	local clip = animator.clip
	local nextFrame = animator.frame + RealFrameTime() * poser.animationFPS * (animator.slow and 0.3 or 1)
	if nextFrame >= clip.durationFrames then
		updateEvents(animator, clip.durationFrames, true)
		if animator.loop then
			animator.cursor, animator.magHidden = 1, false
			animator.stockCursor = 1
			nextFrame = nextFrame % clip.durationFrames
		else
			nextFrame = clip.durationFrames
			animator.playing = false
			animator.key = atFrame(clip, nextFrame)
		end
	end
	animator.frame = nextFrame
	animator.previewWeight = poser.AnimationBlendWeight(nextFrame / poser.animationFPS, clip.durationFrames / poser.animationFPS)
	updateEvents(animator, nextFrame, true)
	if not animator.playing then animator.magHidden = false end
	state.ApplyAnimatorPose(animator.key or poser.SampleAnimation(clip, nextFrame, state.defaultLeftIK),
		animator.key ~= nil, not animator.playing)
end

function poser.CloseAnimator(state)
	if state.animation then resetDrops(state.animation) end
end

hook.Add("InitPostEntity", "CatatoniaWeaponAnimator.Sync", function()
	net.Start(poser.animationChannel)
	net.WriteBool(false)
	net.SendToServer()
end)

local animationDownload = {}
net.Receive("CatatoniaWeaponAnimator", function(bits)
	if net.ReadBool() then
		net.ReadBool()
		local message = net.ReadString()
		local state = poser.session
		if state and state.animation.saveTime then
			state.animation.saveTime, state.animation.status = nil, message
		end
		return
	end
	local data = poser.ReadAnimationPacket(bits - 1, animationDownload)
	local clean = istable(data) and poser.ValidateAnimation(data, data.class, data.slot)
	if clean then poser.StoreAnimation(clean) end
end)
