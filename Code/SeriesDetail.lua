-- The window's right side: the picked series and each of its steps, with the
-- game's quest icons for where the player is.
--
-- The step icons are QuestChain's (by Tom, GPL-3.0).
local _, addon = ...
local SeriesDetail = {}
addon.SeriesDetail = SeriesDetail

local STEP_HEIGHT = 20
local MOST_STEPS = 15   -- the longest series in the data

local STATE_ICON = {
    done = "Interface\\RaidFrame\\ReadyCheck-Ready",
    turnin = "Interface\\GossipFrame\\ActiveQuestIcon",
    inlog = "Interface\\GossipFrame\\IncompleteQuestIcon",
    next = "Interface\\GossipFrame\\AvailableQuestIcon",
}
local STATE_LABEL = { done = "Done", turnin = "Turn in", inlog = "In log", next = "Next" }

local pane

local function buildStepRow(index)
    local row = CreateFrame("Frame", nil, pane)
    row:SetHeight(STEP_HEIGHT)
    row:SetPoint("TOPLEFT", pane.description, "BOTTOMLEFT", 0, -10 - (index - 1) * STEP_HEIGHT)
    row:SetPoint("RIGHT", pane, "RIGHT", -10, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT")
    row.state = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.state:SetPoint("RIGHT")
    row.state:SetJustifyH("RIGHT")
    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -56, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    return row
end

-- Builds the pane inside parent (an inset frame).
function SeriesDetail.Build(parent)
    pane = parent
    pane.title = pane:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    pane.title:SetPoint("TOPLEFT", 10, -10)
    pane.title:SetPoint("RIGHT", -10, 0)
    pane.title:SetJustifyH("LEFT")
    pane.description = pane:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    pane.description:SetPoint("TOPLEFT", pane.title, "BOTTOMLEFT", 0, -6)
    pane.description:SetPoint("RIGHT", -10, 0)
    pane.description:SetJustifyH("LEFT")
    pane.description:SetSpacing(2)
    pane.empty = pane:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    pane.empty:SetPoint("CENTER")
    pane.empty:SetText("Pick a series.")
    pane.steps = {}
    for index = 1, MOST_STEPS do pane.steps[index] = buildStepRow(index) end
end

local function stepName(series, step)
    local names = {}
    for _, questID in ipairs(step) do names[#names + 1] = addon.Series.QuestName(series, questID) end
    return table.concat(names, " or ")
end

local function showStep(row, series, stepNumber, info, inLog)
    local step = series.steps[stepNumber]
    local state = addon.Series.StepState(step, inLog)
    if not state and stepNumber == info.nextStep then state = "next" end
    row.icon:SetTexture(STATE_ICON[state])
    row.icon:SetShown(state ~= nil)
    row.name:SetText(stepNumber .. ". " .. stepName(series, step))
    if state then row.name:SetFontObject("GameFontHighlight") else row.name:SetFontObject("GameFontDisable") end
    row.state:SetText(STATE_LABEL[state] or "")
    row:Show()
end

-- Shows series, or the empty message for nil.
function SeriesDetail.Show(series)
    pane.empty:SetShown(series == nil)
    pane.title:SetShown(series ~= nil)
    pane.description:SetShown(series ~= nil)
    for _, row in ipairs(pane.steps) do row:Hide() end
    if not series then return end

    local inLog = addon.Series.QuestsInLog()
    local info = addon.Series.Info(series, inLog)
    local color = addon.Series.StatusColor(series)
    pane.title:SetText(series.name)
    pane.title:SetTextColor(color.r, color.g, color.b)
    local lines = { ("%s, %d steps, level %d"):format(addon.Series.STATUS_LABEL[series.status], #series.steps, series.level) }
    local zone = addon.Series.ZoneName(series)
    if zone ~= "" then lines[#lines + 1] = "Starts in " .. zone end
    lines[#lines + 1] = ("%d/%d done"):format(info.stepsDone, #series.steps)
    pane.description:SetText(table.concat(lines, "\n"))
    for stepNumber = 1, #series.steps do showStep(pane.steps[stepNumber], series, stepNumber, info, inLog) end
end
