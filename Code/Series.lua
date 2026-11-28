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

-- Fewer steps than the Fewest steps option: in the window's Short tab.
function Series.IsShort(series)
    return #series.steps < addon.Settings.Get().fewestSteps
end

-- Only the series this character can do, and the short ones only while
-- Hide short series is off. A quest in several of them belongs to the longest
-- one. Built again when either option changes.
function Series.Build()
    local playerFaction = UnitFactionGroup("player")
    local _, playerClass = UnitClass("player")
    local hideShort = addon.Settings.Get().hideShort
    placeOfQuest, seriesForPlayer = {}, {}
    for _, series in ipairs(addon.SeriesList) do
        if isForPlayer(series, playerFaction, playerClass) and not (hideShort and Series.IsShort(series)) then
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

-- One of its quests has the game's Dungeon tag (addon.DungeonQuests).
function Series.IsDungeon(series)
    for _, step in ipairs(series.steps) do
        for _, questID in ipairs(step) do
            if addon.DungeonQuests[questID] then return true end
        end
    end
    return false
end

-- Status (by length) -> the item quality whose color it gets.
local STATUS_QUALITY = { trivial = 1, routine = 2, immersive = 3, epic = 4, legendary = 5 }
Series.STATUS_LABEL = { trivial = "Trivial", routine = "Routine", immersive = "Immersive", epic = "Epic", legendary = "Legendary" }

function Series.StatusColor(series)
    return ITEM_QUALITY_COLORS[STATUS_QUALITY[series.status]]
end

-- A step's rewards in the rewards list (addon.QuestRewards): a step with
-- several quests counts the first one the list has.
local function stepRewards(step)
    for _, questID in ipairs(step) do
        if addon.QuestRewards[questID] then return addon.QuestRewards[questID] end
    end
end

