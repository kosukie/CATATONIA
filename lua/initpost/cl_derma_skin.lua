--\\
hg.VGUI = hg.VGUI or {}
hg.VGUI.MainColor = Color(155, 155, 155)
hg.VGUI.SecondaryColor = Color(110, 110, 110,240)
hg.VGUI.BackgroundColor = Color(7, 7, 7, 225)
hg.VGUI.MainSkin = "ZCity"

function hg.VGUI.DrawWONFrame(x, y, width, height, alpha, distressed)
	if width < 5 or height < 5 then return end
	alpha = alpha or 155
	surface.SetDrawColor(255, 255, 255, alpha * 0.25)
	surface.DrawOutlinedRect(x + 1, y + 1, width - 2, height - 2)
	surface.SetDrawColor(255, 255, 255, alpha * 0.12)
	surface.DrawOutlinedRect(x + 2, y + 2, width - 4, height - 4)
	surface.SetDrawColor(255, 255, 255, alpha)
	surface.DrawOutlinedRect(x, y, width, height)

	local selector = hg.WeaponSelector
	if distressed and selector and selector.DrawGrungeFrame and width > 12 and height > 12 then
		selector.DrawGrungeFrame(x + 3, y + 3, width - 6, height - 6, 1, alpha * 0.42)
	end
end

function hg.VGUI.PaintWONPanel(width, height, highlighted, distressed)
	local shade = highlighted and 32 or 8
	surface.SetDrawColor(shade, shade, shade, 220)
	surface.DrawRect(0, 0, width, height)
	hg.VGUI.DrawWONFrame(0, 0, width, height, highlighted and 210 or 120, distressed)
end

function hg.GetMainSkin()
	return hg.VGUI.MainSkin
end
--//

hook.Add("ForceDermaSkin", "ZCity", function()
	return "ZCity" --; This will paint all Derma objects to new skin
end)

--; Adapted from Helix

-- HG.DrawBlur находится в cl_pointshop.lua... простите за такое ГОВНО но это нужно чтобы оно везде грузилось нормально.

--local hg_coolvetica = ConVarExists("hg_coolvetica") and GetConVar("hg_coolvetica") or CreateClientConVar("hg_coolvetica", "0", true, false, "changes every text to coolvetica because its good", 0, 1)
local hg_font = ConVarExists("hg_font") and GetConVar("hg_font") or CreateClientConVar("hg_font", "Bahnschrift", true, false, "change every text font to selected because ui customization is cool")
local font = function() -- hg_coolvetica:GetBool() and "Coolvetica" or "Bahnschrift"
    local usefont = "Bahnschrift"

    if hg_font:GetString() != "" then
        usefont = hg_font:GetString()
    end

    return usefont
end

surface.CreateFont("ZCity_VerySuperTiny", {
	font = font(),
	size = ScreenScale(5),
	weight = 200
})

surface.CreateFont("ZCity_SuperTiny", {
	font = font(),
	size = ScreenScale(6),
	weight = 200
})

surface.CreateFont("ZCity_Fixed_SuperTiny", {
	font = font(),
	size = 18,
	weight = 200
})

surface.CreateFont("ZCity_Tiny", {
	font = font(),
	size = ScreenScale(8),
	weight = 200
})

surface.CreateFont("ZCity_Fixed_Tiny", {
	font = font(),
	size = 25,
	weight = 200
})

surface.CreateFont("ZCity_Small", {
	font = font(),
	size = ScreenScale(15),
	weight = 200
})

surface.CreateFont("ZCity_Medium", {
	font = font(),
	size = ScreenScale(25),
	weight = 200
})

surface.CreateFont("ZCity_Fixed_Medium", {
	font = font(),
	size = 55,
	weight = 200
})

surface.CreateFont("ZCity_Big", {
	font = font(),
	size = ScreenScale(35),
	weight = 200
})

surface.CreateFont("ZCity_Fixed_Big", {
	font = font(),
	size = 300,
	weight = 200
})

surface.CreateFont("ZCity_Fixed_Medium_Light", {
	font = font(),
	size = 25,
	weight = 200
})

surface.CreateFont("ZCity_Fixed_Medium_Light_Blur", {
	font = font(),
	size = 25,
	weight = 200,
	blursize = 4
})

