-- The window's right side: the picked tale, each of its steps with the
-- game's quest icons for where the player is, a button to the next step (the
-- game's map pin on its quest giver, or its quest focused when it's in the
-- log), then the tale's rewards and reputation gains (Tale.Rewards). A
-- reputation line shows the game's green upgrade arrow and the next standing
-- when the steps left reach it, and, on its right, the player's reputation
-- with the faction. It scrolls when a long tale doesn't fit.
-- Its text is in the game's dark fonts for parchment: it lies on a
-- spellbook page by default (PanelArt.lua).
--
-- The step icons are QuestChain's (by Tom, GPL-3.0).
local _, addon = ...
local TaleDetail = {}
addon.TaleDetail = TaleDetail

local STEP_HEIGHT = 20
local ITEM_SIZE = 30
local ITEM_GAP = 4
local SECTION_GAP = 10
local LINE_GAP = 4
local MAP_BUTTON_WIDTH = 110
local MAP_BUTTON_HEIGHT = 22
-- The page's edge darkens about 10 pixels in at the left: the text starts
-- past it, where the parchment is light. The tale's name is the panel's
-- centered heading (PanelArt.Heading), on one line; the rest scrolls below it.
local PAGE_INSET_LEFT = 14
local TEXT_LEFT = 6   -- inside the scrolled part

local STATE_ICON = {
    done = "Interface\\RaidFrame\\ReadyCheck-Ready",
    turnin = "Interface\\GossipFrame\\ActiveQuestIcon",
    inlog = "Interface\\GossipFrame\\IncompleteQuestIcon",
    next = "Interface\\GossipFrame\\AvailableQuestIcon",
}
local STATE_LABEL = { done = "Done", turnin = "Turn in", inlog = "In log", next = "Next", skipped = "Skipped" }
local LEVEL_UP_ARROW = "bags-greenarrow"   -- the game's arrow on an upgrade in the bags
local LEVEL_UP_ARROW_SIZE = 12
local REPUTATION_ROW_HEIGHT = 14

local pane, scroll, content, contentWidth, itemPool, shownTale

local function buildStepRow(index)
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(STEP_HEIGHT)
    row:SetPoint("TOPLEFT", content.description, "BOTTOMLEFT", 0, -SECTION_GAP - (index - 1) * STEP_HEIGHT)
    row:SetPoint("RIGHT", content, "RIGHT", -4, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT")
    row.state = row:CreateFontString(nil, "ARTWORK", "GameFontBlackSmall")
    row.state:SetPoint("RIGHT")
    row.state:SetJustifyH("RIGHT")
    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontBlack")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -56, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    return row
end

-- The game hangs an item's comparison tooltips beside its tooltip, from the
-- tooltip's top down, on the side with room: when that side is the button's,
-- they cover it. The tooltip opens on the button's roomier side, so the
-- comparisons go there too.
local function tooltipAnchor(button)
    local roomOnRight = GetScreenWidth() - button:GetRight()
    if button:GetLeft() > roomOnRight then return "ANCHOR_LEFT" end
    return "ANCHOR_RIGHT"
end

-- An item reward: its icon and count; the game's item tooltip, with the step
-- it comes from; a modified click links it or tries it on, as in the game.
local function buildItemButton(button)
    button:SetSize(ITEM_SIZE, ITEM_SIZE)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    button.count:SetPoint("BOTTOMRIGHT", -2, 2)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, tooltipAnchor(self))
        GameTooltip:SetItemByID(self.item.itemID)
        local from = self.item.choices and ("Step %d, one of %d"):format(self.item.step, self.item.choices)
            or ("Step %d"):format(self.item.step)
        GameTooltip:AddLine(from, HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function(self)
        local _, link = C_Item.GetItemInfo(self.item.itemID)
        if link then HandleModifiedItemClick(link) end
    end)
end

local function sectionTitle(text)
    local title = content:CreateFontString(nil, "ARTWORK", "GameFontBlackMedium")
    title:SetJustifyH("LEFT")
    title:SetText(text)
    return title
