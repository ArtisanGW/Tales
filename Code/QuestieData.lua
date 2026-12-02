-- What QuestieDB knows of a quest: where its giver stands, the quest a
-- breadcrumb leads to, and the races that can take it. Read through its
-- public API (LibQuestieDB) when it's asked for, so every QuestieDB update
-- reaches Tales.
local _, addon = ...

local QuestieData = {}
addon.QuestieData = QuestieData

-- The LibQuestieDB API version this file is written for.
local QUESTIEDB_CONTRACT = 4

local questieDB       -- LibQuestieDB once it agrees to QUESTIEDB_CONTRACT, false if it doesn't
local uiMapOfArea     -- QuestieDB's areaID -> uiMapID list, read on first use

-- LibQuestieDB, or nil when it isn't there or doesn't agree to QUESTIEDB_CONTRACT.
local function getQuestieDB()
    if questieDB == nil then
        local library = LibQuestieDB
        questieDB = library and library.RequireContract(QUESTIEDB_CONTRACT) and library or false
    end
    return questieDB or nil
end

-- The game's map for one of QuestieDB's areas, nil for none (0 is QuestieDB's
-- "don't show"). Its list and the overrides that win over it are kept as Lua source.
local function uiMapOf(areaID)
    if not uiMapOfArea then
        uiMapOfArea = {}
        local zones = questieDB.Support.Get("ZoneDB")
        local lists = zones and zones.private or {}
        for _, listName in ipairs({ "areaIdToUiMapId", "areaIdToUiMapIdOverride" }) do
            local list = lists[listName]
            if type(list) == "string" then list = loadstring(list)() end
            for area, uiMapID in pairs(list or {}) do uiMapOfArea[area] = uiMapID end
        end
    end
    local uiMapID = uiMapOfArea[areaID]
    if uiMapID and uiMapID > 0 then return uiMapID end
end

-- The first spawn point in the area that has a map, nil for none ((-1, -1) is
-- inside an instance).
local function placeIn(spawns, areaID)
    local uiMapID = spawns[areaID] and uiMapOf(areaID)
    if not uiMapID then return nil end
    for _, point in ipairs(spawns[areaID]) do
        if point[1] >= 0 and point[2] >= 0 then
            return { uiMapID = uiMapID, x = point[1] / 100, y = point[2] / 100 }
        end
    end
end

-- A giver's place: the zone it's said to stand in, then the quest's own zone,
-- then its other areas in a fixed order.
local function spawnPlace(spawns, giverZone, questZone)
    if not spawns then return nil end
    local place = giverZone and placeIn(spawns, giverZone)
    if not place and questZone and questZone > 0 then place = placeIn(spawns, questZone) end
    if place then return place end
    local areaIDs = {}
    for areaID in pairs(spawns) do areaIDs[#areaIDs + 1] = areaID end
    table.sort(areaIDs)
    for _, areaID in ipairs(areaIDs) do
        place = placeIn(spawns, areaID)
        if place then return place end
    end
end

-- The place of the first giver in giverIDs that has one. givers: QuestieDB's
-- Npc or Object table.
local function firstGiverPlace(giverIDs, givers, questZone)
    for _, giverID in ipairs(giverIDs) do
        local place = spawnPlace(givers.spawns(giverID), givers.zoneID(giverID), questZone)
        if place then return place end
    end
end

-- Where the quest's giver stands: { uiMapID, x, y } with x and y from 0 to 1,
-- nil when QuestieDB isn't there or has no place for it. Givers friendly to
-- the player's faction first, then objects, then the other givers.
function QuestieData.Place(questID)
    local database = getQuestieDB()
    local startedBy = database and database.Quest.startedBy(questID)
    if not startedBy then return nil end
    local questZone = database.Quest.zoneOrSort(questID)
    local factionLetter = UnitFactionGroup("player") == "Horde" and "H" or "A"
    local friendlyGivers, otherGivers = {}, {}
    for _, npcID in ipairs(startedBy[1] or {}) do
        local friendlyTo = database.Npc.friendlyToFaction(npcID)
        local list = (friendlyTo and friendlyTo:find(factionLetter)) and friendlyGivers or otherGivers
        list[#list + 1] = npcID
    end
    return firstGiverPlace(friendlyGivers, database.Npc, questZone)
        or firstGiverPlace(startedBy[2] or {}, database.Object, questZone)
        or firstGiverPlace(otherGivers, database.Npc, questZone)
end

-- The quest this breadcrumb leads to, nil when it isn't one (or QuestieDB isn't there).
function QuestieData.BreadcrumbTarget(questID)
    local database = getQuestieDB()
    return database and database.Quest.breadcrumbForQuestId(questID)
end

-- The player's race can take the quest: QuestieDB's race mask has the
-- player's race bit (no mask or 0: any race). true when QuestieDB isn't
-- there or doesn't know the race. The masks go past 32 bits, so no bit.band.
function QuestieData.ForPlayerRace(questID)
    local database = getQuestieDB()
    local races = database and database.Quest.requiredRaces(questID)
    if not races or races == 0 then return true end
    local _, _, raceID = UnitRace("player")
    local raceBit = database.Enum.raceMaskById[raceID]
    if not raceBit then return true end
    return math.floor(races / raceBit) % 2 == 1
end
