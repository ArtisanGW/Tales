-- A round button on the minimap's edge, in the minimap buttons' usual look:
-- a click opens or closes the browse window (as /qser does); drag it around
-- the edge, where it stays. Built by hand (no minimap-button library); the
-- AddOns compartment (## AddonCompartmentFunc) opens the window too. The
-- Options page's "Minimap button" shows or hides it (Settings.lua).
local _, addon = ...
local MinimapButton = {
    SIZE = 31,
    DEFAULT_ANGLE = 210,   -- degrees around the minimap, 0 = right, counterclockwise
}
addon.MinimapButton = MinimapButton

local button

local function place(angle)
    local radians = math.rad(angle)
    local radius = Minimap:GetWidth() / 2 + 10
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(radians) * radius, math.sin(radians) * radius)
end

-- The cursor's angle around the minimap's center, in degrees.
local function cursorAngle()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local centerX, centerY = Minimap:GetCenter()
    return math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)) % 360
end

local function build()
    button = CreateFrame("Button", "QuestSeriesMinimapButton", Minimap)
    button:SetSize(MinimapButton.SIZE, MinimapButton.SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -5)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Book_07")
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -6)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function() addon.Window.Toggle() end)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function() place(cursorAngle()) end)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        QuestSeriesDB.minimapAngle = cursorAngle()
        place(QuestSeriesDB.minimapAngle)
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Quest Series")
        GameTooltip:AddLine("Click to open or close.\n\nDrag to move it around the minimap.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Shows or hides the button, as the Options page says.
function MinimapButton.Refresh()
    local shown = addon.Settings.Get().showMinimapButton
    if shown and not button then build() end
    if not button then return end
    place(tonumber(QuestSeriesDB.minimapAngle) or MinimapButton.DEFAULT_ANGLE)
    button:SetShown(shown)
end