surface.CreateFont("ZCity_Fixed_Icons_Small", {
	font = "fontello",
	size = 22,
	weight = 500
})
--//

local gradient = surface.GetTextureID("vgui/gradient-d")
local gradientUp = surface.GetTextureID("vgui/gradient-u")
local gradientLeft = surface.GetTextureID("vgui/gradient-l")
-- local gradientRadial = Material("helix/gui/radial-gradient.png")
local defaultBackgroundColor = Color(30, 30, 30, 200)

local SKIN = {}
derma.DefineSkin("ZCity", "ZCity skin.", SKIN)

SKIN.fontCategory = "ZCity_Fixed_Medium_Light"
SKIN.fontCategoryBlur = "ZCity_Fixed_Medium_Light_Blur"
SKIN.fontSegmentedProgress = "ZCity_Fixed_Medium_Light"

SKIN.Colours = table.Copy(derma.SkinList.Default.Colours)

SKIN.Colours.Info = Color(200, 200, 200)
SKIN.Colours.Success = Color(185, 185, 185)
SKIN.Colours.Error = Color(255, 100, 100)
SKIN.Colours.Warning = Color(235, 235, 235)
SKIN.Colours.MenuLabel = color_white
SKIN.Colours.DarkerBackground = Color(0, 0, 0, 77)

SKIN.Colours.Outline = Color(110, 110, 110, 255)
SKIN.Colours.Background = Color(0, 0, 0, 205)

SKIN.Colours.SegmentedProgress = {}
SKIN.Colours.SegmentedProgress.Bar = Color(185, 185, 185)
SKIN.Colours.SegmentedProgress.Text = color_white

SKIN.Colours.Area = {}

SKIN.Colours.Window.TitleActive = color_white
SKIN.Colours.Window.TitleInactive = color_white

SKIN.Colours.Button.Normal = color_white
SKIN.Colours.Button.Hover = color_white
SKIN.Colours.Button.Down = Color(180, 180, 180)
SKIN.Colours.Button.Disabled = Color(115, 115, 115)

SKIN.Colours.Label.Default = color_white

SKIN.colTextEntryTextCursor = color_white
SKIN.colNumSliderNotch = Color(135, 135, 135)
SKIN.listview_selected = Color(85, 85, 85)
SKIN.combobox_selected = SKIN.listview_selected

function SKIN:PaintCheckBox(panel, w, h)
	local enabled = panel:IsEnabled()
	local fill = enabled and (panel:IsHovered() and 52 or 30) or 20
	local border = enabled and 125 or 65
	surface.SetDrawColor(fill, fill, fill)
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(border, border, border)
	surface.DrawOutlinedRect(0, 0, w, h)

	if panel:GetChecked() then
		local mark = enabled and 245 or 115
		surface.SetDrawColor(mark, mark, mark)
		surface.DrawLine(w * 0.22, h * 0.52, w * 0.43, h * 0.73)
		surface.DrawLine(w * 0.43, h * 0.73, w * 0.78, h * 0.28)
	end
end

function SKIN:PaintSliderKnob(panel, w, h)
	local shade = 155
	if not panel:IsEnabled() then
		shade = 75
	elseif panel.Depressed or panel:IsHovered() then
		shade = 245
	end

	draw.RoundedBox(2, 2, 2, w - 4, h - 4, Color(shade, shade, shade))
end

function SKIN.tex.Menu_Strip(x, y, width, height, color)
	surface.SetDrawColor(0, 0, 0, 200)
	surface.DrawRect(x, y, width, height)

	surface.SetDrawColor(ColorAlpha(color or hg.VGUI.MainColor, 175))
	surface.SetTexture(gradient)
	surface.DrawTexturedRect(x, y, width, height)

	surface.SetTextColor(color_white)
end

function SKIN:PaintFrame(panel)
	if (!panel.bNoBackgroundBlur) then
		hg.DrawBlur(panel, 10)
	end

	hg.VGUI.PaintWONPanel(panel:GetWide(), panel:GetTall())

	if (panel:GetTitle() != "" or panel.btnClose:IsVisible()) then
		surface.SetDrawColor(255, 255, 255, 55)
		surface.DrawRect(1, 24, panel:GetWide() - 2, 1)

		if (panel.bHighlighted) then
			self:DrawImportantBackground(0, 0, panel:GetWide(), 24, ColorAlpha(color_white, 22))
		end
	end

