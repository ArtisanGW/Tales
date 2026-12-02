-- The browse window: the tales you can do, filtered and searched, on the
-- left (Fewest steps, right of the search box, sets which are short; in tabs: with My rep on, those giving the watched faction's
-- reputation; the others; the short ones); the picked one's steps on the right
-- (TaleDetail.lua).
-- Built from the game's templates (PortraitFrameTemplate, InsetFrameTemplate,
-- UICheckButtonTemplate, SearchBoxTemplate, MinimalSliderWithSteppersTemplate,
-- PanelTopTabButtonTemplate,
-- UIPanelScrollFrameTemplate), its
-- panels dressed in the game's menu art (PanelArt.lua), and
-- shown with a plain Show(), never ShowUIPanel, so it stays out of the game's
-- controller system: ControllerFocus.lua gives it its own controller focus.
-- On a controller, A on a tale moves the focus into the right side, on its
-- map button (no tooltip opens); the D-pad goes down to the item rewards and
-- scrolls; B brings it back to the list.
-- It can be dragged by its title; where it was left is kept. Its bottom
-- right corner holds the game's resize grip (PanelResizeButtonTemplate):
-- wider gives the steps more room, taller shows more tales; the size is kept.
-- Options > Text size scales all of it (Settings.lua). Opened while the
-- map is open, it closes with the map. Its Options button opens Options >
-- AddOns > Quests > Tales.
local _, addon = ...
local Window = {}
addon.Window = Window

-- The smallest size, and the size it opens at until resized.
local WIDTH, HEIGHT = 700, 544
local RESIZE_GRIP_SIZE = 16
local LIST_WIDTH = 340
-- The header, top to bottom: the filters, the search box (Fewest steps on its right).
local FILTERS_TOP, SEARCH_TOP = 30, 58
local FEWEST_STEPS_WIDTH, FEWEST_STEPS_RIGHT = 200, 42
local LIST_TOP = 88
-- The tabs sit on the panels' top edge; with only one tab to show they are
-- hidden and the panels start higher up.
local TABS_TOP = 80
local TAB_HEIGHT = 32
-- The list panel's heading names the open tab; the rows sit below it
-- (PanelArt.BELOW_HEADING), inside the panel's gold bars
-- (PanelArt.List), and the scroll bar takes the right side.
local LIST_INSET_LEFT, LIST_INSET_RIGHT, LIST_INSET_BOTTOM = 14, 36, 10
local ROW_HEIGHT = 20
local ROW_WIDTH = LIST_WIDTH - LIST_INSET_LEFT - LIST_INSET_RIGHT
-- A row, left to right: the level, the name, the game's dungeon icon right
-- after the name for a tale that goes into a dungeon, the progress.
local LEVEL_LEFT, LEVEL_WIDTH, NAME_GAP, PROGRESS_ROOM = 6, 30, 2, 62
local NAME_MOST_WIDTH = ROW_WIDTH - LEVEL_LEFT - LEVEL_WIDTH - NAME_GAP - PROGRESS_ROOM
local DUNGEON_ICON_SIZE, DUNGEON_ICON_GAP = 16, 2

local frame, rowPool, pickedTale, controllerFocus
local openedOverMap = false
local selectedTab = "tales"   -- a Browse.TabOf key
local searchText = ""

local function savedVariables()
    return TalesDB
end

local function savePosition()
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    savedVariables().position = { point = point, relativePoint = relativePoint, x = x, y = y }
end

