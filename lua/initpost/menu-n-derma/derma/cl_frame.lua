--

----
local PANEL = {}
local background = hg.VGUI.BackgroundColor
local border = Color(255, 255, 255, 180)

function PANEL:Init()
    self.Itensens = {}
    self:SetAlpha( 0 )
    self:SetTitle( "" )

    self.DrawBorder = true

    self.ColorBG = Color(background:Unpack())
    self.ColorBR = Color(border:Unpack())
    self.BlurStrengh = 2

    timer.Simple(0,function()
        if IsValid(self) and self.First then
            self:First()
        end
    end)
end

function PANEL:Paint(w,h)
    hg.DrawBlur(self, self.BlurStrengh)
    surface.SetDrawColor(self.ColorBG)
    surface.DrawRect(0, 0, w, h)

    if self.DrawBorder then
        if self.ColorBR.r == self.ColorBR.g and self.ColorBR.g == self.ColorBR.b then
            hg.VGUI.DrawWONFrame(0, 0, w, h, self.ColorBR.a)
        else
            surface.SetDrawColor(self.ColorBR)
            surface.DrawOutlinedRect(0, 0, w, h)
        end
    end
end

function PANEL:SetBorder( bDraw )
    self.DrawBorder = bDraw
end

function PANEL:SetColorBG( cColor )
    self.ColorBG = cColor
end

function PANEL:SetColorBR( cColor )
    self.ColorBR = cColor
end

function PANEL:SetBlurStrengh( floatVal )
    self.BlurStrengh = floatVal
end

function PANEL:First( ply )
    self:SetY(self:GetY() + self:GetTall())
    self:MoveTo(self:GetX(), self:GetY() - self:GetTall(), 0.4, 0, 0.2, function() end)
    self:AlphaTo( 255, 0.2, 0.1, nil )

    if self.PostInit then
        self:PostInit()
    end
end

function PANEL:Close()
    if self.Closing then return end
    self.Closing = true
    self:MoveTo(self:GetX(), ScrH() / 2 + self:GetTall(), 5, 0, 0.3, function()
    end)
    self:AlphaTo( 0, 0.2, 0, function() 
        if self.OnClose then self:OnClose() end 
        self:Remove() 
    end)
    self:SetKeyboardInputEnabled(false)
    self:SetMouseInputEnabled(false)
end

vgui.Register( "ZFrame", PANEL, "DFrame")

