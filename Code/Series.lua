-- Which series a quest belongs to, and how far the player is in a series.
-- The series come from Data/SeriesData.lua (addon.SeriesList).
--
-- isQuestDone, QuestsInLog, StepState and Info are adapted from QuestChain by
-- Tom (GPL-3.0) (isDone, questsInLog, questState, Info.chainInfo), trimmed to
-- the WoW Forever client's C_QuestLog and to what our data knows.
local _, addon = ...
local Series = {}
addon.Series = Series

-- questID -> { series = <entry of addon.SeriesList>, step = <step number> }
local placeOfQuest = {}
local seriesForPlayer = {}

local function isForPlayer(series, playerFaction, playerClass)
    if series.faction ~= "Both" and series.faction ~= playerFaction then return false end
    if #series.classes == 0 then return true end
    for _, className in ipairs(series.classes) do
        if className == playerClass then return true end
    end
    return false
end

-- Only the series this character can do, and the Trivial ones (2 steps) only
-- with their option on. A quest in several of them belongs to the longest one.
-- Built again when the option changes.
function Series.Build()
    local playerFaction = UnitFactionGroup("player")
    local _, playerClass = UnitClass("player")
    local showTrivial = addon.Settings.Get().showTrivial
    placeOfQuest, seriesForPlayer = {}, {}
    for _, series in ipairs(addon.SeriesList) do
        if isForPlayer(series, playerFaction, playerClass) and (showTrivial or series.status ~= "trivial") then
            seriesForPlayer[#seriesForPlayer + 1] = series
            for stepNumber, step in ipairs(series.steps) do
                for _, questID in ipairs(step) do
                    local known = placeOfQuest[questID]
                    if not known or #series.steps > #known.series.steps then
                        placeOfQuest[questID] = { series = series, step = stepNumber }
                    end
                end
            end
        end
    end
end

function Series.Find(questID)
    return placeOfQuest[questID]
end

-- Every series this character can do.
function Series.ForPlayer()
    return seriesForPlayer
end

local function isQuestDone(questID)
    return C_QuestLog.IsQuestFlaggedCompleted(questID)
end

-- questID -> { complete = true when ready to turn in } for every quest in the log.
function Series.QuestsInLog()
    local inLog = {}
    for index = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and info.questID and info.questID > 0 then
            inLog[info.questID] = { complete = C_QuestLog.IsComplete(info.questID) == true }
        end
    end
    return inLog
end

-- "done", "turnin" (in the log and complete), "inlog", or nil. Any one quest
-- of a step completes it.
function Series.StepState(step, inLog)
    local state
    for _, questID in ipairs(step) do
        if isQuestDone(questID) then return "done" end
        local logged = inLog[questID]
        if logged and logged.complete then
            state = "turnin"
        elseif logged and not state then
            state = "inlog"
        end
    end
    return state
end

-- Steps done, the first step not done (nil once finished), and whether the
-- player has started it (a step done or one in the log).
function Series.Info(series, inLog)
    local info = { stepsDone = 0, started = false }
    for stepNumber, step in ipairs(series.steps) do
        local state = Series.StepState(step, inLog)
        if state == "done" then
            info.stepsDone = info.stepsDone + 1
            info.started = true
        else
            if state then info.started = true end
            info.nextStep = info.nextStep or stepNumber
        end
    end
    info.finished = info.nextStep == nil
    return info
end

-- Status (by length) -> the item quality whose color it gets.
local STATUS_QUALITY = { trivial = 1, routine = 2, immersive = 3, epic = 4, legendary = 5 }
Series.STATUS_LABEL = { trivial = "Trivial", routine = "Routine", immersive = "Immersive", epic = "Epic", legendary = "Legendary" }

function Series.StatusColor(series)
    return ITEM_QUALITY_COLORS[STATUS_QUALITY[series.status]]
end

-- The game's name for the quest (in the player's language) once it knows it,
-- else Wowhead's English one.
function Series.QuestName(series, questID)
    return C_QuestLog.GetTitleForQuestID(questID) or series.names[questID] or ("Quest " .. questID)
end

-- Where the series starts: the game's zone name. Wowhead files class series
-- under a category instead of a zone.
function Series.ZoneName(series)
    if series.zoneID > 0 then return C_Map.GetAreaInfo(series.zoneID) or "" end
    return #series.classes > 0 and "Class quests" or ""
end
