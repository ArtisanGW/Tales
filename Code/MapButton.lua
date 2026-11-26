-- A square button docked outside the map window's bottom-right corner, under
-- the quest log (beside the map when the log is closed): a click opens or
-- closes the browse window, as /qser does. In the action buttons' look.
-- It belongs to UIParent, not the map: the map draws into a frame buffer that
-- can cut off what sticks out of it, and the button stays out of the game's
-- controller navigation, which taints when addon frames join it. So the D-pad
-- doesn't reach it; the mouse, the touch screen and the minimap button do.
-- A post-hook on the map's OnShow/OnHide (HookScript) shows and hides it.
local _, addon = ...
local MapButton = {
    SIZE = 36,
}
addon.MapButton = MapButton

local button

local function build()
    button = CreateFrame("Button", "QuestSeriesMapButton", UIParent)
    button:SetSize(MapButton.SIZE, MapButton.SIZE)
    button:SetFrameStrata("HIGH")
    button:SetClampedToScreen(true)
    button:SetPoint("BOTTOMLEFT", WorldMapFrame, "BOTTOMRIGHT", 4, 0)
    button:Hide()
    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Book_07")
    icon:SetAllPoints()
    button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
    local border = button:GetNormalTexture()
    border:ClearAllPoints()
    border:SetPoint("CENTER")
    border:SetSize(MapButton.SIZE * 64 / 36, MapButton.SIZE * 64 / 36)
    button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    button:SetScript("OnClick", function() addon.Window.Toggle() end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Quest Series")
        GameTooltip:AddLine("Click to open or close.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function MapButton.Hook()
    if not WorldMapFrame or WorldMapFrame:IsForbidden() then return end
    build()
    WorldMapFrame:HookScript("OnShow", function() button:Show() end)
    WorldMapFrame:HookScript("OnHide", function() button:Hide() end)
    button:SetShown(WorldMapFrame:IsShown())
end
