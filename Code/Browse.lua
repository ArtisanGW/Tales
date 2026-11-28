-- The window's list: the player's tales, filtered, searched and in order.
--
-- The filters are adapted from QuestChain's Browse by Tom (GPL-3.0), for what
-- our data knows: a tale's first quest level, minimum level and zone. My rep
-- is ours: it sorts the tales into tabs by the reputation they give with the
-- watched faction (Browse.TabOf).
local _, addon = ...
local Browse = {}
addon.Browse = Browse

Browse.FILTERS = {
    { key = "myLevel", label = "My level", default = true,
      tip = "Tales you can start now and that aren't grey for you, and those you've started." },
    { key = "myZone", label = "My zone", default = false, tip = "Tales that start in the zone you're in." },
    { key = "myReputation", label = "My rep", default = false,
      tip = "The tales that give reputation with the faction you show as an experience bar (Reputation pane) get their own tab, named after it." },
    { key = "dungeonsOnly", label = "Dungeons", default = false, tip = "Only the tales that go into a dungeon (the game's dungeon icon), all lengths: Fewest steps goes to 2 until it's off." },
    { key = "goldOnly", label = "Gold", default = false, tip = "Only the tales that pay more money than most tales around their level." },
    { key = "startedOnly", label = "Started", default = false, tip = "Only the tales you've started." },
    { key = "hideDone", label = "Hide done", default = true, tip = "Hide the tales you've finished." },
}

-- A filter's saved value, or its default.
function Browse.FilterOn(savedFilters, key)
    if savedFilters[key] ~= nil then return savedFilters[key] end
    for _, filter in ipairs(Browse.FILTERS) do
        if filter.key == key then return filter.default end
    end
end

-- Grey for the player, by the game's own quest colors.
local function isGrey(level)
    return GetQuestDifficultyColor(level) == QuestDifficultyColors["trivial"]
end

-- The tale's name or one of its quests' names holds searchText (lower case).
local function matchesSearch(tale, searchText)
    if searchText == "" or tale.name:lower():find(searchText, 1, true) then return true end
    for _, step in ipairs(tale.steps) do
        for _, questID in ipairs(step) do
            if addon.Tale.QuestName(tale, questID):lower():find(searchText, 1, true) then return true end
        end
    end
    return false
end

local function isWanted(tale, info, savedFilters, searchText, playerLevel, playerZone)
    if not matchesSearch(tale, searchText) then return false end
    if Browse.FilterOn(savedFilters, "hideDone") and info.finished then return false end
    if Browse.FilterOn(savedFilters, "startedOnly") and not info.started then return false end
    if Browse.FilterOn(savedFilters, "dungeonsOnly") and not addon.Tale.IsDungeon(tale) then return false end
    -- tale.gold comes with the data (tools/build-data.mjs works it out).
    if Browse.FilterOn(savedFilters, "goldOnly") and not tale.gold then return false end
    if Browse.FilterOn(savedFilters, "myZone") and addon.Tale.ZoneName(tale) ~= playerZone then return false end
    if Browse.FilterOn(savedFilters, "myLevel") and not info.started
        and (tale.minLevel > playerLevel or isGrey(tale.level)) then
        return false
    end
    return true
end

-- Started tales first, then by level, then by name.
local function inOrder(first, second)
    if first.info.started ~= second.info.started then return first.info.started end
    if first.tale.level ~= second.tale.level then return first.tale.level < second.tale.level end
    if first.tale.name ~= second.tale.name then return first.tale.name < second.tale.name end
    return first.tale.steps[1][1] < second.tale.steps[1][1]
end

-- The window's tab a tale goes in: "short" (Tale.IsShort) or "tales";
-- with My rep on, those that give reputation with the watched faction go to
-- "faction", whatever their length.
function Browse.TabOf(tale, savedFilters, watchedFactionID)
    if Browse.FilterOn(savedFilters, "myReputation") and watchedFactionID
        and addon.Tale.GivesReputation(tale, watchedFactionID) then
        return "faction"
    end
    return addon.Tale.IsShort(tale) and "short" or "tales"
end

-- The tabs that have tales, before the other filters and the search:
-- { faction = true, tales = true, short = true }, each only when it has one.
function Browse.TabsWithTales(savedFilters)
    local watchedFactionID = addon.Tale.WatchedFactionID()
    local tabs = {}
    for _, tale in ipairs(addon.Tale.ForPlayer()) do
        tabs[Browse.TabOf(tale, savedFilters, watchedFactionID)] = true
    end
    return tabs
end

-- The tales in the tab (Browse.TabOf), filtered and searched:
-- { { tale =, info = (Tale.Info) }, ... }
function Browse.List(savedFilters, searchText, tab)
    local inLog = addon.Tale.QuestsInLog()
    local playerLevel = UnitLevel("player")
    local playerZone = GetRealZoneText()
    local watchedFactionID = addon.Tale.WatchedFactionID()
    searchText = searchText:lower()
    local entries = {}
    for _, tale in ipairs(addon.Tale.ForPlayer()) do
        local info = addon.Tale.Info(tale, inLog)
        if Browse.TabOf(tale, savedFilters, watchedFactionID) == tab
            and isWanted(tale, info, savedFilters, searchText, playerLevel, playerZone) then
            entries[#entries + 1] = { tale = tale, info = info }
        end
    end
    table.sort(entries, inOrder)
    return entries
end
