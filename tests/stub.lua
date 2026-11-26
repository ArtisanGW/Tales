-- Stand-ins for the game, enough to load Quest Series and drive its hooks.
local harness = { done = {}, log = {}, tooltipLines = {}, hooks = {} }

local function fontString(maxCharactersPerLine)
    local text
    return {
        SetText = function(self, value) text = value end,
        GetText = function() return text end,
        -- One line per maxCharactersPerLine characters, tags' color codes included.
        GetNumLines = function() return math.max(1, math.ceil(#(text or "") / maxCharactersPerLine)) end,
    }
end

local function titleButton(questID, title, maxCharactersPerLine)
    local button = { questID = questID, Text = fontString(maxCharactersPerLine or 200), scripts = {} }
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
        harness.buttons[#harness.buttons + 1] = titleButton(entry[1], entry[2], entry[3])
    end
    harness.hooks.QuestLogQuests_Update()
end

QuestScrollFrame = { titleFramePool = { EnumerateActive = function()
    local index = 0
    return function() index = index + 1; return harness.buttons[index] end
end } }
GameTooltip = {
    GetOwner = function(self) return self.owner end,
    AddLine = function(_, text) harness.tooltipLines[#harness.tooltipLines + 1] = text end,
    Show = function() end,
}
ITEM_QUALITY_COLORS = {}
for quality = 0, 5 do ITEM_QUALITY_COLORS[quality] = { r = 1, g = 1, b = 1 } end
HIGHLIGHT_FONT_COLOR = { r = 1, g = 1, b = 1 }
C_QuestLog = {
    IsQuestFlaggedCompleted = function(questID) return harness.done[questID] == true end,
    GetNumQuestLogEntries = function() return #harness.log end,
    GetInfo = function(index) return harness.log[index] and { questID = harness.log[index], isHeader = false } end,
}
hooksecurefunc = function(name, hook) harness.hooks[name] = hook end
UnitFactionGroup = function() return harness.faction end
UnitClass = function() return "Warrior", harness.class end
SlashCmdList = {}
harness.chat = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) harness.chat[#harness.chat + 1] = message end }
local eventFrame
CreateFrame = function()
    eventFrame = { RegisterEvent = function() end, SetScript = function(self, _, handler) self.onEvent = handler end }
    return eventFrame
end

-- Loads the addon's files in .toc order with the given series, then logs in.
function harness.login(seriesList, faction, class)
    harness.faction, harness.class = faction, class
    local addon = {}
    for line in io.lines("QuestSeries.toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") then assert(loadfile(line))("QuestSeries", addon) end
    end
    addon.SeriesList = seriesList
    eventFrame.onEvent(eventFrame, "PLAYER_LOGIN")
    return addon
end

return harness