-- A series' rewards: the XP and money of all its steps, each item with its
-- step (choices: how many the step offers to pick from), and the reputation
-- by faction, most first, with what the steps not done yet still give
-- (amountLeft).
function Series.Rewards(series, inLog)
    local rewards = { xp = 0, money = 0, items = {}, reputation = {} }
    local reputationByFaction, reputationLeftByFaction = {}, {}
    for stepNumber, step in ipairs(series.steps) do
        local quest = stepRewards(step)
        if quest then
            local stepDone = Series.StepState(step, inLog) == "done"
            rewards.xp = rewards.xp + (quest.xp or 0)
            rewards.money = rewards.money + (quest.money or 0)
            for _, item in ipairs(quest.items or {}) do
                rewards.items[#rewards.items + 1] = { itemID = item[1], count = item[2], step = stepNumber }
            end
            for _, item in ipairs(quest.choices or {}) do
                rewards.items[#rewards.items + 1] = { itemID = item[1], count = item[2], step = stepNumber, choices = #quest.choices }
            end
            for _, gain in ipairs(quest.reputation or {}) do
                local factionID, amount = gain[1], gain[2]
                reputationByFaction[factionID] = (reputationByFaction[factionID] or 0) + amount
                if not stepDone then
                    reputationLeftByFaction[factionID] = (reputationLeftByFaction[factionID] or 0) + amount
                end
            end
        end
    end
    for factionID, amount in pairs(reputationByFaction) do
        rewards.reputation[#rewards.reputation + 1] =
            { factionID = factionID, amount = amount, amountLeft = reputationLeftByFaction[factionID] or 0 }
    end
    table.sort(rewards.reputation, function(first, second)
        if first.amount ~= second.amount then return first.amount > second.amount end
        return first.factionID < second.factionID
    end)
    return rewards
end

-- One of its steps gives reputation with the faction.
function Series.GivesReputation(series, factionID)
    for _, step in ipairs(series.steps) do
        local quest = stepRewards(step)
        for _, gain in ipairs(quest and quest.reputation or {}) do
            if gain[1] == factionID and gain[2] > 0 then return true end
        end
    end
    return false
end

-- The factions the quest rewards give reputation with, listed once.
local rewardFactionIDs
local function factionsInRewards()
    if rewardFactionIDs then return rewardFactionIDs end
    local seen = {}
    rewardFactionIDs = {}
    for _, quest in pairs(addon.QuestRewards) do
        for _, gain in ipairs(quest.reputation or {}) do
            if not seen[gain[1]] then
                seen[gain[1]] = true
                rewardFactionIDs[#rewardFactionIDs + 1] = gain[1]
            end
        end
    end
    return rewardFactionIDs
end

-- The faction the player shows as an experience bar (the game's Reputation
-- pane), when a quest reward gives reputation with it; else nil.
function Series.WatchedFactionID()
    for _, factionID in ipairs(factionsInRewards()) do
        local faction = C_Reputation.GetFactionDataByID(factionID)
        if faction and faction.isWatched then return factionID end
    end
end

local EXALTED = 8

-- The player's standing with the faction, from the game: reaction (1 Hated
-- to 8 Exalted; capped at Exalted), the reputation into it (value) and its
-- bar's size, as the game's Reputation pane shows them; nil when the game
-- has none.
function Series.Standing(factionID)
    local faction = C_Reputation.GetFactionDataByID(factionID)
    if not (faction and faction.reaction and faction.nextReactionThreshold) then return nil end
    return {
        reaction = faction.reaction,
        capped = faction.reaction >= EXALTED,
        value = faction.currentStanding - faction.currentReactionThreshold,
        size = faction.nextReactionThreshold - faction.currentReactionThreshold,
    }
end

-- The next standing up (its reaction) when gain reaches it, else nil. Only
-- the next one: a gain past it still names that one.
function Series.StandingReached(standing, gain)
    if not standing or standing.capped or gain <= 0 then return nil end
    if standing.value + gain >= standing.size then return standing.reaction + 1 end
end

-- Where the series goes on: its next step's quest when it's in the log, else
-- where that step's quest giver stands, from QuestieDB (addon.QuestGivers).
-- nil when it's done, or QuestieDB has no place the game can pin.
function Series.NextPlace(series, info, inLog)
    local step = info.nextStep and series.steps[info.nextStep]
    if not step then return nil end
    for _, questID in ipairs(step) do
        if inLog[questID] then return { questID = questID } end
    end
    for _, questID in ipairs(step) do
        local place = addon.QuestGivers.Place(questID)
        if place and C_Map.CanSetUserWaypointOnMap(place.uiMapID) then
            place.name = Series.QuestName(series, questID)
            return place
        end
    end
end

-- With the Waypoint UI pin option on and the Waypoint UI addon loaded, the
-- pin through its API (WaypointUIAPI; x and y from 0 to 100): it sets and
-- tracks the game's map pin itself, its beam named after the quest. Its
-- sound is left out, Tales plays the game's. false when it isn't there or
-- didn't take it (an error goes to the game's error handler).
local function ShowWithWaypointUI(place)
    local navigation = WaypointUIAPI and WaypointUIAPI.Navigation
    if not (addon.Settings.Get().waypointUIPin and navigation and navigation.NewUserNavigation) then return false end
    local ok, result = pcall(navigation.NewUserNavigation, { name = place.name, mapID = place.uiMapID,
        x = place.x * 100, y = place.y * 100, stripCoordinates = true, suppressAudio = true })
    if not ok then geterrorhandler()(result) end
    return ok and result ~= nil
end

-- The game's own guidance to the place: its quest focused, or its map pin
-- set and tracked (the arrow on screen), as a Ctrl-click on the map does.
function Series.ShowPlace(place)
    if place.questID then
        C_SuperTrack.SetSuperTrackedQuestID(place.questID)
    elseif not ShowWithWaypointUI(place) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(place.uiMapID, place.x, place.y))
        C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    end
    PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_CONTROL_CLICK)
end

-- The game's name for the faction, in the player's language.
function Series.FactionName(factionID)
    local faction = C_Reputation.GetFactionDataByID(factionID)
    return faction and faction.name or ("Faction " .. factionID)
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
