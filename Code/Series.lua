-- Which series a quest belongs to, and how far the player is in a series.
-- The series come from Data/SeriesData.lua (addon.SeriesList).
--
-- isQuestDone and questsInLog are adapted from QuestChain by Tom (GPL-3.0),
-- trimmed to the WoW Forever client's C_QuestLog.
local _, addon = ...
local Series = {}
addon.Series = Series

-- questID -> { series = <entry of addon.SeriesList>, step = <step number> }
local placeOfQuest = {}

local function isForPlayer(series, playerFaction, playerClass)
    if series.faction ~= "Both" and series.faction ~= playerFaction then return false end
    if #series.classes == 0 then return true end
    for _, className in ipairs(series.classes) do
        if className == playerClass then return true end
    end
    return false
end

-- Only the series this character can do. A quest in several of them belongs
-- to the longest one.
function Series.Build(playerFaction, playerClass)
    placeOfQuest = {}
    for _, series in ipairs(addon.SeriesList) do
        if isForPlayer(series, playerFaction, playerClass) then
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

-- Every series this character can do, once each.
function Series.ForPlayer()
    local list, seen = {}, {}
    for _, place in pairs(placeOfQuest) do
        if not seen[place.series] then
            seen[place.series] = true
            list[#list + 1] = place.series
        end
    end
    return list
end

local function isQuestDone(questID)
    return C_QuestLog.IsQuestFlaggedCompleted(questID)
end

-- questID -> true for every quest in the log (headers left out).
local function questsInLog()
    local inLog = {}
    for index = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and info.questID and info.questID > 0 then
            inLog[info.questID] = true
        end
    end
    return inLog
end

-- How many steps are done, and the first step not done (nil once all are).
-- A step is done when any one of its quests is.
function Series.Progress(series)
    local stepsDone, nextStep = 0, nil
    for stepNumber, step in ipairs(series.steps) do
        local done = false
        for _, questID in ipairs(step) do
            if isQuestDone(questID) then done = true end
        end
        if done then
            stepsDone = stepsDone + 1
        elseif not nextStep then
            nextStep = stepNumber
        end
    end
    return stepsDone, nextStep
end

-- Series started (a step done or a quest of it in the log) but not finished.
function Series.Started()
    local inLog = questsInLog()
    local started = {}
    for _, series in ipairs(Series.ForPlayer()) do
        local stepsDone, nextStep = Series.Progress(series)
        local onIt = stepsDone > 0
        for _, step in ipairs(series.steps) do
            for _, questID in ipairs(step) do
                if inLog[questID] then onIt = true end
            end
        end
        if onIt and nextStep then
            started[#started + 1] = { series = series, stepsDone = stepsDone }
        end
    end
    table.sort(started, function(first, second) return first.series.level < second.series.level end)
    return started
end
