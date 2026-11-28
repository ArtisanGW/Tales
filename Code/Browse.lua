-- The window's list: the player's series, filtered, searched and in order.
--
-- The filters are adapted from QuestChain's Browse by Tom (GPL-3.0), for what
-- our data knows: a series' first quest level, minimum level and zone. My rep
-- is ours: it sorts the series into tabs by the reputation they give with the
-- watched faction (Browse.TabOf).
local _, addon = ...
local Browse = {}
addon.Browse = Browse

Browse.FILTERS = {
    { key = "myLevel", label = "My level", default = true,
      tip = "Series you can start now and that aren't grey for you, and those you've started." },
    { key = "myZone", label = "My zone", default = false, tip = "Series that start in the zone you're in." },
    { key = "hideDone", label = "Hide done", default = true, tip = "Hide the series you've finished." },
    { key = "startedOnly", label = "Started", default = false, tip = "Only the series you've started." },
    { key = "myReputation", label = "My rep", default = false,
      tip = "The series that give reputation with the faction you show as an experience bar (Reputation pane) get their own tab, named after it." },
    { key = "dungeonsOnly", label = "Dungeons", default = false, tip = "Only the series that go into a dungeon (the game's dungeon icon), all lengths: Fewest steps goes to 2 until it's off." },
    { key = "goldOnly", label = "Gold", default = false, tip = "Only the series that pay more money than most series around their level." },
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

-- The series' name or one of its quests' names holds searchText (lower case).
local function matchesSearch(series, searchText)
    if searchText == "" or series.name:lower():find(searchText, 1, true) then return true end
    for _, step in ipairs(series.steps) do
        for _, questID in ipairs(step) do
            if addon.Series.QuestName(series, questID):lower():find(searchText, 1, true) then return true end
        end
    end
    return false
end

local function isWanted(series, info, savedFilters, searchText, playerLevel, playerZone)
    if not matchesSearch(series, searchText) then return false end
    if Browse.FilterOn(savedFilters, "hideDone") and info.finished then return false end
    if Browse.FilterOn(savedFilters, "startedOnly") and not info.started then return false end
    if Browse.FilterOn(savedFilters, "dungeonsOnly") and not addon.Series.IsDungeon(series) then return false end
    -- series.gold comes with the data (tools/build-data.mjs works it out).
    if Browse.FilterOn(savedFilters, "goldOnly") and not series.gold then return false end
    if Browse.FilterOn(savedFilters, "myZone") and addon.Series.ZoneName(series) ~= playerZone then return false end
    if Browse.FilterOn(savedFilters, "myLevel") and not info.started
        and (series.minLevel > playerLevel or isGrey(series.level)) then
        return false
    end
    return true
end

-- Started series first, then by level, then by name.
local function inOrder(first, second)
    if first.info.started ~= second.info.started then return first.info.started end
    if first.series.level ~= second.series.level then return first.series.level < second.series.level end
    if first.series.name ~= second.series.name then return first.series.name < second.series.name end
    return first.series.steps[1][1] < second.series.steps[1][1]
end

-- The window's tab a series goes in: "short" (Series.IsShort) or "tales";
-- with My rep on, those that give reputation with the watched faction go to
-- "faction", whatever their length.
function Browse.TabOf(series, savedFilters, watchedFactionID)
    if Browse.FilterOn(savedFilters, "myReputation") and watchedFactionID
        and addon.Series.GivesReputation(series, watchedFactionID) then
        return "faction"
    end
    return addon.Series.IsShort(series) and "short" or "tales"
end

-- The tabs that have series, before the other filters and the search:
-- { faction = true, tales = true, short = true }, each only when it has one.
function Browse.TabsWithSeries(savedFilters)
    local watchedFactionID = addon.Series.WatchedFactionID()
    local tabs = {}
    for _, series in ipairs(addon.Series.ForPlayer()) do
        tabs[Browse.TabOf(series, savedFilters, watchedFactionID)] = true
    end
    return tabs
end

-- The series in the tab (Browse.TabOf), filtered and searched:
-- { { series =, info = (Series.Info) }, ... }
function Browse.List(savedFilters, searchText, tab)
    local inLog = addon.Series.QuestsInLog()
    local playerLevel = UnitLevel("player")
    local playerZone = GetRealZoneText()
    local watchedFactionID = addon.Series.WatchedFactionID()
    searchText = searchText:lower()
    local entries = {}
    for _, series in ipairs(addon.Series.ForPlayer()) do
        local info = addon.Series.Info(series, inLog)
        if Browse.TabOf(series, savedFilters, watchedFactionID) == tab
            and isWanted(series, info, savedFilters, searchText, playerLevel, playerZone) then
            entries[#entries + 1] = { series = series, info = info }
        end
    end
    table.sort(entries, inOrder)
    return entries
end
