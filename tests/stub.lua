-- Stand-ins for the game, enough to load Tales, open its window and
-- drive its hooks. Widgets keep what the tests read (shown, text, checked,
-- scripts); any other widget method does nothing.
local harness = {
    done = {}, complete = {}, titles = {}, log = {}, areaNames = {},
    level = 20, zone = "", tooltipLines = {}, hooks = {}, chat = {},
}
local frames, timers = {}, {}

local Widget = {}
-- Methods the tests don't need do nothing; other missing fields stay nil.
local function lookup(object, key)
    if Widget[key] then return Widget[key] end
    if type(key) == "string" and key:match("^%u") then return function() end end
end
local function widget(kind, parent)
    local object = setmetatable({ kind = kind, parent = parent, shown = true, scripts = {}, children = {}, events = {} },
        { __index = lookup })
    if parent then parent.children[#parent.children + 1] = object end
    return object
end

-- As in the game, a secure template makes a frame protected (explicitly, the
-- second value), and its parents with it (API ScriptRegion:IsProtected); in
-- combat, showing, hiding or placing a protected frame from addon code, or
-- setting or clearing override bindings, is blocked (ADDON_ACTION_BLOCKED, kept
-- in harness.blocked) and does nothing.
function Widget:IsProtected()
    if self.template and self.template:find("Secure") then return true, true end
    for _, child in ipairs(self.children) do
        if child:IsProtected() then return true, false end
    end
    return false, false
end
harness.blocked = {}
-- Whether a secure action button acts on the press (the ActionButtonUseKeyDown
-- CVar), as SecureTemplates.lua:792 (forever branch) answers it.
harness.actionButtonUseKeyDown = true
SecureActionButton_ShouldUseOnKeyDown = function() return harness.actionButtonUseKeyDown end
-- A press and release of a button registered for both: two clicks, each with
-- its PreClick (down true, then false).
function harness.pressAndRelease(button)
    for _, down in ipairs({ true, false }) do
        if button.scripts.PreClick then button.scripts.PreClick(button, "LeftButton", down) end
    end
end
local function blocked(object, action)
    if not (harness.inCombat and object:IsProtected()) then return false end
    harness.blocked[#harness.blocked + 1] = action
    return true
end
function Widget:Show()
    if blocked(self, "Show") then return end
    self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Widget:Hide()
    if blocked(self, "Hide") then return end
    self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Widget:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Widget:IsShown() return self.shown end
function Widget:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function Widget:SetText(text) self.text = text end
function Widget:SetTitle(title) self.title = title end
function Widget:GetText() return self.text end
function Widget:GetStringWidth() return #(self.text or "") * 6 end
function Widget:GetUnboundedStringWidth() return #(self.text or "") * 6 end
function Widget:SetWidth(width) if not blocked(self, "SetWidth") then self.width = width end end
function Widget:SetHeight(height) if not blocked(self, "SetHeight") then self.height = height end end
-- As in the game, a new size fires OnSizeChanged.
function Widget:SetSize(width, height)
    if blocked(self, "SetSize") then return end
    local changed = width ~= self.width or height ~= self.height
    self.width, self.height = width, height
    if changed and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, width, height) end
end
function Widget:GetSize() return self.width, self.height end
function Widget:GetWidth() return self.width end
function Widget:GetHeight() return self.height end
function Widget:SetScale(scale) self.scale = scale end
function Widget:SetEnabled(enabled) self.disabled = not enabled end
function Widget:IsEnabled() return not self.disabled end
function Widget:GetStringHeight() local _, breaks = (self.text or ""):gsub("\n", ""); return (breaks + 1) * 12 end
function Widget:SetTexture(file) self.file, self.atlas = file, nil end
function Widget:GetFrameLevel() return 1 end
function Widget:SetAtlas(atlas) self.atlas, self.file = atlas, nil end
function Widget:SetFontObject(font) self.font = font end
function Widget:SetTextColor(red, green, blue) self.color = { r = red, g = green, b = blue } end
function Widget:SetScript(name, handler) self.scripts[name] = handler end
function Widget:GetScript(name) return self.scripts[name] end
function Widget:HookScript(name, handler)
    local previous = self.scripts[name]
    self.scripts[name] = previous and function(...) previous(...); handler(...) end or handler
end
function Widget:SetChecked(checked) self.checked = checked and true or false end
function Widget:GetChecked() return self.checked end
function Widget:Click() if self.kind == "CheckButton" then self.checked = not self.checked end; self.scripts.OnClick(self) end
function Widget:LockHighlight() self.highlightLocked = true end
function Widget:UnlockHighlight() self.highlightLocked = false end
function Widget:SetVerticalScroll(offset) self.scroll = offset end
function Widget:RegisterEvent(event) self.events[event] = true end
function Widget:UnregisterEvent(event) self.events[event] = nil end
function Widget:CreateFontString(_, _, font)
    local fontString = widget("FontString", self)
    fontString.font = font
    return fontString
end
function Widget:CreateTexture() return widget("Texture", self) end
function Widget:GetPortrait() return self.PortraitContainer.portrait end
function Widget:SetPortraitToAsset(file) self.PortraitContainer.portrait:SetTexture(file) end
function Widget:SetAllPoints(region) if not blocked(self, "SetAllPoints") then self.allPointsTo = region end end
function Widget:AddMaskTexture(mask) self.mask = mask end
function Widget:GetChildren() return unpack(self.children) end

CreateFrame = function(kind, name, parent, template)
    local frame = widget(kind, parent)
    frame.template = template
    if template == "UICheckButtonTemplate" then frame.Text = frame:CreateFontString() end
    if template == "InsetFrameTemplate" then frame.Bg = frame:CreateTexture() end
    if template == "PortraitFrameTemplate" then
        frame.PortraitContainer = widget("Frame", frame)
        frame.PortraitContainer.portrait = frame.PortraitContainer:CreateTexture()
        frame.PortraitContainer.CircleMask = widget("MaskTexture", frame.PortraitContainer)
    end
    if template == "MinimalSliderWithSteppersTemplate" then harness.sliderWithSteppers(frame) end
    if template == "PanelResizeButtonTemplate" then harness.resizeGrip(frame) end
    if name then _G[name] = frame; frame.globalName = name end
    frames[#frames + 1] = frame
    return frame
end
CreateFramePool = function(kind, parent, _, _, _, postCreate)
    local active, inactive = {}, {}
    local pool = {}
    function pool:Acquire()
        local frame = table.remove(inactive)
        if not frame then
            frame = CreateFrame(kind, nil, parent)
            postCreate(frame)
        end
        frame.shown = false
        active[#active + 1] = frame
        return frame
    end
    function pool:ReleaseAll()
        for _, frame in ipairs(active) do frame.shown = false; inactive[#inactive + 1] = frame end
        active = {}
    end
    function pool:EnumerateActive()
        local index = 0
        return function() index = index + 1; return active[index] end
    end
    pool.active = function() return active end
    return pool
end
UIParent = widget("Frame")
UIParent.width, UIParent.height = 1920, 1080
GetScreenWidth = function() return 1600 end
-- Every widget sits at the screen's left edge unless a test moves it.
function Widget:GetLeft() return 0 end
function Widget:GetRight() return 30 end
UISpecialFrames = {}
-- The game's tab helpers: which tab is picked, and the tabs' look for it.
PanelTemplates_SetNumTabs = function(frame, numTabs) frame.numTabs = numTabs end
PanelTemplates_TabResize = function() end
PanelTemplates_SetTab = function(frame, selectedTab)
    frame.selectedTab = selectedTab
    for index = 1, frame.numTabs do _G[frame.globalName .. "Tab" .. index].selected = index == selectedTab end
end
Minimap = widget("Frame")
function Minimap:GetWidth() return 140 end
function Minimap:GetEffectiveScale() return 1 end
function Minimap:GetCenter() return 500, 500 end
WorldMapFrame = widget("Frame")
WorldMapFrame.shown = false
QuestMapFrame = widget("Frame", WorldMapFrame)
harness.questLogFocused = true
function WorldMapFrame:IsQuestFocused() return harness.questLogFocused end
-- The game's controller navigation: where the D-pad starts, and jumps.
SMART_NAV_INPUT_DIRECTION = { RIGHT = { x = 1, y = 0, dirKey = "right" } }
SmartNavigation_AddJumpNavigationOverride = function(button, direction, overrideButton)
    button["smartNavigationOverride-" .. direction.dirKey] = overrideButton
end
SmartNavigation = { SetTargetButtonForFrame = function(_, frame, button) harness.navigationTarget = { frame, button } end }
C_SuperTrack = {
    GetSuperTrackedQuestID = function() return harness.focusedQuestID or 0 end,
    SetSuperTrackedQuestID = function(questID) harness.focusedQuestID = questID end,
    SetSuperTrackedUserWaypoint = function(tracked) harness.pinTracked = tracked end,
}
UiMapPoint = { CreateFromCoordinates = function(mapID, x, y) return { uiMapID = mapID, x = x, y = y } end }
PlaySound = function() end
SOUNDKIT = {}
harness.inCombat = false
InCombatLockdown = function() return harness.inCombat end
function Widget:IsForbidden() return false end
function Widget:GetNormalTexture() return self.normalTexture end
function Widget:SetNormalTexture(file) self.normalTexture = widget("Texture", self); self.normalTexture.file = file end
harness.cursor = { 0, 0 }
GetCursorPosition = function() return harness.cursor[1], harness.cursor[2] end
function Widget:SetPoint(point, relativeTo, relativePoint, x, y)
    if not blocked(self, "SetPoint") then self.point = { point, relativeTo, relativePoint, x, y } end
end
function Widget:ClearAllPoints() if not blocked(self, "ClearAllPoints") then self.point = nil end end
-- The override bindings: key -> { owner = the frame that set it, buttonName = the button it clicks }.
harness.bindings = {}
local function blockedInCombat(action)
    if not harness.inCombat then return false end
    harness.blocked[#harness.blocked + 1] = action
    return true
end
local function clearBindings(owner)
    for key, binding in pairs(harness.bindings) do
        if binding.owner == owner then harness.bindings[key] = nil end
    end
end
SetOverrideBindingClick = function(owner, _, key, buttonName)
    if not blockedInCombat("SetOverrideBindingClick") then harness.bindings[key] = { owner = owner, buttonName = buttonName } end
end
ClearOverrideBindings = function(owner)
    if not blockedInCombat("ClearOverrideBindings") then clearBindings(owner) end
end
-- The game's secure wraps (SecureHandlers.lua:267-290 and 602, forever branch): the
-- snippet runs before the frame's own click, in a fight only on an explicitly
-- protected frame, and there its owner (the header) clears its bindings, in a fight too.
SecureHandlerWrapScript = function(frame, script, header, preBody)
    assert(not harness.inCombat, "SecureHandlerWrapScript in a fight")
    assert(select(2, header:IsProtected()), "Header frame must be explicitly protected")
    local ownScript = frame.scripts[script]
    frame.scripts[script] = function(self, ...)
        if not harness.inCombat or select(2, self:IsProtected()) then
            local snippet = assert(loadstring(preBody))
            setfenv(snippet, { owner = { ClearBindings = function() clearBindings(header) end } })
            if snippet() == false then return end
        end
        if ownScript then ownScript(self, ...) end
    end
end
function Widget:GetName() return self.globalName end
function Widget:SetAttribute(name, value) self.attributes = self.attributes or {}; self.attributes[name] = value end
-- A controller button pressed: it clicks the button bound to it, if any; the
-- secure Reload's own click runs its /reload macro (counted in harness.reloads).
harness.reloads = 0
function harness.pressKey(key)
    local binding = harness.bindings[key]
    if not binding then return end
    local button = _G[binding.buttonName]
    if button.scripts.PreClick then button.scripts.PreClick(button, "LeftButton", false) end
    if button.scripts.OnClick then
        button.scripts.OnClick(button, "LeftButton", false)
    elseif button.attributes and button.attributes.macrotext == "/reload" then
        harness.reloads = harness.reloads + 1
    end
end
function Widget:SetFocus() self.focused = true end
function Widget:ClearFocus() self.focused = false end
function Widget:GetPoint() if self.point then return unpack(self.point) end end
-- As in the game, a stop after moving or sizing anchors the frame again, to the
-- screen point closest to it (harness.anchorAfterStop, when a test sets one).
function Widget:StopMovingOrSizing() if harness.anchorAfterStop then self:SetPoint(unpack(harness.anchorAfterStop)) end end
-- The game's resize grip (PanelResizeButtonMixin, SharedUIPanelTemplates.lua:1635,
-- forever branch): letting go asks its window's onResizeStopCallback, stops the
-- sizing if it says so, then calls the grip's resizeStoppedCallback.
function harness.resizeGrip(grip)
    function grip:Init(target) self.target = target end
    function grip:OnMouseUp()
        local target = self.target
        if target.onResizeStopCallback == nil or target.onResizeStopCallback(self) then target:StopMovingOrSizing() end
        if self.resizeStoppedCallback ~= nil then self.resizeStoppedCallback(self.target) end
    end
end

function harness.fire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
    end
end
C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
function harness.runTimers()
    while #timers > 0 do table.remove(timers, 1)() end
end

-- Quest log title buttons, as the game's pool hands them out.
local function fontString(maxCharactersPerLine)
    local text
    return {
        SetText = function(_, value) text = value end,
        GetText = function() return text end,
        -- One line per maxCharactersPerLine characters, tags' color codes included.
        GetNumLines = function() return math.max(1, math.ceil(#(text or "") / maxCharactersPerLine)) end,
    }
end
local function titleButton(questID, title, maxCharactersPerLine)
    local button = { questID = questID, Text = fontString(maxCharactersPerLine or 200), scripts = {} }
    function button:IsShown() return true end
    button.Text:SetText(title)
    function button:HookScript(name, handler)
        local previous = self.scripts[name]
        self.scripts[name] = previous and function(...) previous(...); handler(...) end or handler
    end
    function button:Enter()
        GameTooltip.owner = self
        harness.tooltipLines = {}
        if self.scripts.OnEnter then self.scripts.OnEnter(self) end
    end
    return button
end
harness.buttons = {}
function harness.showLog(entries)
    harness.buttons = {}
    for _, entry in ipairs(entries) do
        local button = titleButton(entry[1], entry[2], entry[3])
        button.layoutIndex = #harness.buttons + 1
        harness.buttons[#harness.buttons + 1] = button
    end
    harness.hooks.QuestLogQuests_Update()
end
QuestScrollFrame = { titleFramePool = { EnumerateActive = function()
    local index = 0
    return function() index = index + 1; return harness.buttons[index] end
end } }

GameTooltip = {
    GetOwner = function(self) return self.owner end,
    SetOwner = function(self, owner, anchor) self.owner = owner; self.anchor = anchor; harness.tooltipLines = {} end,
    SetText = function(_, text) harness.tooltipLines = { text } end,
    AddLine = function(_, text) harness.tooltipLines[#harness.tooltipLines + 1] = text end,
    Show = function() end,
    Hide = function() end,
    SetItemByID = function(_, itemID) harness.tooltipLines = { "Item " .. itemID } end,
}
-- A faction's name, and the player's standing with it when a test sets one
-- (harness.standings: reaction, currentStanding, currentReactionThreshold,
-- nextReactionThreshold, isWatched).
harness.factionNames, harness.standings = {}, {}
C_Reputation = { GetFactionDataByID = function(factionID)
    if not harness.factionNames[factionID] then return nil end
    local faction = { name = harness.factionNames[factionID] }
    for key, value in pairs(harness.standings[factionID] or {}) do faction[key] = value end
    return faction
end }
REPUTATION_PROGRESS_FORMAT = "%s / %s"
FACTION_STANDING_LABEL5, FACTION_STANDING_LABEL6 = "Friendly", "Honored"
GetText = function(token) return _G[token] end
UnitSex = function() return 2 end
CreateAtlasMarkup = function(atlas, width, height) return ("|A:%s:%d:%d|a"):format(atlas, width, height) end
local function factionColor(code)
    return { WrapTextInColorCode = function(_, text) return "|cff" .. code .. text .. "|r" end }
end
FACTION_BAR_COLORS = {}
for reaction = 1, 8 do FACTION_BAR_COLORS[reaction] = factionColor(reaction >= 5 and "00991a" or "ff0000") end
C_Item = {
    GetItemIconByID = function(itemID) return "icon" .. itemID end,
    GetItemInfo = function(itemID) return "Item " .. itemID, "item:" .. itemID end,
}
harness.linked = {}
HandleModifiedItemClick = function(link) harness.linked[#harness.linked + 1] = link end
-- The game's: commas every 3 digits (no sign handling).
FormatLargeNumber = function(amount)
    local text = tostring(amount)
    while true do
        local changed
        text, changed = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
        if changed == 0 then return text end
    end
end
BreakUpLargeNumbers = FormatLargeNumber
GetMoneyString = function(money) return money .. "c" end
RED_FONT_COLOR = { WrapTextInColorCode = function(_, text) return "|cffff2020" .. text .. "|r" end }
ITEM_QUALITY_COLORS = {}
for quality = 0, 5 do ITEM_QUALITY_COLORS[quality] = { r = quality / 5, g = 1, b = 1 } end
HIGHLIGHT_FONT_COLOR = { r = 1, g = 1, b = 1 }
NORMAL_FONT_COLOR = { GetRGB = function() return 1, 0.82, 0 end }
QuestDifficultyColors = { trivial = { r = 0.5, g = 0.5, b = 0.5 }, standard = { r = 1, g = 0.82, b = 0 } }
-- Grey 6 or more levels below the player, as a stand-in for the game's rule.
GetQuestDifficultyColor = function(level)
    return level <= harness.level - 6 and QuestDifficultyColors.trivial or QuestDifficultyColors.standard
end
C_QuestLog = {
    IsQuestFlaggedCompleted = function(questID) return harness.done[questID] == true end,
    IsComplete = function(questID) return harness.complete[questID] == true end,
    GetTitleForQuestID = function(questID) return harness.titles[questID] end,
    GetNumQuestLogEntries = function() return #harness.log end,
    GetInfo = function(index) return harness.log[index] and { questID = harness.log[index], isHeader = false } end,
}
C_Map = {
    GetAreaInfo = function(areaID) return harness.areaNames[areaID] end,
    CanSetUserWaypointOnMap = function(mapID) return mapID ~= harness.instanceMapID end,
    SetUserWaypoint = function(point) harness.pin = point end,
}
-- A post-hook on a global function (kept in harness.hooks) or on a table's method.
hooksecurefunc = function(target, name, hook)
    if type(target) == "string" then target, name, hook = harness.hooks, target, name end
    local previous = target[name]
    target[name] = previous and function(...) previous(...); hook(...) end or hook
end
-- The game's slider with steppers: its labels, its value, and its arrows,
-- which move it a step and tell the callback.
MinimalSliderWithSteppersMixin = {
    Label = { Left = 1, Right = 2 },
    Event = { OnValueChanged = "OnValueChanged" },
}
CreateMinimalSliderFormatter = function(_, value)
    if type(value) == "function" then return value end
    return function() return value end
end
function harness.sliderWithSteppers(frame)
    frame.LeftText, frame.RightText = frame:CreateFontString(), frame:CreateFontString()
    frame.Labels = { frame.LeftText, frame.RightText }
    frame.Slider = CreateFrame("Slider", nil, frame)
    frame.Back, frame.Forward = CreateFrame("Button", nil, frame), CreateFrame("Button", nil, frame)
    local function setValue(value, notify)
        frame.Slider.value = math.max(frame.minValue, math.min(frame.maxValue, value))
        for labelID, formatter in pairs(frame.formatters) do frame.Labels[labelID]:SetText(formatter(frame.Slider.value)) end
        if notify and frame.onValueChanged then frame.onValueChanged(frame.callbackOwner, frame.Slider.value) end
    end
    function frame.Slider:GetValue() return self.value end
    function frame:SetValue(value) setValue(value, true) end
    function frame:Init(value, minValue, maxValue, _, formatters)
        frame.minValue, frame.maxValue, frame.formatters = minValue, maxValue, formatters
        setValue(value, false)
    end
    function frame:RegisterCallback(_, callback, owner) frame.onValueChanged, frame.callbackOwner = callback, owner end
    frame.Back:SetScript("OnClick", function() setValue(frame.Slider.value - 1, true) end)
    frame.Forward:SetScript("OnClick", function() setValue(frame.Slider.value + 1, true) end)
end
-- The game's Settings API: enough to register the Options page, its sliders
-- (harness.sliders, by label: range and value label), each setting's callback
-- (harness.settingChanged(variable, value) sets it and runs it), and which page opens.
harness.sliders, harness.settingCallbacks, harness.settingTables = {}, {}, {}
function harness.settingChanged(variable, value)
    local setting = harness.settingTables[variable]
    setting.table[setting.key] = value
    harness.settingCallbacks[variable]()
end
-- SettingsGroup.lua: the Open button on its row page
CreateSettingsButtonInitializer = function(name, buttonText, buttonClick) return { name = name, buttonText = buttonText, buttonClick = buttonClick } end
Settings = {
    VarType = { Boolean = "boolean", Number = "number" },
    RegisterVerticalLayoutCategory = function(name) return { GetID = function() return name end } end,
    RegisterAddOnSetting = function(_, variable, variableKey, variableTable, _, label)
        harness.settingTables[variable] = { key = variableKey, table = variableTable }
        return { label = label }
    end,
    CreateCheckbox = function() end,
    CreateSliderOptions = function(minValue, maxValue)
        local options = { minValue = minValue, maxValue = maxValue }
        function options:SetLabelFormatter(_, formatter) self.formatter = formatter end
        return options
    end,
    CreateSlider = function(_, setting, options) harness.sliders[setting.label] = options end,
    SetOnValueChangedCallback = function(variable, callback) harness.settingCallbacks[variable] = callback end,
    -- SettingsGroup.lua: the page goes under its system's row
    RegisterVerticalLayoutSubcategory = function(row, name)
        local category, layout = Settings.RegisterVerticalLayoutCategory(name)
        category.row = row
        return category, layout
    end,
    RegisterInitializer = function() end,
    RegisterAddOnCategory = function() end,
    OpenToCategory = function(categoryID) harness.openedOptions = categoryID end,
}
UnitFactionGroup = function() return harness.faction end
UnitClass = function() return "Warrior", harness.class end
UnitRace = function() return "Race", "Race", harness.raceID or 1 end
UnitLevel = function() return harness.level end
GetRealZoneText = function() return harness.zone end
SlashCmdList = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) harness.chat[#harness.chat + 1] = message end }

-- QuestieDB as Tales reads it (LibQuestieDB, contract 4), from harness.questieDB:
-- quests [id] = { starters = { npcIDs, objectIDs }, zone, races = mask,
-- breadcrumbFor = questID }, npcs and objects
-- [id] = { spawns = { [areaID] = { { x, y } } }, zone, friendly = "A"|"H"|"AH" },
-- areas and overrides [areaID] = uiMapID, as Lua source like QuestieDB keeps them.
local function luaSource(list)
    local parts = {}
    for key, value in pairs(list) do parts[#parts + 1] = "[" .. key .. "] = " .. value end
    return "return { " .. table.concat(parts, ", ") .. " }"
end
local function field(kind, name)
    return function(id)
        local entry = harness.questieDB[kind][id]
        return entry and entry[name]
    end
end
LibQuestieDB = {
    RequireContract = function(required) return required <= harness.questieDB.contract end,
    Quest = { startedBy = field("quests", "starters"), zoneOrSort = field("quests", "zone"),
        requiredRaces = field("quests", "races"), breadcrumbForQuestId = field("quests", "breadcrumbFor") },
    Enum = { raceMaskById = { [1] = 1, [2] = 2, [6] = 32, [96] = 8589934592 } },
    Npc = { spawns = field("npcs", "spawns"), zoneID = field("npcs", "zone"), friendlyToFaction = field("npcs", "friendly") },
    Object = { spawns = field("objects", "spawns"), zoneID = field("objects", "zone") },
    Support = { Get = function(moduleName)
        if moduleName ~= "ZoneDB" then return nil end
        return { private = { areaIdToUiMapId = luaSource(harness.questieDB.areas),
            areaIdToUiMapIdOverride = luaSource(harness.questieDB.overrides) } }
    end },
}

-- givers { [questID] = { uiMapID, x, y } } as QuestieDB data: one giver per
-- quest (its NPC ID the quest's), friendly to both factions, in an area with
-- the map's own ID.
function harness.questieDBFrom(givers)
    local data = { contract = 4, quests = {}, npcs = {}, objects = {}, areas = {}, overrides = {} }
    for questID, giver in pairs(givers) do
        data.quests[questID] = { starters = { { questID } } }
        data.npcs[questID] = { spawns = { [giver[1]] = { { giver[2] * 100, giver[3] * 100 } } }, friendly = "AH" }
        data.areas[giver[1]] = giver[1]
    end
    return data
end

-- Loads the addon's files in .toc order with the given tales (and quest
-- rewards, givers and dungeon quests), then logs in.
function harness.login(taleList, faction, class, questRewards, questGivers, dungeonQuests)
    harness.faction, harness.class = faction, class
    harness.questieDB = harness.questieDBFrom(questGivers or {})
    local addon = {}
    for line in io.lines("Tales.toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then assert(loadfile(line))("Tales", addon) end
    end
    addon.TaleList = taleList
    addon.QuestRewards = questRewards or {}
    addon.DungeonQuests = dungeonQuests or {}
    harness.fire("ADDON_LOADED", "Tales")
    harness.fire("PLAYER_LOGIN")
    return addon
end

return harness
