-- Which tale a quest belongs to, and how far the player is in a tale.
-- The tales come from Data/TaleData.lua (addon.TaleList).
--
-- isQuestDone, QuestsInLog, StepState and Info are adapted from QuestChain by
-- Tom (GPL-3.0) (isDone, questsInLog, questState, Info.chainInfo), trimmed to
-- the WoW Forever client's C_QuestLog and to what our data knows.
local _, addon = ...
local Tale = {}
addon.Tale = Tale

-- questID -> { tale = <entry of addon.TaleList>, step = <step number> }
local placeOfQuest = {}
local talesForPlayer = {}

local function isForPlayer(tale, playerFaction, playerClass)
    if tale.faction ~= "Both" and tale.faction ~= playerFaction then return false end
    if #tale.classes == 0 then return true end
    for _, className in ipairs(tale.classes) do
        if className == playerClass then return true end
    end
    return false
end

-- Fewer steps than the Fewest steps option: in the window's Short tab.
function Tale.IsShort(tale)
    return #tale.steps < addon.Settings.Get().fewestSteps
end

-- Only the tales this character can do, and the short ones only while
-- Hide short tales is off. A quest in several of them belongs to the longest
-- one. Built again when either option changes.
function Tale.Build()
    local playerFaction = UnitFactionGroup("player")
    local _, playerClass = UnitClass("player")
    local hideShort = addon.Settings.Get().hideShort
    placeOfQuest, talesForPlayer = {}, {}
    for _, tale in ipairs(addon.TaleList) do
        if isForPlayer(tale, playerFaction, playerClass) and not (hideShort and Tale.IsShort(tale)) then
            talesForPlayer[#talesForPlayer + 1] = tale
            for stepNumber, step in ipairs(tale.steps) do
                for _, questID in ipairs(step) do
                    local known = placeOfQuest[questID]
                    if not known or #tale.steps > #known.tale.steps then
                        placeOfQuest[questID] = { tale = tale, step = stepNumber }
                    end
                end
            end
        end
    end
end

function Tale.Find(questID)
    return placeOfQuest[questID]
end

-- Every tale this character can do.
function Tale.ForPlayer()
    return talesForPlayer
end

local function isQuestDone(questID)
    return C_QuestLog.IsQuestFlaggedCompleted(questID)
end

-- questID -> { complete = true when ready to turn in } for every quest in the log.
function Tale.QuestsInLog()
    local inLog = {}
    for index = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and info.questID and info.questID > 0 then
            inLog[info.questID] = { complete = C_QuestLog.IsComplete(info.questID) == true }
        end
    end
    return inLog
end

-- The player can't take the quest: QuestieDB says their race can't, or it's
-- a breadcrumb to a quest already done or in the log (the game closes a
-- breadcrumb then, as when the player came by another road).
local function cannotTake(questID, inLog)
    if not addon.QuestieData.ForPlayerRace(questID) then return true end
    local target = addon.QuestieData.BreadcrumbTarget(questID)
    return target ~= nil and (isQuestDone(target) or inLog[target] ~= nil)
end

-- "done", "turnin" (in the log and complete), "inlog", "skipped" (none of
-- its quests can be taken), or nil. Any one quest of a step completes it.
function Tale.StepState(step, inLog)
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
    if state then return state end
    for _, questID in ipairs(step) do
        if not cannotTake(questID, inLog) then return nil end
    end
    return "skipped"
end

-- Steps done, the steps the player can do (stepCount: the skipped ones left
-- out), the first step neither done nor skipped (nil once finished), and
-- whether the player has started it (a step done or one in the log).
function Tale.Info(tale, inLog)
    local info = { stepsDone = 0, stepCount = #tale.steps, started = false }
    for stepNumber, step in ipairs(tale.steps) do
        local state = Tale.StepState(step, inLog)
        if state == "done" then
            info.stepsDone = info.stepsDone + 1
            info.started = true
        elseif state == "skipped" then
            info.stepCount = info.stepCount - 1
        else
            if state then info.started = true end
            info.nextStep = info.nextStep or stepNumber
        end
    end
    info.finished = info.nextStep == nil
    return info
end

-- One of its quests has the game's Dungeon tag (addon.DungeonQuests).
function Tale.IsDungeon(tale)
    for _, step in ipairs(tale.steps) do
        for _, questID in ipairs(step) do
            if addon.DungeonQuests[questID] then return true end
        end
    end
    return false
end

-- Status (by length) -> the item quality whose color it gets.
local STATUS_QUALITY = { trivial = 1, routine = 2, immersive = 3, epic = 4, legendary = 5 }
Tale.STATUS_LABEL = { trivial = "Trivial", routine = "Routine", immersive = "Immersive", epic = "Epic", legendary = "Legendary" }

function Tale.StatusColor(tale)
    return ITEM_QUALITY_COLORS[STATUS_QUALITY[tale.status]]
end

-- A step's rewards in the rewards list (addon.QuestRewards): a step with
-- several quests counts the first one the list has.
local function stepRewards(step)
    for _, questID in ipairs(step) do
        if addon.QuestRewards[questID] then return addon.QuestRewards[questID] end
    end
end

-- A tale's rewards: the XP and money of its steps (the skipped ones left
-- out), each item with its step (choices: how many the step offers to pick
-- from), and the reputation by faction, most first, with what the steps not
-- done yet still give (amountLeft).
function Tale.Rewards(tale, inLog)
    local rewards = { xp = 0, money = 0, items = {}, reputation = {} }
    local reputationByFaction, reputationLeftByFaction = {}, {}
    for stepNumber, step in ipairs(tale.steps) do
        local quest = stepRewards(step)
        local state = Tale.StepState(step, inLog)
        if quest and state ~= "skipped" then
            local stepDone = state == "done"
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
function Tale.GivesReputation(tale, factionID)
    for _, step in ipairs(tale.steps) do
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
function Tale.WatchedFactionID()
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
function Tale.Standing(factionID)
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
function Tale.StandingReached(standing, gain)
    if not standing or standing.capped or gain <= 0 then return nil end
    if standing.value + gain >= standing.size then return standing.reaction + 1 end
end

-- Where the tale goes on: its next step's quest when it's in the log, else
-- where that step's quest giver stands, from QuestieDB (addon.QuestieData).
-- nil when it's done, or QuestieDB has no place the game can pin.
function Tale.NextPlace(tale, info, inLog)
    local step = info.nextStep and tale.steps[info.nextStep]
    if not step then return nil end
    for _, questID in ipairs(step) do
        if inLog[questID] then return { questID = questID } end
    end
    for _, questID in ipairs(step) do
        local place = addon.QuestieData.Place(questID)
        if place and C_Map.CanSetUserWaypointOnMap(place.uiMapID) then
            place.name = Tale.QuestName(tale, questID)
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
function Tale.ShowPlace(place)
    if place.questID then
        C_SuperTrack.SetSuperTrackedQuestID(place.questID)
    elseif not ShowWithWaypointUI(place) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(place.uiMapID, place.x, place.y))
        C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    end
    PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_CONTROL_CLICK)
end

-- The game's name for the faction, in the player's language.
function Tale.FactionName(factionID)
    local faction = C_Reputation.GetFactionDataByID(factionID)
    return faction and faction.name or ("Faction " .. factionID)
end

-- The game's name for the quest (in the player's language) once it knows it,
-- else Wowhead's English one.
function Tale.QuestName(tale, questID)
    return C_QuestLog.GetTitleForQuestID(questID) or tale.names[questID] or ("Quest " .. questID)
end

-- Where the tale starts: the game's zone name. Wowhead files class tales
-- under a category instead of a zone.
function Tale.ZoneName(tale)
    if tale.zoneID > 0 then return C_Map.GetAreaInfo(tale.zoneID) or "" end
    return #tale.classes > 0 and "Class quests" or ""
end
