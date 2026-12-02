local dossier = CatatoniaDossier
local paper = Material("catatonia/dossier/paper", "smooth")
local graphite = Material("catatonia/dossier/graphite", "smooth")
local destroyed = Material("catatonia/dossier/destroyed", "smooth")
local missing = Material("catatonia/dossier/missing", "smooth")
local gradient = Material("gui/gradient")
local ink = Color(34, 33, 30)
local muted = Color(79, 74, 65)
local red = Color(115, 39, 32)
local white = Color(226, 221, 207)
local cache = {}
local folder
local requestAt = 0

local reports = {
    'ARRESTED AT SCENE: Subject apprehended surrounded by multiple homicide victims. Claimed targets were "monsters."',
    "INTERROGATION LOG: Subject denies recollection of mass casualty event, citing severe hallucinations and amnesia.",
    "CUSTODY INCIDENT: Suspect charged with 27 homicides. Found hanged in holding cell — death certificate pending verification.",
    "MEDICAL RECORD (MARKLAND HOSPITAL): No criminal massacre confirmed. Subject admitted for severe overdose; resuscitated by ER staff."
}
local missingReport = "STATUS: MISSING — WHEREABOUTS UNKNOWN. Conflicting arrest, autopsy, and hospital records prevent confirmation of subject's fate. Investigation suspended indefinitely."
local sighting = "Unconfirmed report — in 2012, an unidentified male matching the subject's description struck a pedestrian with a vehicle in central Stockholm and fled the scene. Involvement suspected, never proven."

local function SubjectID(ply)
    if ply:IsBot() then return "bot_" .. ply:UserID() end
    return ply:SteamID64()
end

local function SubjectVersion(ply)
    return table.concat({
        ply:GetModel() or "",
        tostring(ply:GetNWInt("CatatoniaAppearanceRevision")),
        tostring(ply:GetNWInt("CatatoniaArchiveRevision")),
        tostring(ply:Alive()),
        tostring(ply:GetNetVar("handcuffed", false))
    }, "|")
end

local function Location(name)
    if not name or name == "" then return "UNRECORDED" end
    local chapter = name:gsub("^aomdc_", "aom_")
    if chapter == "aom_1end" then return "Stockholm Outskirts — Markland Woods" end
    if chapter == "aom_2end" or chapter == "aom_3end" then return "Stockholm — Police Custody" end
    if chapter == "aom_4end" then return "Markland Hospital, Stockholm" end
    chapter = chapter:gsub("^aom_[1-4](.+)$", "aom_%1")
    if chapter:find("^aom_hospital") then return "Markland Hospital, Stockholm (Inpatient Wing)" end
    if chapter:find("^aom_city") or chapter:find("^aom_.*alley") or chapter:find("^backalley")
        or chapter == "aom_sewer" or chapter == "aom_garage" then
        return "Stockholm — Markland District (Subway / Backalleys)"
    end
    if chapter:find("^aom_") and (chapter:find("forest", 1, true) or chapter:find("forhouse", 1, true)) then
        return "Stockholm Outskirts — Markland Woods"
    end
    return name
end

local function ArchiveLocation(name)
    return (Location(name):gsub(" %([^()]*%)$", ""))
end

local function SetColor(color)
    surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)
end

local function Texture(material, color, x, y, w, h)
    if material:IsError() then return end
    surface.SetMaterial(material)
    SetColor(color)
    surface.DrawTexturedRect(x, y, w, h)
end

local function Fonts(scale)
    local sizes = {cover = 44, title = 25, section = 16, body = 16, mono = 14, small = 13}
    local suffix = tostring(math.Round(scale * 100))
    local names = {}
    for role, size in pairs(sizes) do
        local name = "CatatoniaDossier_" .. role .. suffix
        names[role] = name
        surface.CreateFont(name, {
            font = (role == "body" or role == "title") and "Tahoma" or "Consolas",
            size = math.max(10, math.Round(scale * size)),
            weight = role == "body" and 400 or 700,
            extended = true
        })
    end
    return names