-- The size it was left at, the scale of the text size picked in the Options
-- (12, the game's, is as built), and the grip's largest size: the screen, at that scale.
local function sizeWindow()
    local scale = addon.Settings.Get().textSize / addon.Settings.DEFAULTS.textSize
    local maxWidth, maxHeight = UIParent:GetWidth() / scale, UIParent:GetHeight() / scale
    frame.resizeGrip.maxWidth, frame.resizeGrip.maxHeight = maxWidth, maxHeight
    frame:SetScale(scale)
    local size = savedVariables().size
    frame:SetSize(math.min(math.max(size and size.width or WIDTH, WIDTH), maxWidth),
        math.min(math.max(size and size.height or HEIGHT, HEIGHT), maxHeight))
end

local function placeWindow()
    sizeWindow()
    frame:ClearAllPoints()
    local position = savedVariables().position
    if position then
        frame:SetPoint(position.point, UIParent, position.relativePoint, position.x, position.y)
    else
        frame:SetPoint("CENTER")
    end
end

-- A list row: level, name in its status color, progress at the right.
local function buildRow(row)
    row:SetHeight(ROW_HEIGHT)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.level = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    row.level:SetPoint("LEFT", LEVEL_LEFT, 0)
    row.level:SetWidth(LEVEL_WIDTH)
    row.level:SetJustifyH("LEFT")
    row.progress = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.progress:SetPoint("RIGHT", -6, 0)
    row.progress:SetJustifyH("RIGHT")
    row.name = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    row.name:SetPoint("LEFT", row.level, "RIGHT", NAME_GAP, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.dungeonIcon = row:CreateTexture(nil, "ARTWORK")
    row.dungeonIcon:SetAtlas("Dungeon")
    row.dungeonIcon:SetSize(DUNGEON_ICON_SIZE, DUNGEON_ICON_SIZE)
    row.dungeonIcon:SetPoint("LEFT", row.name, "RIGHT", DUNGEON_ICON_GAP, 0)
    row:SetScript("OnClick", function(self)
        pickedTale = self.tale
        Window.Refresh()
        controllerFocus.EnterArea(frame.detail, addon.TaleDetail.MapButton())
    end)
end

local function progressText(tale, info)
    if info.finished then return "|cff9d9d9dDone|r" end
    if info.started then return ("%d/%d"):format(info.stepsDone, info.stepCount) end
    if tale.minLevel > UnitLevel("player") then return ("|cffff2020Level %d|r"):format(tale.minLevel) end
    return ("|cff9d9d9d%d steps|r"):format(#tale.steps)
end

local function showRow(row, index, entry)
    local tale = entry.tale
    row.tale, row.index = tale, index
    row:SetPoint("TOPLEFT", frame.listContent, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
    row:SetPoint("RIGHT", frame.listContent, "RIGHT")
    local levelColor = GetQuestDifficultyColor(tale.level)
    row.level:SetText("[" .. tale.level .. "]")
    row.level:SetTextColor(levelColor.r, levelColor.g, levelColor.b)
    local statusColor = addon.Tale.StatusColor(tale)
    row.name:SetText(tale.name)
    row.name:SetTextColor(statusColor.r, statusColor.g, statusColor.b)
    -- The name is as wide as its text, so the icon sits right after it; a
    -- long name shrinks to leave the icon its room.
    local isDungeon = addon.Tale.IsDungeon(tale)
    local nameRoom = NAME_MOST_WIDTH - (isDungeon and DUNGEON_ICON_SIZE + DUNGEON_ICON_GAP or 0)
    row.name:SetWidth(math.min(math.ceil(row.name:GetUnboundedStringWidth()), nameRoom))
    row.dungeonIcon:SetShown(isDungeon)
    row.progress:SetText(progressText(tale, entry.info))
    if tale == pickedTale then row:LockHighlight() else row:UnlockHighlight() end
    row:Show()
end

local function buildFilters()
    local left = 64
    for _, filter in ipairs(addon.Browse.FILTERS) do
        local checkbox = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
        checkbox:SetSize(24, 24)
        checkbox:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -FILTERS_TOP)
        checkbox.Text:SetFontObject("GameFontHighlight")
        checkbox.Text:SetText(filter.label)
        checkbox:SetChecked(addon.Browse.FilterOn(savedVariables().filters, filter.key))
        checkbox:SetScript("OnClick", function(self)
            savedVariables().filters[filter.key] = self:GetChecked()
            -- My rep on opens the faction's tab.
            if filter.key == "myReputation" then selectedTab = self:GetChecked() and "faction" or "tales" end
            -- Dungeons on lists them all, whatever their length: Fewest steps goes
            -- to 2 (the slider still moves), and back to what it was once off.
            if filter.key == "dungeonsOnly" then
                local settings = addon.Settings.Get()
                if self:GetChecked() then
                    settings.fewestStepsBeforeDungeons = settings.fewestSteps
                    frame.fewestSteps:SetValue(2)
                elseif settings.fewestStepsBeforeDungeons then
                    frame.fewestSteps:SetValue(settings.fewestStepsBeforeDungeons)
                    settings.fewestStepsBeforeDungeons = nil
                end
            end
            frame.listScroll:SetVerticalScroll(0)
            Window.Refresh()
        end)
        checkbox:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
            GameTooltip:SetText(filter.label, 1, 1, 1)
            GameTooltip:AddLine(filter.tip, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        checkbox:SetScript("OnLeave", function() GameTooltip:Hide() end)
        left = left + 24 + checkbox.Text:GetStringWidth() + 18
    end
end

local function buildSearch()
    frame.searchBox = CreateFrame("EditBox", "TalesSearchBox", frame, "SearchBoxTemplate")
    frame.searchBox:SetSize(LIST_WIDTH - 70, 20)
    frame.searchBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 72, -SEARCH_TOP)
    frame.searchBox:HookScript("OnTextChanged", function(self)
        searchText = self:GetText() or ""
        frame.listScroll:SetVerticalScroll(0)
        Window.Refresh()
    end)
end

-- Fewest steps (saved with the settings, Settings.lua), as the game's slider
-- with steppers: the controller's A presses its arrows.
local function buildFewestSteps()
    local stepsSlider = CreateFrame("Frame", nil, frame, "MinimalSliderWithSteppersTemplate")
    stepsSlider:SetSize(FEWEST_STEPS_WIDTH, 20)
    stepsSlider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -FEWEST_STEPS_RIGHT, -SEARCH_TOP)
    stepsSlider.LeftText:SetFontObject("GameFontHighlight")
    stepsSlider.RightText:SetFontObject("GameFontHighlight")
    local tierSetStop = addon.Settings.TierSetStop()
    local topStop = tierSetStop or addon.Settings.MostSteps()
    local Label = MinimalSliderWithSteppersMixin.Label
    stepsSlider:Init(addon.Settings.Get().fewestSteps, 2, topStop, topStop - 2, {
        [Label.Left] = CreateMinimalSliderFormatter(Label.Left, "Fewest steps"),
        [Label.Right] = CreateMinimalSliderFormatter(Label.Right, function(value)
            local steps = math.floor(value + 0.5)
            return steps == tierSetStop and "T0.5" or tostring(steps)
        end),
    })
    stepsSlider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
        frame.listScroll:SetVerticalScroll(0)
        addon.Settings.SetFewestSteps(math.floor(value + 0.5))
    end, stepsSlider)
    stepsSlider.Slider:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText("Fewest steps", 1, 1, 1)
        GameTooltip:AddLine("Tales with fewer steps go to the Short tab.\n\nAt 2, all tales are in one list."
            .. (tierSetStop and " At T0.5, only the Tier 0.5 set." or ""), nil, nil, nil, true)
        GameTooltip:Show()
    end)
    stepsSlider.Slider:HookScript("OnLeave", function() GameTooltip:Hide() end)
    frame.fewestSteps = stepsSlider