end

local function sectionLines()
    local lines = content:CreateFontString(nil, "ARTWORK", "GameFontBlackSmall")
    lines:SetJustifyH("LEFT")
    lines:SetSpacing(2)
    return lines
end

-- The pane's width changed (the window's resize grip): its text and items
-- fit the new width on the next Show.
function TaleDetail.SetWidth(width)
    contentWidth = width - PAGE_INSET_LEFT - 26
    content:SetWidth(contentWidth)
    pane.titleWidth = width - 2 * addon.PanelArt.HEADING_INSET
end

-- Builds the pane inside parent (an inset frame) of the given width.
function TaleDetail.Build(parent, width)
    pane = parent
    scroll = CreateFrame("ScrollFrame", "TalesDetailScroll", pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", PAGE_INSET_LEFT, -addon.PanelArt.BELOW_HEADING)
    scroll:SetPoint("BOTTOMRIGHT", -26, 4)
    content = CreateFrame("Frame", nil, scroll)
    content:SetHeight(STEP_HEIGHT)
    scroll:SetScrollChild(content)

    pane.title = addon.PanelArt.Heading(pane)
    TaleDetail.SetWidth(width)
    content.description = content:CreateFontString(nil, "ARTWORK", "GameFontBlackSmall")
    content.description:SetPoint("TOPLEFT", TEXT_LEFT, 0)
    content.description:SetPoint("RIGHT", -4, 0)
    content.description:SetJustifyH("LEFT")
    content.description:SetSpacing(2)
    content.steps = {}   -- built as the tales shown need them (TaleDetail.Show)
    -- No tooltip: the controller's focus lands on it first (Window.lua).
    content.mapButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    content.mapButton:SetSize(MAP_BUTTON_WIDTH, MAP_BUTTON_HEIGHT)
    content.mapButton:SetScript("OnClick", function(self) addon.Tale.ShowPlace(self.place) end)
    content.rewardsTitle = sectionTitle("Rewards:")
    content.rewardsLines = sectionLines()
    content.reputationTitle = sectionTitle("Reputation:")
    content.reputationRows = {}
    itemPool = CreateFramePool("Button", content, nil, nil, false, buildItemButton)

    pane.empty = pane:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    pane.empty:SetPoint("CENTER")
    pane.empty:SetText("Pick a tale.")
end

local function stepName(tale, step)
    local names = {}
    for _, questID in ipairs(step) do names[#names + 1] = addon.Tale.QuestName(tale, questID) end
    return table.concat(names, " or ")
end

local function showStep(row, tale, stepNumber, info, inLog)
    local step = tale.steps[stepNumber]
    local state = addon.Tale.StepState(step, inLog)
    if not state and stepNumber == info.nextStep then state = "next" end
    -- A skipped step is greyed like a step still ahead, with no icon.
    local active = state ~= nil and state ~= "skipped"
    row.icon:SetTexture(STATE_ICON[state])
    row.icon:SetShown(active)
    row.name:SetText(stepNumber .. ". " .. stepName(tale, step))
    row.name:SetFontObject(active and "GameFontBlack" or "GameFontDisable")
    row.state:SetFontObject(state == "skipped" and "GameFontDisableSmall" or "GameFontBlackSmall")
    row.state:SetText(STATE_LABEL[state] or "")
    row:Show()
end

local function rewardText(rewards)
    local lines = {}
    if rewards.xp > 0 then lines[#lines + 1] = "- " .. FormatLargeNumber(rewards.xp) .. " XP" end
    if rewards.money > 0 then lines[#lines + 1] = "- " .. GetMoneyString(rewards.money, true) end
    return table.concat(lines, "\n")
end

-- "+500 Stormwind", then the arrow and the next standing in its color when
-- the steps left reach it. A loss is in red.
local function gainText(gain, standing)
    -- The game's FormatLargeNumber puts a comma after a minus sign: the sign goes separately.
    local text = ("%s%s %s"):format(gain.amount < 0 and "-" or "+", FormatLargeNumber(math.abs(gain.amount)),
        addon.Tale.FactionName(gain.factionID))
    if gain.amount < 0 then return RED_FONT_COLOR:WrapTextInColorCode(text) end
    local reached = addon.Tale.StandingReached(standing, gain.amountLeft)
    if reached then
        local standingName = GetText("FACTION_STANDING_LABEL" .. reached, UnitSex("player"))
        text = text .. " " .. CreateAtlasMarkup(LEVEL_UP_ARROW, LEVEL_UP_ARROW_SIZE, LEVEL_UP_ARROW_SIZE)
            .. " " .. FACTION_BAR_COLORS[reached]:WrapTextInColorCode(standingName)
    end
    return text
end

-- The player's reputation with the faction, as the game's Reputation pane
-- shows it ("5,750 / 6,000"); none at Exalted, as there.
local function currentText(standing)
    if not standing or standing.capped then return "" end
    return REPUTATION_PROGRESS_FORMAT:format(BreakUpLargeNumbers(standing.value), BreakUpLargeNumbers(standing.size))
end

-- A reputation line: the gain on the left, the player's reputation on the right.
local function reputationRow(index)
    local row = content.reputationRows[index]
    if row then return row end
    row = CreateFrame("Frame", nil, content)
    row:SetHeight(REPUTATION_ROW_HEIGHT)
    row.current = row:CreateFontString(nil, "ARTWORK", "GameFontBlackSmall")
    row.current:SetPoint("RIGHT")
    row.current:SetJustifyH("RIGHT")
    row.gain = row:CreateFontString(nil, "ARTWORK", "GameFontBlackSmall")
    row.gain:SetPoint("LEFT")
    row.gain:SetPoint("RIGHT", row.current, "LEFT", -6, 0)
    row.gain:SetJustifyH("LEFT")
    row.gain:SetWordWrap(false)
    content.reputationRows[index] = row
    return row
end

-- The reputation lines under the anchor; returns their height.
local function showReputation(reputation, anchor)
    for _, row in ipairs(content.reputationRows) do row:Hide() end
    for index, gain in ipairs(reputation) do
        local row = reputationRow(index)
        local standing = addon.Tale.Standing(gain.factionID)
        row.index = index
        row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -LINE_GAP - (index - 1) * REPUTATION_ROW_HEIGHT)
        row:SetPoint("RIGHT", content, "RIGHT", -4, 0)
        row.gain:SetText(gainText(gain, standing))
        row.current:SetText(currentText(standing))
        row:Show()
    end
    return LINE_GAP + #reputation * REPUTATION_ROW_HEIGHT
end

-- Places the item buttons in rows under anchor; returns the rows' height.
local function showItems(items, anchor)
    itemPool:ReleaseAll()
    if #items == 0 then return 0 end
    local perRow = math.max(1, math.floor((contentWidth - 6) / (ITEM_SIZE + ITEM_GAP)))
    for index, item in ipairs(items) do
        local button = itemPool:Acquire()
        button.item = item
        button.icon:SetTexture(C_Item.GetItemIconByID(item.itemID))
        button.count:SetText(item.count > 1 and item.count or "")
        local column, line = (index - 1) % perRow, math.floor((index - 1) / perRow)
        button:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", column * (ITEM_SIZE + ITEM_GAP), -LINE_GAP - line * (ITEM_SIZE + ITEM_GAP))
        button:Show()
    end
    return LINE_GAP + math.ceil(#items / perRow) * (ITEM_SIZE + ITEM_GAP)
end

-- The button to the next step, under the last step: "Focus quest" when it's
-- in the log, else "Map pin" (disabled while QuestieDB has no place for its
-- giver); none once the tale is done. Returns what goes under it, and its height.
local function showMapButton(tale, info, inLog, lastStep)
    local button = content.mapButton
    if info.finished then
        button:Hide()
        return lastStep, 0
    end
    button.place = addon.Tale.NextPlace(tale, info, inLog)
    button:SetText(button.place and button.place.questID and "Focus quest" or "Map pin")
    button:SetEnabled(button.place ~= nil)
    button:SetPoint("TOPLEFT", lastStep, "BOTTOMLEFT", 0, -SECTION_GAP)
    button:Show()
    return button, SECTION_GAP + MAP_BUTTON_HEIGHT
end

-- The map button, where the controller's focus lands on the right side.
function TaleDetail.MapButton()
    return content.mapButton
end

-- Rewards and reputation under the anchor; returns their height.
local function showRewards(tale, inLog, anchorAbove)
    local rewards = addon.Tale.Rewards(tale, inLog)
    local rewardLines = rewardText(rewards)
    local hasReputation = #rewards.reputation > 0
    local hasRewards = rewardLines ~= "" or #rewards.items > 0
    content.rewardsTitle:SetShown(hasRewards)
    content.rewardsLines:SetShown(hasRewards)
    content.reputationTitle:SetShown(hasReputation)
    itemPool:ReleaseAll()

    local height, anchor = 0, anchorAbove
    if hasRewards then
        content.rewardsTitle:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -SECTION_GAP)
        content.rewardsLines:SetPoint("TOPLEFT", content.rewardsTitle, "BOTTOMLEFT", 0, -LINE_GAP)
        content.rewardsLines:SetText(rewardLines)
        local itemsHeight = showItems(rewards.items, content.rewardsLines)
        height = SECTION_GAP + content.rewardsTitle:GetStringHeight() + LINE_GAP + content.rewardsLines:GetStringHeight() + itemsHeight
        anchor = content.rewardsLines
        content.reputationTitle:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -SECTION_GAP - itemsHeight)
    else
        content.reputationTitle:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -SECTION_GAP)
    end
    local reputationHeight = showReputation(rewards.reputation, content.reputationTitle)
    if hasReputation then
        height = height + SECTION_GAP + content.reputationTitle:GetStringHeight() + reputationHeight
    end
    return height
end

-- Shows tale, or the empty message for nil.
function TaleDetail.Show(tale)
    pane.empty:SetShown(tale == nil)
    scroll:SetShown(tale ~= nil)
    pane.title:SetShown(tale ~= nil)
    pane.title.underline:SetShown(tale ~= nil)
    for _, row in ipairs(content.steps) do row:Hide() end
    if tale ~= shownTale then scroll:SetVerticalScroll(0) end
    shownTale = tale
    if not tale then return end

    local inLog = addon.Tale.QuestsInLog()
    local info = addon.Tale.Info(tale, inLog)
    -- A long name shrinks to fit on one line.
    pane.title:SetTextScale(1)
    pane.title:SetText(tale.name)
    pane.title:SetTextScale(math.min(1, pane.titleWidth / pane.title:GetStringWidth()))
    local lines = { ("%s, %d steps, level %d"):format(addon.Tale.STATUS_LABEL[tale.status], #tale.steps, tale.level) }
    local zone = addon.Tale.ZoneName(tale)
    if zone ~= "" then lines[#lines + 1] = "Starts in " .. zone end
    lines[#lines + 1] = ("%d/%d done"):format(info.stepsDone, info.stepCount)
    content.description:SetText(table.concat(lines, "\n"))
    for stepNumber = #content.steps + 1, #tale.steps do content.steps[stepNumber] = buildStepRow(stepNumber) end
    for stepNumber = 1, #tale.steps do showStep(content.steps[stepNumber], tale, stepNumber, info, inLog) end

    local height = content.description:GetStringHeight()
        + SECTION_GAP + #tale.steps * STEP_HEIGHT
    local anchor, buttonHeight = showMapButton(tale, info, inLog, content.steps[#tale.steps])
    height = height + buttonHeight + showRewards(tale, inLog, anchor)
    content:SetHeight(height + 6)
end