end

function SKIN:PaintBaseFrame(panel, width, height)
	if (!panel.bNoBackgroundBlur) then
		hg.DrawBlur(panel, 10)
	end

	hg.VGUI.PaintWONPanel(width, height)
end

function SKIN:DrawImportantBackground(x, y, width, height, color)
	color = color or defaultBackgroundColor

	surface.SetTexture(gradientLeft)
	surface.SetDrawColor(color)
	surface.DrawTexturedRect(x, y, width, height)
end

function SKIN:PaintPanel(panel)
	if(panel.m_bBackground)then
		if(!panel.NoBlur)then
			hg.DrawBlur(panel, 2, 0.2, 200)
		end
		
		local width, height = panel:GetSize()
		
		if (panel.m_bgColor) then
			surface.SetDrawColor(panel.m_bgColor)
		else
			surface.SetDrawColor(self.Colours.Background)
		end
		
		surface.DrawRect(0, 0, width, height)
		
		if(panel.PostPaintPanel)then
			panel:PostPaintPanel(width, height)
		end
		
		hg.VGUI.DrawWONFrame(0, 0, width, height, 92)
	end
end

function SKIN:PaintMenuBackground(panel, width, height, alphaFraction)
	alphaFraction = alphaFraction or 1

	surface.SetDrawColor(ColorAlpha(color_black, alphaFraction * 255))
	surface.SetTexture(gradient)
	surface.DrawTexturedRect(0, 0, width, height)

	hg.DrawBlur(panel, alphaFraction * 15, nil, 200)
end

function SKIN:PaintPlaceholderPanel(panel, width, height, barWidth, padding)
	local size = math.max(width, height)
	barWidth = barWidth or size * 0.05

	local segments = size / barWidth

	for i = 1, segments do
		surface.SetTexture(-1)
		surface.SetDrawColor(0, 0, 0, 88)
		surface.DrawTexturedRectRotated(i * barWidth, i * barWidth, barWidth, size * 2, -45)
	end
end

function SKIN:PaintCategoryPanel(panel, text, color)
	text = text or ""
	color = color or hg.VGUI.MainColor

	surface.SetFont(self.fontCategoryBlur)

	local textHeight = select(2, surface.GetTextSize(text)) + 6
	local width, height = panel:GetSize()

	surface.SetDrawColor(0, 0, 0, 100)
	surface.DrawRect(0, textHeight, width, height - textHeight)

	self:DrawImportantBackground(0, 0, width, textHeight, color)

	surface.SetTextColor(color_black)
	surface.SetTextPos(4, 4)
	surface.DrawText(text)

	surface.SetFont(self.fontCategory)
	surface.SetTextColor(color_white)
	surface.SetTextPos(4, 4)
	surface.DrawText(text)

	surface.SetDrawColor(color)
	surface.DrawOutlinedRect(0, 0, width, height)

	return 1, textHeight, 1, 1
end

function SKIN:PaintButton(panel)
	if not panel.m_bBackground then return end
	local w, h = panel:GetWide(), panel:GetTall()
	if panel:GetDisabled() then
		hg.VGUI.DrawWONFrame(0, 0, w, h, 48)
		return
	end

	hg.VGUI.PaintWONPanel(w, h, panel.Depressed or panel.Hovered)
end

local countWarning = Color(145, 145, 145)
local textSelection = Color(95, 95, 95)

