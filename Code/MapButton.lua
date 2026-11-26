-- A square button docked outside the map window's top-right corner, beside
-- the quest log's Quests count: a click opens or closes the browse window, as
-- /qser does. In the action buttons' look.
-- It is a child of the quest log (QuestMapFrame), so it shows and hides with
-- it, and the game's controller navigation finds it: with the quest log
-- focused, the D-pad only moves among the quest log's own descendants (the
-- map marks the log as its "Quest" sub-section, Blizzard_WorldMap.lua). D-pad
-- right from the top of the log reaches it; A clicks it. The game reads and
-- clicks it through its own taint barriers (securecallfunction), and nothing
-- of the game's is changed.
local _, addon = ...
local MapButton = {
    SIZE = 36,
}
addon.MapButton = MapButton

function MapButton.Build()
    if not (WorldMapFrame and QuestMapFrame) or QuestMapFrame:IsForbidden() then return end
    local button = CreateFrame("Button", "QuestSeriesMapButton", QuestMapFrame)
    button:SetSize(MapButton.SIZE, MapButton.SIZE)
    button:SetClampedToScreen(true)
    button:SetPoint("TOPLEFT", WorldMapFrame, "TOPRIGHT", 4, 0)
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