end

local function buildList()
    local inset = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
    inset:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 8, 30)
    inset:SetWidth(LIST_WIDTH)
    frame.list = inset
    addon.PanelArt.List(inset)
    -- The list's name, in the game's gold.
    frame.heading = addon.PanelArt.Heading(inset, NORMAL_FONT_COLOR)
    frame.listScroll = CreateFrame("ScrollFrame", "TalesListScroll", inset, "UIPanelScrollFrameTemplate")
    frame.listScroll:SetPoint("TOPLEFT", LIST_INSET_LEFT, -addon.PanelArt.BELOW_HEADING)
    frame.listScroll:SetPoint("BOTTOMRIGHT", -LIST_INSET_RIGHT, LIST_INSET_BOTTOM)
    frame.listContent = CreateFrame("Frame", nil, frame.listScroll)
    frame.listContent:SetSize(ROW_WIDTH, ROW_HEIGHT)
    frame.listScroll:SetScrollChild(frame.listContent)
    rowPool = CreateFramePool("Button", frame.listContent, nil, nil, false, buildRow)
    frame.empty = inset:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    frame.empty:SetPoint("CENTER")
    frame.count = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.count:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 11)
end

-- The picked tale's side: what the list and the window's edges leave.
local function detailWidth(windowWidth)
    return windowWidth - LIST_WIDTH - 22
end

local function buildDetail()
    local inset = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
    inset:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 30)
    addon.PanelArt.Page(inset)
    frame.detail = inset
    addon.TaleDetail.Build(inset, detailWidth(WIDTH))
end

-- The game's resize grip, as on its chat windows. While it drags, only the
-- picked tale's side is laid out again; the size is kept when it's let go,
-- and the place too: the stop anchors the window again, to the screen point
-- closest to it (StopMovingOrSizing, run by the grip between the two callbacks,
-- PanelResizeButtonMixin:OnMouseUp, SharedUIPanelTemplates.lua:1716, forever branch).
local function buildResizeGrip()
    frame:SetResizable(true)
    frame:SetScript("OnSizeChanged", function(_, width)
        addon.TaleDetail.SetWidth(detailWidth(width))
        if frame:IsShown() then addon.TaleDetail.Show(pickedTale) end
    end)
    local grip = CreateFrame("Button", nil, frame, "PanelResizeButtonTemplate")
    grip:SetSize(RESIZE_GRIP_SIZE, RESIZE_GRIP_SIZE)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    grip:Init(frame, WIDTH, HEIGHT)
    frame.onResizeStopCallback = function()
        local width, height = frame:GetSize()
        savedVariables().size = { width = width, height = height }
        return true
    end
    grip.resizeStoppedCallback = savePosition
    frame.resizeGrip = grip
