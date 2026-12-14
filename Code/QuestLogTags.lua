-- Quest log: a grey "2/15" after each tale step's title, tale name and status
-- in its tooltip. Tag format, hooks adapted from QuestChain by Tom (GPL-3.0);
-- titles come from the game's pool after QuestLogQuests_Update, not a scan.
local _, addon = ...
local QuestLogTags = {}
addon.QuestLogTags = QuestLogTags

local TAG = " |cff9d9d9d%d/%d|r"
local TAG_PATTERN = " |cff9d9d9d%d+/%d+|r$"

local function tagTitle(button)
    local place = addon.Tale.Find(button.questID)
    local text = button.Text:GetText()
    if not place or not text then return end
    local untagged = text:gsub(TAG_PATTERN, "")
    local linesBefore = button.Text:GetNumLines()
    button.Text:SetText(untagged .. TAG:format(place.step, #place.tale.steps))
    -- The button is sized for the game's text: a wrapping tag would overlap
    -- the objectives.
    if button.Text:GetNumLines() > linesBefore then button.Text:SetText(untagged) end
end

local function addTaleLines(button)
    local place = addon.Tale.Find(button.questID)
    if not place or GameTooltip:GetOwner() ~= button then return end
    local tale = place.tale
    local stepsDone = addon.Tale.Info(tale, {}).stepsDone
    local color = addon.Tale.StatusColor(tale)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(tale.name, color.r, color.g, color.b)
    GameTooltip:AddLine(("%s: step %d/%d, %d done"):format(addon.Tale.STATUS_LABEL[tale.status], place.step, #tale.steps, stepsDone),
        HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
    GameTooltip:Show()
end

local hookedButtons = {}
local function hookTooltip(button)
    if hookedButtons[button] then return end
    hookedButtons[button] = true
    button:HookScript("OnEnter", addTaleLines)
end

local function updateTitles()
    for button in QuestScrollFrame.titleFramePool:EnumerateActive() do
        tagTitle(button)
        hookTooltip(button)
    end
end

function QuestLogTags.Hook()
    hooksecurefunc("QuestLogQuests_Update", updateTitles)
end