function SKIN:PaintTextEntry( panel, w, h )
	if ( panel.m_bBackground ) then
		if ( panel:GetDisabled() ) then
			surface.SetDrawColor(30, 30, 30, 100)
		elseif ( panel:HasFocus() ) then
			surface.SetDrawColor(150, 150, 150, 100)
		else
			surface.SetDrawColor(130, 130, 130, 100)
		end
		
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(0, 0, 0, 150)
		surface.DrawOutlinedRect(0, 0, w, h)
	end

	if(panel.CharactersMin)then
		panel.TextEntryConditionsMet = panel.TextEntryConditionsMet or function(self, amt)
			amt = amt or utf8.len(self:GetValue())
			local met = true

			if(self.CharactersMin and self.CharactersMin > amt)then
				met = false
			end
			
			if(self.CharactersMax and self.CharactersMax < amt)then
				met = false
			end
			
			return met
		end
	
		local add_text = ""
		
		if(panel.CharactersMax)then
			add_text = " → " .. panel.CharactersMax
		end
		
		local amt = utf8.len(panel:GetValue())
		local color = color_white
		
		if(!panel:TextEntryConditionsMet(amt))then
			color = countWarning
		end
		
		draw.DrawText(amt .. "/" .. panel.CharactersMin .. add_text, "ZCity_Tiny", w * 1.0, h * 0, color, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	if ( panel.GetPlaceholderText && panel.GetPlaceholderColor && panel:GetPlaceholderText() && panel:GetPlaceholderText():Trim() != "" && panel:GetPlaceholderColor() && ( !panel:GetText() || panel:GetText() == "" ) ) then
		local oldText = panel:GetText()

		local str = panel:GetPlaceholderText()
		if ( str:StartsWith( "#" ) ) then str = str:sub( 2 ) end
		str = language.GetPhrase( str )

		panel:SetText( str )
		panel:DrawTextEntryText( panel:GetPlaceholderColor(), textSelection, panel:GetCursorColor() )
		panel:SetText( oldText )

		return
	end

	panel:DrawTextEntryText( panel:GetTextColor(), textSelection, panel:GetCursorColor() )
end

function SKIN:PaintEntityInfoBackground(panel, width, height)
	hg.DrawBlur(panel, 1)

	surface.SetDrawColor(self.Colours.DarkerBackground)
	surface.DrawRect(0, 0, width, height)
end

function SKIN:PaintTooltipBackground(panel, width, height)
	hg.DrawBlur(panel, 1)

	surface.SetDrawColor(self.Colours.DarkerBackground)
	surface.DrawRect(0, 0, width, height)
end

-- function SKIN:PaintTooltipMinimalBackground(panel, width, height)
	-- surface.SetDrawColor(0, 0, 0, 150 * panel.fraction)
	-- surface.SetMaterial(gradientRadial)
	-- surface.DrawTexturedRect(0, 0, width, height)
-- end

function SKIN:PaintSegmentedProgressBackground(panel, width, height)
end

function SKIN:PaintSegmentedProgress(panel, width, height)
	local font = panel:GetFont() or self.fontSegmentedProgress
	local textColor = panel:GetTextColor() or self.Colours.SegmentedProgress.Text
	local barColor = panel:GetBarColor() or self.Colours.SegmentedProgress.Bar
	local segments = panel:GetSegments()
	local segmentHalfWidth = width / #segments * 0.5

	surface.SetDrawColor(barColor)
	surface.DrawRect(0, 0, panel:GetFraction() * width, height)

	for i = 1, #segments do
		local text = segments[i]
		local x = (i - 1) / #segments * width + segmentHalfWidth
		local y = height * 0.5

		draw.SimpleText(text, font, x, y, textColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

function SKIN:PaintCharacterCreateBackground(panel, width, height)
	surface.SetDrawColor(40, 40, 40, 255)
	surface.SetTexture(gradient)
	surface.DrawTexturedRect(0, 0, width, height)
end

function SKIN:PaintCharacterLoadBackground(panel, width, height)
	surface.SetDrawColor(40, 40, 40, panel:GetBackgroundFraction() * 255)
	surface.SetTexture(gradient)
	surface.DrawTexturedRect(0, 0, width, height)
end

function SKIN:PaintCharacterTransitionOverlay(panel, x, y, width, height, color)
	color = color or hg.VGUI.MainColor

	surface.SetDrawColor(color)
	surface.DrawRect(x, y, width, height)
end

function SKIN:PaintAreaEntry(panel, width, height)
	local color = ColorAlpha(panel:GetBackgroundColor() or self.Colours.Area.Background, panel:GetBackgroundAlpha())

	self:DrawImportantBackground(0, 0, width, height, color)
end

function SKIN:PaintListRow(panel, width, height)
	surface.SetDrawColor(0, 0, 0, 150)
	surface.DrawRect(0, 0, width, height)
end

function SKIN:PaintSettingsRowBackground(panel, width, height)
	local index = panel:GetBackgroundIndex()
	local bReset = panel:GetShowReset()

	if (index == 0) then
		surface.SetDrawColor(30, 30, 30, 45)
		surface.DrawRect(0, 0, width, height)
	end

	if (bReset) then
		surface.SetDrawColor(self.Colours.Warning)
		surface.DrawRect(0, 0, 2, height)
	end
end

function SKIN:PaintVScrollBar(panel, width, height)
end

function SKIN:PaintScrollBarGrip(panel, width, height)
	local parent = panel:GetParent()
	local upButtonHeight = parent.btnUp:GetTall()
	local downButtonHeight = parent.btnDown:GetTall()

	DisableClipping(true)
		if is3d2d then 
			surface.SetDrawColor(255, 255, 255, 200)
		else
			surface.SetDrawColor(30, 30, 30, 200)
		end
		surface.DrawRect(4, -upButtonHeight, width - 8, height + upButtonHeight + downButtonHeight)
	DisableClipping(false)
end

function SKIN:PaintButtonUp(panel, width, height)
end

function SKIN:PaintButtonDown(panel, width, height)
end

function SKIN:PaintComboBox(panel, width, height)
	if(panel.DrawAsPanel)then
		self:PaintPanel(panel)
	end
end

function SKIN:PaintComboDownArrow(panel, width, height)
	surface.SetFont("ZCity_Fixed_Icons_Small")

	local textWidth, textHeight = surface.GetTextSize("r")
	local alpha = (panel.ComboBox:IsMenuOpen() or panel.ComboBox.Hovered) and 200 or 100

	surface.SetTextColor(ColorAlpha(hg.VGUI.MainColor, alpha))
	surface.SetTextPos(width * 0.5 - textWidth * 0.5, height * 0.5 - textHeight * 0.5)
	surface.DrawText("r")
end

function SKIN:PaintPropertySheet( panel, width, height )

	-- TODO: Tabs at bottom, left, right

	local ActiveTab = panel:GetActiveTab()
	local Offset = 0
	if ( ActiveTab ) then Offset = ActiveTab:GetTall() - 8 end

	--self.tex.Tab_Control( 0, Offset, w, h-Offset )

	hg.DrawBlur(panel)

	surface.SetDrawColor(30, 30, 30, 150)
	surface.DrawRect(0, 0, width, height)

	surface.SetDrawColor(120, 120, 120, 150)
	surface.DrawOutlinedRect(0, 0, width, height)
end

function SKIN:PaintTab( panel, w, h )

	if ( panel:IsActive() ) then
		return self:PaintActiveTab( panel, w, h )
	end

	--self.tex.TabT_Inactive( 0, 0, w, h )
end

function SKIN:PaintActiveTab( panel, w, h )

	surface.SetDrawColor(30, 30, 30, 150)
	surface.DrawRect(0, 0, w, h*0.8)
	surface.SetDrawColor(120, 120, 120, 150)
	surface.DrawOutlinedRect(0, 0, w, h*0.8,1)

end

function SKIN:PaintMenu(panel, width, height)
	hg.DrawBlur(panel)
	hg.VGUI.PaintWONPanel(width, height)
end

function SKIN:PaintMenuOption(panel, width, height)
	if (panel.m_bBackground and (panel.Hovered or panel.Highlight)) then
		hg.VGUI.PaintWONPanel(width, height, true)
	end
end

function SKIN:PaintChatboxTabButton(panel, width, height)
	if (panel:GetActive()) then
		surface.SetDrawColor(hg.VGUI.MainColor)
		surface.DrawRect(0, 0, width, height)
	else
		surface.SetDrawColor(0, 0, 0, 100)
		surface.DrawRect(0, 0, width, height)

		if (panel:GetUnread()) then
			surface.SetDrawColor(ColorAlpha(self.Colours.Warning, Lerp(panel.unreadAlpha, 0, 100)))
			surface.SetTexture(gradient)
			surface.DrawTexturedRect(0, 0, width, height - 1)
		end
	end

	-- border
	surface.SetDrawColor(color_black)
	surface.DrawRect(width - 1, 0, 1, height) -- right
end

function SKIN:PaintChatboxTabs(panel, width, height, alpha)
	surface.SetDrawColor(0, 0, 0, 33)
	surface.DrawRect(0, 0, width, height)

	surface.SetDrawColor(0, 0, 0, 100)
	surface.SetTexture(gradient)
	surface.DrawTexturedRect(0, height * 0.5, width, height * 0.5)

	local tab = panel:GetActiveTab()

	if (tab) then
		local button = tab:GetButton()
		local x, _ = button:GetPos()

		-- outline
		surface.SetDrawColor(0, 0, 0, 200)
		surface.DrawRect(0, height - 1, x, 1) -- left
		surface.DrawRect(x + button:GetWide(), height - 1, width - x - button:GetWide(), 1) -- right
	end
end

function SKIN:PaintChatboxBackground(panel, width, height)
	hg.DrawBlur(panel, 10)

	if (panel:GetActive()) then
		surface.SetDrawColor(ColorAlpha(hg.VGUI.MainColor, 120))
		surface.SetTexture(gradientUp)
		surface.DrawTexturedRect(0, panel.tabs.buttons:GetTall(), width, height * 0.25)
	end

	surface.SetDrawColor(color_black)
	surface.DrawOutlinedRect(0, 0, width, height)
end

function SKIN:PaintChatboxEntry(panel, width, height)
	surface.SetDrawColor(0, 0, 0, 66)
	surface.DrawRect(0, 0, width, height)

	panel:DrawTextEntryText(color_white, hg.VGUI.MainColor, color_white)

	surface.SetDrawColor(color_black)
	surface.DrawOutlinedRect(0, 0, width, height)
end

function SKIN:DrawChatboxPreviewBox(x, y, text, color)
	color = color or hg.VGUI.MainColor

	local textWidth, textHeight = surface.GetTextSize(text)
	local width, height = textWidth + 8, textHeight + 8

	-- background
	surface.SetDrawColor(color)
	surface.DrawRect(x, y, width, height)

	-- text
	surface.SetTextColor(color_white)
	surface.SetTextPos(x + width * 0.5 - textWidth * 0.5, y + height * 0.5 - textHeight * 0.5)
	surface.DrawText(text)

	-- outline
	surface.SetDrawColor(color.r * 0.5, color.g * 0.5, color.b * 0.5, 255)
	surface.DrawOutlinedRect(x, y, width, height)

	return width
end

function SKIN:DrawChatboxPrefixBox(panel, width, height)
	local color = panel:GetBackgroundColor()

	-- background
	surface.SetDrawColor(color)
	surface.DrawRect(0, 0, width, height)

	-- outline
	surface.SetDrawColor(color.r * 0.5, color.g * 0.5, color.b * 0.5, 255)
	surface.DrawOutlinedRect(0, 0, width, height)
end


function SKIN:PaintChatboxAutocompleteEntry(panel, width, height)
	-- selected background
	if (panel.highlightAlpha > 0) then
		self:DrawImportantBackground(0, 0, width, height, ColorAlpha(hg.VGUI.MainColor, panel.highlightAlpha * 66))
	end

	-- lower border
	surface.SetDrawColor(200, 200, 200, 33)
	surface.DrawRect(0, height - 1, width, 1)
end

function SKIN:PaintWindowMinimizeButton(panel, width, height)
end

function SKIN:PaintWindowMaximizeButton(panel, width, height)
end

function SKIN:PaintInfoBar(panel, width, height, color)
	-- bar
	surface.SetDrawColor(color.r, color.g, color.b, 250)
	surface.DrawRect(0, 0, width, height)

	-- gradient overlay
	surface.SetDrawColor(230, 230, 230, 8)
	surface.SetTexture(gradientUp)
	surface.DrawTexturedRect(0, 0, width, height)
end

function SKIN:PaintInfoBarBackground(panel, width, height)
	surface.SetDrawColor(230, 230, 230, 15)
	surface.DrawRect(0, 0, width, height)
	surface.DrawOutlinedRect(0, 0, width, height)

	panel.bar:PaintManual()

	DisableClipping(true)
		panel.label:PaintManual()
	DisableClipping(false)
end

function SKIN:PaintInventorySlot(panel, width, height)
	surface.SetDrawColor(35, 35, 35, 85)
	surface.DrawRect(1, 1, width - 2, height - 2)

	surface.SetDrawColor(0, 0, 0, 250)
	surface.DrawOutlinedRect(1, 1, width - 2, height - 2)
end

function SKIN:PaintDeathScreenBackground(panel, width, height, progress)
	surface.SetDrawColor(0, 0, 0, (progress / 0.3) * 255)
	surface.DrawRect(0, 0, width, height)
end

derma.RefreshSkins()