end

-- The game's top tabs (PanelTopTabButtonTemplate, as in its macro window)
-- over the list, left to right: with My rep on, the tales that give
-- reputation with the watched faction, named after it; the tales of Fewest
-- steps or more; the short ones. Each tab is a Browse.TabOf key.
local TAB_KEYS = { "faction", "tales", "short" }

local function watchedFactionName()
    local factionID = addon.Tale.WatchedFactionID()
    return factionID and addon.Tale.FactionName(factionID)
end

local function tabLabel(key)
    if key == "faction" then return watchedFactionName() or "My rep" end
    return key == "short" and "Short" or "Tales"
end

local function tabTip(key)
    local fewestSteps = addon.Settings.Get().fewestSteps
    if key == "faction" then
        local factionName = watchedFactionName()
        return factionName and ("Tales that give reputation with %s."):format(factionName)
            or "No faction shown as experience bar (Reputation pane)."
    elseif key == "short" then
        return ("Tales under %d steps (Fewest steps)."):format(fewestSteps)
    end
    return ("Tales of %d steps or more."):format(fewestSteps)
end

local function buildTabs()
    for index, key in ipairs(TAB_KEYS) do
        local tab = CreateFrame("Button", "TalesFrameTab" .. index, frame, "PanelTopTabButtonTemplate")
        tab:SetScript("OnClick", function()
            selectedTab = key
            pickedTale = nil
            frame.listScroll:SetVerticalScroll(0)
            PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
            Window.Refresh()
        end)
        tab:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(tabLabel(key), 1, 1, 1)
            GameTooltip:AddLine(tabTip(key), nil, nil, nil, true)
            GameTooltip:Show()
        end)
    end
    PanelTemplates_SetNumTabs(frame, #TAB_KEYS)
end

-- The tabs that have tales (Tales always), side by side as the game's
-- PanelTemplates_AnchorTabs places them, when there are two or more; the
-- panels under them. The list's heading names the open tab.
local function showTabs()
    local tabsWithTales = addon.Browse.TabsWithTales(savedVariables().filters)
    tabsWithTales.tales = true
    if addon.Browse.FilterOn(savedVariables().filters, "myReputation") then tabsWithTales.faction = true end
    if not tabsWithTales[selectedTab] then selectedTab = "tales" end
    local shownCount = 0
    for _ in pairs(tabsWithTales) do shownCount = shownCount + 1 end
    local previousTab
    for index, key in ipairs(TAB_KEYS) do
        local tab = _G["TalesFrameTab" .. index]
        local shown = shownCount > 1 and tabsWithTales[key] == true
        tab:SetShown(shown)
        if shown then
            tab:SetText(tabLabel(key))
            PanelTemplates_TabResize(tab, frame.tabPadding, nil, frame.minTabWidth, frame.maxTabWidth)
            tab:ClearAllPoints()
            if previousTab then
                tab:SetPoint("TOPLEFT", previousTab, "TOPRIGHT", 3, 0)
            else
                tab:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -TABS_TOP)
            end
            previousTab = tab
        end
        if key == selectedTab then PanelTemplates_SetTab(frame, index) end
    end
    frame.heading:SetText(tabLabel(selectedTab))
    local top = shownCount > 1 and TABS_TOP + TAB_HEIGHT or LIST_TOP
    frame.list:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -top)
    frame.detail:SetPoint("TOPLEFT", frame, "TOPLEFT", 8 + LIST_WIDTH + 6, -top)
end

-- Bottom right, as the game's Exit in its macro window, left of the resize grip. It closes the window
-- first: open, its controller focus would keep the buttons from the Options.
local function buildOptionsButton()
    local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    button:SetSize(80, 22)
    button:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -5 - RESIZE_GRIP_SIZE, 4)
    button:SetText("Options")
    button:SetScript("OnClick", function()
        frame:Hide()
        addon.Settings.Open()
    end)
end

