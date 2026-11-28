-- Where a quest's giver stands, read from QuestieDB through its public API
-- (LibQuestieDB) when it's asked for, so every QuestieDB update reaches Tales.
local _, addon = ...

local QuestGivers = {}
addon.QuestGivers = QuestGivers

-- The LibQuestieDB API version this file is written for.
local QUESTIEDB_CONTRACT = 4

local questieDB       -- LibQuestieDB once it agrees to QUESTIEDB_CONTRACT, false if it doesn't
local uiMapOfArea     -- QuestieDB's areaID -> uiMapID list, read on first use

local function QuestieDB()
    if questieDB == nil then
        local library = LibQuestieDB
        questieDB = library and library.RequireContract(QUESTIEDB_CONTRACT) and library or false
    end
    return questieDB or nil
end

-- The game's map for one of QuestieDB's areas, nil for none (0 is QuestieDB's
-- "don't show"). Its list and the overrides that win over it are kept as Lua source.
local function UiMapOf(areaID)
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
local function PlaceIn(spawns, areaID)
    local uiMapID = spawns[areaID] and UiMapOf(areaID)
    if not uiMapID then return nil end
    for _, point in ipairs(spawns[areaID]) do
        if point[1] >= 0 and point[2] >= 0 then
            return { uiMapID = uiMapID, x = point[1] / 100, y = point[2] / 100 }
        end
    end
end

-- A giver's place: the zone it's said to stand in, then the quest's own zone,
-- then its other areas in a fixed order.
local function SpawnPlace(spawns, giverZone, questZone)
    if not spawns then return nil end
    local place = giverZone and PlaceIn(spawns, giverZone)
    if not place and questZone and questZone > 0 then place = PlaceIn(spawns, questZone) end
    if place then return place end
    local areaIDs = {}
    for areaID in pairs(spawns) do areaIDs[#areaIDs + 1] = areaID end
    table.sort(areaIDs)
    for _, areaID in ipairs(areaIDs) do
        place = PlaceIn(spawns, areaID)
        if place then return place end
    end
end

-- Where the quest's giver stands: { uiMapID, x, y } with x and y from 0 to 1,
-- nil when QuestieDB isn't there or has no place for it. Givers friendly to
-- the player's faction first, then objects, then the other givers.
function QuestGivers.Place(questID)
    local database = QuestieDB()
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
    for _, npcID in ipairs(friendlyGivers) do
        local place = SpawnPlace(database.Npc.spawns(npcID), database.Npc.zoneID(npcID), questZone)
        if place then return place end
    end
    for _, objectID in ipairs(startedBy[2] or {}) do
        local place = SpawnPlace(database.Object.spawns(objectID), database.Object.zoneID(objectID), questZone)
        if place then return place end
    end
    for _, npcID in ipairs(otherGivers) do
        local place = SpawnPlace(database.Npc.spawns(npcID), database.Npc.zoneID(npcID), questZone)
        if place then return place end
    end
end
