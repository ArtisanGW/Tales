-- A button beside the map's top-right corner toggling the window. A child of
-- QuestMapFrame: the D-pad moves only among the quest log's descendants.
-- Out of combat the D-pad starts on the focused quest; in combat, untouched.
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
    icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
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