-- The D-pad's first stop: the picked tale's row, else the list's top row.
local function firstListRow()
    local topRow
    for row in rowPool:EnumerateActive() do
        if row.tale == pickedTale then return row end
        if not topRow or row.index < topRow.index then topRow = row end
    end
    return topRow
end

local function build()
    frame = CreateFrame("Frame", "TalesFrame", UIParent, "PortraitFrameTemplate")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePosition() end)
    frame:Hide()
    frame:SetTitle("Tales of the Old Roads")
    -- The game's world globe, with our pencil trail over it (tools/build-portrait-trail.py)
    frame:SetPortraitToAsset("Interface\\WorldMap\\UI-World-Icon")
    local portraitTrail = frame.PortraitContainer:CreateTexture(nil, "OVERLAY", nil, 1)
    portraitTrail:SetTexture("Interface\\AddOns\\Tales\\Code\\Media\\portrait-trail")
    portraitTrail:SetAllPoints(frame:GetPortrait())
    portraitTrail:AddMaskTexture(frame.PortraitContainer.CircleMask)
    frame.portraitTrail = portraitTrail
    table.insert(UISpecialFrames, "TalesFrame")   -- Escape closes it
    buildFilters()
    buildSearch()
    buildList()
    buildFewestSteps()
    buildDetail()
    buildTabs()
    buildOptionsButton()
    buildResizeGrip()
    Window.ShowArt()
    controllerFocus = addon.ControllerFocus.New(frame, { firstControl = firstListRow, areas = { frame.detail } })
    if WorldMapFrame and not WorldMapFrame:IsForbidden() then
        WorldMapFrame:HookScript("OnHide", function()
            if openedOverMap then frame:Hide() end
        end)
    end
end

-- The panels' art picked in Options > AddOns > Quests > Tales (an index out of the
-- list, from an older version, falls back to the first).
function Window.ShowArt()
    if not frame then return end
    local settings = addon.Settings.Get()
    local listArt = addon.PanelArt.LIST_ART[math.floor(settings.listArt + 0.5)] or addon.PanelArt.LIST_ART[1]
    local pageArt = addon.PanelArt.PAGE_ART[math.floor(settings.pageArt + 0.5)] or addon.PanelArt.PAGE_ART[1]
    addon.PanelArt.Show(frame.list, listArt)
    addon.PanelArt.Show(frame.detail, pageArt)
end

-- Options > Text size changed.
function Window.ApplyScale()
    if not frame then return end
    sizeWindow()
    Window.Refresh()
end

function Window.Refresh()
    if not frame or not frame:IsShown() then return end
    showTabs()
    local entries = addon.Browse.List(savedVariables().filters, searchText, selectedTab)
    if not pickedTale and entries[1] then pickedTale = entries[1].tale end
    rowPool:ReleaseAll()
    for index, entry in ipairs(entries) do showRow(rowPool:Acquire(), index, entry) end
    frame.listContent:SetHeight(math.max(ROW_HEIGHT, #entries * ROW_HEIGHT))
    frame.empty:SetShown(#entries == 0)
    local noWatchedFaction = selectedTab == "faction" and not addon.Tale.WatchedFactionID()
    frame.empty:SetText(noWatchedFaction and "No faction shown as experience bar."
        or "No tales. Untick a filter.")
    frame.count:SetText(#entries == 1 and "1 tale" or (#entries .. " tales"))
    addon.TaleDetail.Show(pickedTale)
end

-- Opens the window (left as it is when already open), on the tale given, in
-- its tab; the tale shows on the right even when a filter keeps it out of the list.
function Window.Show(tale)
    if not frame then build() end
    if tale then
        pickedTale = tale
        selectedTab = addon.Browse.TabOf(tale, savedVariables().filters, addon.Tale.WatchedFactionID())
    end
    if not frame:IsShown() then
        placeWindow()
        openedOverMap = WorldMapFrame ~= nil and WorldMapFrame:IsShown()
        frame:Show()
    end
    Window.Refresh()
end

function Window.Toggle()
    if frame and frame:IsShown() then
        frame:Hide()
        return
    end
    Window.Show()
end

-- The log, the level, the zone or a reputation (or the watched faction) changed: redraw once, a moment later.
local refreshQueued = false
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
eventFrame:RegisterEvent("PLAYER_LEVEL_UP")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("UPDATE_FACTION")
eventFrame:SetScript("OnEvent", function()
    if refreshQueued or not frame or not frame:IsShown() then return end
    refreshQueued = true
    C_Timer.After(0.2, function()
        refreshQueued = false
        Window.Refresh()
    end)
end)
