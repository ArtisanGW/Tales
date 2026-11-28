-- A square button docked outside the map window's top-right corner, beside
-- the quest log's Quests count: a click opens or closes the browse window, as
-- /tales does. In the action buttons' look.
-- It is a child of the quest log (QuestMapFrame), so it shows and hides with
-- it, and the game's controller navigation finds it: with the quest log
-- focused, the D-pad only moves among the quest log's own descendants (the
-- map marks the log as its "Quest" sub-section, Blizzard_WorldMap.lua). D-pad
-- right from any quest reaches it; A clicks it. The game reads and clicks it
-- through its own taint barriers (securecallfunction), and nothing of the
-- game's is changed.
-- When the quest log takes the D-pad, the cursor starts on the focused quest
-- (C_SuperTrack), else the top quest. Both use the calls the game lets addons
-- make out of combat (SetTargetButtonForFrame, jump overrides); in combat the
-- D-pad is left as the game sets it.
local _, addon = ...
local MapButton = {
    SIZE = 36,
    TOP_PADDING = 10,
}
addon.MapButton = MapButton

local button
local questButtonsWithJump = setmetatable({}, { __mode = "k" })

-- The quest the D-pad starts on: the focused quest's row, else the top one.
local function startQuestButton()
    local focusedQuestID = C_SuperTrack.GetSuperTrackedQuestID()
    local topButton
    for questButton in QuestScrollFrame.titleFramePool:EnumerateActive() do
        if questButton:IsShown() then
            if questButton.questID == focusedQuestID then return questButton end
            if not topButton or questButton.layoutIndex < topButton.layoutIndex then topButton = questButton end
        end
    end
    return topButton
end

local function selectStartQuest()
    if InCombatLockdown() or not WorldMapFrame:IsQuestFocused() then return end
    local questButton = startQuestButton()
    if questButton then SmartNavigation:SetTargetButtonForFrame(WorldMapFrame, questButton) end
end

-- D-pad right from a quest row jumps to the button. Rows come from a pool, so
-- each one is set once.
local function addRightJumps()
    if InCombatLockdown() then return end
    for questButton in QuestScrollFrame.titleFramePool:EnumerateActive() do
        if not questButtonsWithJump[questButton] then
            SmartNavigation_AddJumpNavigationOverride(questButton, SMART_NAV_INPUT_DIRECTION.RIGHT, button)
            questButtonsWithJump[questButton] = true
        end
    end
end

function MapButton.Build()
    if not (WorldMapFrame and QuestMapFrame) or QuestMapFrame:IsForbidden() then return end
    button = CreateFrame("Button", "TalesMapButton", QuestMapFrame)
    button:SetSize(MapButton.SIZE, MapButton.SIZE)
    button:SetClampedToScreen(true)
    button:SetPoint("TOPLEFT", WorldMapFrame, "TOPRIGHT", 4, -MapButton.TOP_PADDING)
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
        GameTooltip:AddLine("Tales of the Old Roads")
        GameTooltip:AddLine("Click to open or close.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    hooksecurefunc("QuestLogQuests_Update", addRightJumps)
    hooksecurefunc(WorldMapFrame, "FocusQuests", selectStartQuest)
end