end

local function Label(parent, str, font, color, top, bottom)
    local label = vgui.Create("DLabel", parent)
    label:Dock(TOP)
    label:DockMargin(0, top or 0, 0, bottom or 0)
    label:SetFont(font)
    label:SetTextColor(color)
    label:SetText(str)
    label:SetWrap(true)
    label:SetAutoStretchVertical(true)
    return label
end

local function Rule(parent, s)
    local line = vgui.Create("DPanel", parent)
    line:Dock(TOP)
    line:DockMargin(0, s(7), 0, s(9))
    line:SetTall(1)
    line.Paint = function(_, w) surface.SetDrawColor(53, 48, 41, 90) surface.DrawRect(0, 0, w, 1) end
end

local function Section(parent, title, detail, fonts, s)
    Label(parent, title, fonts.section, ink, 0, s(3))
    Label(parent, detail, fonts.body, muted, 0, s(10))
end

local function Button(parent, str, font, action, paint)
    local btn = vgui.Create("DButton", parent)
    btn:SetText("")
    btn:SetTooltip(str)
    btn.DoClick = action
    btn.Paint = function(self, w, h)
        local textColor = paint(self, w, h)
        draw.SimpleText(str, font, w / 2, h / 2, textColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    return btn
end

local function MetalButton(button, w, h)
    draw.RoundedBox(2, 0, 0, w, h, button:IsHovered() and Color(76, 72, 64) or Color(38, 37, 34))
    surface.SetDrawColor(224, 217, 198, 76)
    surface.DrawOutlinedRect(0, 0, w, h)
    return white
end

local function TabButton(button, w, h)
    local selected = button.Active
    draw.RoundedBoxEx(4, 0, 0, w, h, selected and Color(218, 210, 192) or Color(77, 73, 65), true, true, false, false)
    surface.SetDrawColor(221, 210, 190, button:IsHovered() and 155 or 65)
    surface.DrawOutlinedRect(0, 0, w, h)
    return selected and ink or white
end

local function Stamp(material, x, y, size, angle, alpha)
    if material:IsError() then return end
    surface.SetMaterial(material)
    surface.SetDrawColor(255, 255, 255, alpha or 255)
    surface.DrawTexturedRectRotated(x, y, size, size, angle)
end

local function PortraitCard(frame, parent)
    local s, f = frame.Scale, frame.Fonts

    local picture = vgui.Create("DPanel", parent)
    picture:SetSize(s(258), s(275))
    picture.Think = function(self)
        local result = frame.Portrait
        if self.Result == result then return end
        self.Result = result
        if IsValid(self.Preview) then self.Preview:Remove() end
        self.Preview = result and result.fallback and dossier.CreatePortraitPreview(self, result.fallback) or nil
        if IsValid(self.Preview) then
            self.Preview:SetPos(s(11), s(11))
            local side = self:GetWide() - s(25)
            self.Preview:SetSize(side, side)
        end
    end
    picture.Paint = function(self, w, h)
        surface.SetDrawColor(63, 54, 43, 35)
        surface.DrawRect(s(3), s(4), w - s(3), h - s(4))
        Texture(paper, color_white, 0, 0, w - s(3), h - s(4))
        local x, y, side = s(11), s(11), w - s(25)
        surface.SetDrawColor(248, 246, 239, 255)
        surface.DrawRect(x, y, side, side)
        surface.SetDrawColor(80, 72, 62, 42)
        for i = 1, 8 do
            local mark = y + side * i / 9
            surface.DrawLine(x, mark, x + (i % 2 == 0 and side or s(16)), mark)
        end
        if self.Result and not self.Result.fallback then
            dossier.PaintPortrait(self.Result, x, y, side)
        elseif self.Result and not IsValid(self.Preview) then
            draw.SimpleText("PORTRAIT UNAVAILABLE", f.small, x + side / 2, y + side / 2, muted, TEXT_ALIGN_CENTER)
        end
        surface.SetDrawColor(41, 35, 29, 85)
        surface.DrawOutlinedRect(x, y, side, side)
        draw.SimpleText("SUBJECT / FRONT VIEW", f.small, x, h - s(16), muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    return picture
end

local function ActivePage(frame, page, data)
    local s, f = frame.Scale, frame.Fonts
    local crime, duty, appearance = data.crime, data.duty, data.appearance
    local function n(key) return math.Round(crime[key] or 0) end
    local function ia(key) return math.Round(duty[key] or 0) end
    local threat = n("kills") * 5 + n("damage") / 125 + n("doors") * 0.5
    local level = threat >= 140 and "EXTREME" or threat >= 60 and "HIGH" or threat >= 15 and "MODERATE" or "LOW"
    local misconduct = ia("excessive") * 3 + ia("friendlyKills") * 3 + ia("friendlyDamage") / 50 + ia("lost")
    local rating = misconduct >= 8 and "CORRUPT / SUSPENDED" or misconduct > 0 and "UNDER INVESTIGATION" or "CLEAN RECORD"

    local left = vgui.Create("DListLayout", page)
    left:SetPos(0, 0)
    left:SetWide(s(258))
    left.OnSizeChanged = function() page:InvalidateLayout() end
    PortraitCard(frame, left):Dock(TOP)

    Rule(left, s)
    Section(left, "MOST SIGHTED AT", Location(data.most), f, s)
    Section(left, "LAST SEEN", Location(data.last), f, s)
    local marks = {}
    for slot, style in SortedPairs(appearance.clothes or {}) do
        if isstring(slot) and isstring(style) then marks[#marks + 1] = string.NiceName(slot) .. " / " .. string.NiceName(style) end
    end
    for _, id in ipairs(appearance.attachments or {}) do
        local accessory = hg.Accessories and hg.Accessories[id]
        marks[#marks + 1] = accessory and accessory.name or string.NiceName(id)
    end
    Section(left, "DISTINGUISHING MARKS", #marks > 0 and table.concat(marks, "\n") or "UNRECORDED", f, s)

    local record = vgui.Create("DListLayout", page)
    record:SetPos(s(286), 0)
    record:SetWide(s(523))
    record.OnSizeChanged = function() page:InvalidateLayout() end
    Label(record, "CASE # " .. data.id, f.mono, muted, 0, s(4))
    Label(record, data.name, f.title, ink, 0, s(3))
    Label(record, data.status .. "    /    THREAT LEVEL " .. level, f.mono, red, 0, s(5))
    Rule(record, s)
    local weapon = data.favorite ~= "" and weapons.GetStored(data.favorite)
    local weaponName = weapon and weapon.PrintName or data.favorite
    if weaponName == "" then weaponName = "UNRECORDED" end
    Section(record, "HOMICIDE / ASSAULT", ("%d kills   /   %d damage"):format(n("kills"), n("damage")), f, s)
    Section(record, "WEAPONS VIOLATIONS", ("%s   /   %d shots"):format(weaponName, n("shots")), f, s)
    Section(record, "PROPERTY DAMAGE", ("%d doors   /   %d panes   /   %d objects"):format(n("doors"), n("glass"), n("objects")), f, s)
    Section(record, "LARCENY & MAYHEM",
        ("%d bodies searched   /   %d fractures   /   %d bleeding injuries"):format(n("searches"), n("fractures"), n("bleeding")), f, s)
    Section(record, "SUBSTANCE & PSYCH PROFILE",
        ("%d medical doses   /   %d psychotic episodes"):format(n("medicine"), n("psychosis")), f, s)
    Rule(record, s)
    Label(record, "INTERNAL AFFAIRS", f.title, ink, 0, s(4))
    Label(record, "MISCONDUCT ON DUTY   /   " .. rating, f.mono, red, 0, s(10))
    Section(record, "EXCESSIVE FORCE", ("%d unarmed civilians killed"):format(ia("excessive")), f, s)
    Section(record, "BLUE-ON-BLUE / FRIENDLY FIRE", ("%d kills   /   %d damage"):format(ia("friendlyKills"), ia("friendlyDamage")), f, s)
    Section(record, "LOST SERVICE WEAPON", ("%d weapons recovered by suspects"):format(ia("lost")), f, s)
    Section(record, "KILLED IN THE LINE OF DUTY", ("%d deaths   /   %d deployments"):format(ia("deaths"), ia("deployments")), f, s)
end

local function ArchivePage(frame, canvas, data)
    local s, f = frame.Scale, frame.Fonts
    local page = vgui.Create("DListLayout", canvas)
    page:SetWide(s(523))
    page.OnSizeChanged = function() canvas:InvalidateLayout() end
    PortraitCard(frame, canvas):SetPos(s(551), 0)
    local count = 0
    for i = 1, #reports do
        if bit.band(data.endings, bit.lshift(1, i - 1)) ~= 0 then count = count + 1 end
    end
    Label(page, "INCIDENT: MARKLAND HOSPITAL, STOCKHOLM (2005)", f.section, red, 0, s(8))
    Label(page, data.name, f.title, ink, 0, s(4))
    Label(page, count .. "/4 ENDINGS", f.mono, muted, 0, s(5))
    Rule(page, s)
    local aom = data.aom or {}
    Section(page, "LAST SEEN", ArchiveLocation(aom.last), f, s)
    Section(page, "MOST SIGHTED AT", ArchiveLocation(aom.most), f, s)
    Label(page, ("%d CAMPAIGN RUNS    /    %d ENEMIES ELIMINATED"):format(aom.runs or 0, aom.kills or 0),
        f.section, ink, 0, s(8))
    Rule(page, s)
    if data.appearance.david then
        Label(page, "MISSING — WHEREABOUTS UNKNOWN (SINCE 2005)", f.section, red, 0, s(12))
    end
    if count == 4 then
        local seal = vgui.Create("DPanel", page)
        seal:Dock(TOP)
        seal:SetTall(s(120))
        seal.Paint = function(_, w, h) Stamp(missing, w / 2, h / 2, s(242), 7) end
        Label(page, missingReport, f.body, ink, 0, s(12))
    elseif count == 0 then
        Label(page, "CASE OPEN / NO VERIFIED ENDING ON FILE", f.section, muted, 0, s(12))
    elseif count > 1 then
        Label(page, "CONFLICTING ARCHIVE RECORDS (2005)", f.section, red, 0, s(14))
    end
    for i, report in ipairs(reports) do
        local known = bit.band(data.endings, bit.lshift(1, i - 1)) ~= 0
        Section(page, "ENDING " .. i, known and report or "[UNDISCOVERED]", f, s)
    end
    if data.appearance.david then
        Rule(page, s)
        Section(page, "UNVERIFIED SIGHTING (2012)", sighting, f, s)
    end
end

local function MakePage(frame, index)
    local s = frame.Scale
    local paperColor = index == 1 and Color(242, 235, 218) or Color(238, 216, 173)
    local page = vgui.Create("DPanel", frame.PageSlot)
    page:SetSize(frame.PageSlot:GetSize())
    page.Paint = function(_, w, h)
        Texture(paper, paperColor, 0, 0, w, h)
        surface.SetDrawColor(247, 241, 220, 100)
        surface.DrawOutlinedRect(0, 0, w, h)
        Texture(gradient, Color(66, 54, 41, 45), 0, 0, s(19), h)
        surface.SetDrawColor(50, 42, 33, 100)
        surface.DrawRect(s(15), 0, 1, h)
    end

    local scroll = vgui.Create("DScrollPanel", page)
    page.Scroll = scroll
    scroll:Dock(FILL)
    scroll:DockMargin(s(32), s(25), s(19), s(20))
    local bar = scroll:GetVBar()
    bar:SetWide(s(9))
    bar.Paint = function(_, w, h) draw.RoundedBox(0, 0, 0, w, h, Color(65, 53, 42, 34)) end
    bar.btnGrip.Paint = function(_, w, h) draw.RoundedBox(0, 1, 0, w - 2, h, Color(79, 65, 53, 150)) end
    bar.btnUp.Paint = function() end
    bar.btnDown.Paint = function() end
    if index == 1 then
        ActivePage(frame, scroll:GetCanvas(), frame.Data)
    else
        ArchivePage(frame, scroll:GetCanvas(), frame.Data)
    end
    return page
end

local function Flip(frame, to)
    if not frame.Data or to == frame.PageIndex or frame.Flipping or frame.BurnTime then return end
    if to == 2 and not frame.ArchiveTab:IsVisible() then return end
    frame.Flipping = RealTime()
    frame.FlipTo = to
    frame.FlipDirection = to > frame.PageIndex and 1 or -1
    frame.Page:SetMouseInputEnabled(false)
    surface.PlaySound("physics/cardboard/cardboard_box_impact_soft2.wav")
end

local function SetPage(frame, index)
    if index == 2 and not frame.ArchiveTab:IsVisible() then index = 1 end
    if IsValid(frame.Page) then frame.Page:Remove() end
    frame.PageIndex = index
    frame.ActiveTab.Active = index == 1
    frame.ArchiveTab.Active = index == 2
    frame.Page = MakePage(frame, index)
end

local function ApplyRecord(frame, data, burned)
    local old = frame.Data
    local signature = util.TableToJSON(data.appearance)
    if frame.PortraitSignature ~= signature then
        frame.PortraitSignature = signature
        frame.Portrait = nil
        dossier.QueuePortrait(frame, data.appearance)
    end
    frame.Data = data
    frame.ArchiveTab:SetVisible(data.visited or data.appearance.david)
    frame.Burn:SetVisible(frame.Own)
    if burned then
        frame.BurnPending = nil
        frame.BurnTime = RealTime()
        frame.Flipping = nil
        if not old or frame.PageIndex ~= 1 then SetPage(frame, 1) end
        frame.Page:SetMouseInputEnabled(false)
        surface.PlaySound("ambient/fire/ignite.wav")
        return
    end
    if frame.BurnTime or frame.Flipping then return end
    local index = frame.ArchiveTab:IsVisible() and frame.PageIndex or 1
    local scroll = IsValid(frame.Page) and frame.Page.Scroll
    local offset = IsValid(scroll) and scroll:GetVBar():GetScroll() or 0
    SetPage(frame, index)
    if offset > 0 then
        local newScroll = frame.Page.Scroll
        timer.Simple(0, function()
            if IsValid(newScroll) then newScroll:GetVBar():SetScroll(offset) end
        end)
    end
end

local function PaintFolder(frame, w, h)
    local s, f = frame.Scale, frame.Fonts
    surface.SetDrawColor(7, 7, 7, 188)
    surface.DrawRect(0, 0, w, h)

    local sheet = frame.Shell
    local x, y = sheet:GetPos()
    local sw, sh = sheet:GetSize()
    surface.SetDrawColor(0, 0, 0, 160)
    surface.DrawRect(x + s(8), y + s(11), sw, sh)
    Texture(paper, Color(82, 77, 65), x, y, sw, sh)
    surface.SetDrawColor(218, 208, 185, 90)
    surface.DrawOutlinedRect(x, y, sw, sh)
    surface.DrawOutlinedRect(x + 2, y + 2, sw - 4, sh - 4)
    Texture(gradient, Color(21, 20, 17, 200), x, y, s(36), sh)

    draw.SimpleText("Z-CITY  /  CATATONIA", f.mono, x + s(34), y + s(22), white)
    draw.SimpleText("CRIMINAL CASE FILE", f.title, x + s(34), y + s(41), white)
    local data = frame.Data
    if data then
        draw.SimpleText("PREVIOUSLY DESTROYED FILES  /  " .. data.burned,
            f.small, x + s(35), y + sh - s(29), white)
    end
end

local function PaintCover(cover, w, h)
    local frame = cover.Folder
    local s, f = frame.Scale, frame.Fonts
    local remaining = 1 - math.Clamp((RealTime() - frame.Opened - 0.23) / 0.42, 0, 1)
    local width = w * (1 - math.cos(remaining * math.pi / 2))
    if width <= 0.5 then cover:SetVisible(false) return end
    local x, y = cover:LocalToScreen(0, 0)
    render.SetScissorRect(x, y, x + width, y + h, true)
    Texture(paper, Color(70, 65, 55), 0, 0, width, h)
    Texture(gradient, Color(35, 30, 25, 125), 0, 0, width, h)
    surface.SetDrawColor(206, 195, 176, 150)
    if width > s(30) then surface.DrawOutlinedRect(s(15), s(15), width - s(30), h - s(30)) end
    draw.SimpleText("CASE FOLDER", f.cover, width / 2, h / 2, white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    surface.SetDrawColor(234, 224, 202, 195)
    surface.DrawRect(width - 1, 0, 1, h)
    render.SetScissorRect(0, 0, 0, 0, false)
end

local function PaintBurn(frame, w, h)
    if not frame.BurnTime then return end
    local x, y = frame.PageSlot:GetPos()
    local ox, oy = frame.Shell:GetPos()
    x, y = x + ox, y + oy
    local pw, ph = frame.PageSlot:GetSize()
    local elapsed = RealTime() - frame.BurnTime
    local advance = math.Clamp(elapsed / 1.15, 0, 1)
    for i = 0, 35 do
        local width = pw / 36
        local jitter = math.sin(i * 3.17) * 0.045 + math.sin(i * 0.67) * 0.05
        local line = math.Clamp(ph * (advance * 1.25 - 0.10 + jitter), 0, ph)
        if line <= 0 then continue end
        surface.SetDrawColor(32, 27, 21, 255)
        surface.DrawRect(x + i * width, y + ph - line, width + 1, line)
        if line < ph then
            surface.SetDrawColor(225, 121 + i % 4 * 19, 62, 210)
            surface.DrawRect(x + i * width, y + ph - line, width + 1, math.min(4, line))
        end
    end
    if elapsed > 0.95 then
        Texture(graphite, Color(255, 255, 255, 255), x, y, pw, ph)
        local s = frame.Scale
        local alpha = math.Clamp((elapsed - 0.95) / 0.22, 0, 1) * 255
        draw.RoundedBox(1, x + (pw - s(258)) / 2, y + ph / 2 - s(57), s(258), s(114), Color(219, 201, 168, alpha))
        Stamp(destroyed, x + pw / 2, y + ph / 2, s(246), -4, alpha)
    end
end

local function Think(frame)
    local now = RealTime()
    local progress = math.Clamp((now - frame.Opened) / 0.34, 0, 1)
    local ease = 1 - (1 - progress) ^ 3
    local shell = frame.Shell
    shell:SetY((ScrH() - shell:GetTall()) / 2 + frame.Scale(100) * (1 - ease))

    if frame.Flipping then
        local phase = math.Clamp((now - frame.Flipping) / 0.34, 0, 1)
        if frame.FlipTo == 2 and not frame.ArchiveTab:IsVisible() then frame.FlipTo = 1 end
        if phase >= 0.5 and frame.PageIndex ~= frame.FlipTo then
            SetPage(frame, frame.FlipTo)
            frame.Page:SetMouseInputEnabled(false)
        end
        local slide = phase < 0.5 and -math.sin(phase * math.pi) or math.sin(phase * math.pi)
        frame.Page:SetX(frame.Scale(75) * slide * frame.FlipDirection)
        frame.Page:SetAlpha(255 * math.abs(math.cos(phase * math.pi)))
        if phase == 1 then
            frame.Page:SetMouseInputEnabled(true)
            frame.Flipping = nil
        end
    end
    if frame.BurnTime and now - frame.BurnTime > 2.45 then
        frame.BurnTime = nil
        SetPage(frame, 1)
    end
    if frame.BurnPending and now > frame.BurnPending then frame.BurnPending = nil end

    if now < frame.CheckAt then return end
    frame.CheckAt = now + 0.15
    local subject = frame.Subject
    if not IsValid(subject) then return end
    local version = SubjectVersion(subject)
    local saved = cache[frame.SubjectID]
    if saved and saved.expires > now and saved.version == version then return end
    if now < requestAt or now < frame.ResponseUntil then return end
    frame.RequestedVersion = version
    frame.ResponseUntil = now + 5
    requestAt = now + dossier.RequestDelay + 0.1
    net.Start(dossier.Network)
    net.WriteBool(false)
    net.WriteEntity(subject)
    net.SendToServer()
end

function dossier.IsOpen()
    return IsValid(folder)
end

function dossier.Close()
    if not IsValid(folder) then return false end
    if IsValid(folder.BurnConfirm) then folder.BurnConfirm:Remove() end
    folder:Remove()
    folder = nil
    return true
end

function dossier.Open(subject)
    if not IsValid(subject) then return end
    dossier.Close()
    CloseDermaMenus()
    if IsValid(MainMenu) then MainMenu:Remove() end
    MainMenu = nil
    if IsValid(scoreBoardMenu) then scoreBoardMenu:Remove() end
    scoreBoardMenu = nil
    gui.HideGameUI()

    local scale = math.min(ScrW() / 1000, ScrH() / 745, 1.35)
    local function s(value) return math.Round(scale * value) end
    local frame = vgui.Create("EditablePanel")
    folder = frame
    frame:SetSize(ScrW(), ScrH())
    frame:MakePopup()
    frame.Opened = RealTime()
    frame.Subject = subject
    frame.SubjectID = SubjectID(subject)
    frame.Own = subject == LocalPlayer()
    frame.Fonts = Fonts(scale)
    frame.Scale = s
    frame.ResponseUntil = 0
    frame.CheckAt = 0
    frame.PageIndex = 1
    frame.Paint = PaintFolder
    frame.PaintOver = PaintBurn
    frame.Think = Think
    frame.OnKeyCodePressed = function(self, key)
        if key == KEY_LEFT then Flip(self, 1) end
        if key == KEY_RIGHT then Flip(self, 2) end
    end

    local shell = vgui.Create("DPanel", frame)
    shell:SetSize(s(920), s(680))
    shell:Center()
    shell.Paint = function() end
    frame.Shell = shell
    local f = frame.Fonts
    local close = Button(shell, "CLOSE", f.mono, dossier.Close, MetalButton)
    close:SetPos(s(816), s(27))
    close:SetSize(s(78), s(28))

    local activeTab = Button(shell, "ACTIVE RECORD // " .. os.date("%d.%m.%Y"), f.mono, function() Flip(frame, 1) end, TabButton)
    activeTab:SetPos(s(34), s(77))
    activeTab:SetSize(s(232), s(31))
    activeTab.Active = true
    frame.ActiveTab = activeTab
    local archiveTab = Button(shell, "COLD CASE ARCHIVE // STOCKHOLM — 2005", f.mono, function() Flip(frame, 2) end, TabButton)
    archiveTab:SetPos(s(272), s(77))
    archiveTab:SetSize(s(335), s(31))
    archiveTab:SetVisible(false)
    frame.ArchiveTab = archiveTab

    local slot = vgui.Create("DPanel", shell)
    slot:SetPos(s(24), s(107))
    slot:SetSize(s(872), s(515))
    slot.Paint = function(_, w, h)
        Texture(paper, Color(215, 205, 184), 0, 0, w, h)
        if frame.Data then return end
        local text = "RETRIEVING CASE FILE"
        if not IsValid(frame.Subject) or (frame.ResponseUntil > 0 and RealTime() - frame.Opened > 6) then
            text = "CASE FILE UNAVAILABLE"
        end
        draw.SimpleText(text, f.section, w / 2, h / 2, ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
    frame.PageSlot = slot

    local binder = vgui.Create("DPanel", shell)
    binder:SetPos(s(15), s(107))
    binder:SetSize(s(41), s(515))
    binder:SetMouseInputEnabled(false)
    binder.Paint = function(_, w, h)
        for _, pos in ipairs({0.21, 0.79}) do
            local y = h * pos
            draw.RoundedBox(s(4), w - s(13), y - s(6), s(10), s(14), Color(66, 57, 48))
            draw.RoundedBox(s(2), 0, y - s(2), w - s(7), s(6), Color(51, 49, 42))
            surface.SetDrawColor(209, 203, 185, 255)
            surface.DrawRect(s(2), y - s(1), w - s(12), 1)
        end
    end

    local burn = Button(shell, "BURN DOSSIER", f.mono, function()
        if not frame.Data or frame.BurnPending or frame.BurnTime or IsValid(frame.BurnConfirm) then return end
        frame.BurnConfirm = Derma_Query("Destroy your Z-City criminal record? Internal Affairs and AoM progress will be kept.",
            "BURN DOSSIER", "BURN", function()
                if not IsValid(frame) then return end
                frame.BurnPending = RealTime() + 5
                net.Start(dossier.Network)
                net.WriteBool(true)
                net.SendToServer()
            end, "CANCEL")
    end, function(button, w, h)
        MetalButton(button, w, h)
        return button:IsHovered() and Color(255, 162, 140) or Color(231, 153, 137)
    end)
    burn:SetPos(s(740), s(634))
    burn:SetSize(s(154), s(32))
    burn:SetVisible(false)
    frame.Burn = burn

    local cover = vgui.Create("DPanel", shell)
    cover:SetPos(s(24), s(76))
    cover:SetSize(s(872), s(547))
    cover:SetMouseInputEnabled(false)
    cover.Folder = frame
    cover.Paint = PaintCover
    surface.PlaySound("physics/cardboard/cardboard_box_impact_soft1.wav")
    timer.Simple(0.23, function()
        if IsValid(frame) then surface.PlaySound("physics/cardboard/cardboard_box_impact_soft2.wav") end
    end)

    local saved = cache[frame.SubjectID]
    if not frame.Own and saved and saved.expires > RealTime() and saved.version == SubjectVersion(subject) then
        ApplyRecord(frame, saved.data)
    elseif frame.Own then
        cache[frame.SubjectID] = nil
    end
end

net.Receive(dossier.Network, function()
    local burned = net.ReadBool()
    local length = net.ReadUInt(13)
    if length <= 0 or length > 4096 then return end
    local json = util.Decompress(net.ReadData(length), 32768)
    local data = json and util.JSONToTable(json)
    if not data or not data.id then return end
    local viewing = IsValid(folder) and folder.SubjectID == data.id
    local version = viewing and (burned and SubjectVersion(LocalPlayer()) or folder.RequestedVersion)
    cache[data.id] = {data = data, expires = RealTime() + dossier.CacheTime, version = version}
    if not viewing then return end
    folder.ResponseUntil = 0
    ApplyRecord(folder, data, burned)
end)

hook.Add("OnScreenSizeChanged", "CatatoniaDossierResize", function()
    if IsValid(folder) and IsValid(folder.Subject) then dossier.Open(folder.Subject) end
end)
