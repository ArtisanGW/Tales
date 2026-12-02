-- Tales with stand-ins for the game.
-- From the repo root: tests/run_both.sh (or luajit tests/run.lua)
local harness = dofile("tests/stub.lua")
local failures = 0
local function check(condition, message)
    if condition then print("ok   " .. message) else failures = failures + 1; print("FAIL " .. message) end
end
local function hasLine(text)
    for _, line in ipairs(harness.tooltipLines) do
        if line == text then return true end
    end
    return false
end

-- The real data loads, and the longest Alliance tale starts with quest 95.
do
    local addon = {}
    assert(loadfile("Code/Data/TaleData.lua"))("Tales", addon)
    check(#addon.TaleList > 300, "the generated data holds the tales")
    local sven = addon.TaleList[1]
    check(sven.name == "Sven's Revenge" and #sven.steps == 15 and sven.steps[1][1] == 95, "Sven's Revenge: 15 steps from quest 95")
    check(sven.names[95] == "Sven's Revenge" and sven.zoneID == 10 and sven.minLevel == 20, "a tale has its quest names, zone and minimum level")
    assert(loadfile("Code/Data/QuestRewards.lua"))("Tales", addon)
    local firstStep = addon.QuestRewards[95]
    check(firstStep.xp == 1000 and firstStep.reputation[1][1] == 72 and firstStep.reputation[1][2] == 50,
        "the generated rewards: Sven's Revenge gives 1000 XP and 50 Stormwind reputation")
    check(addon.QuestRewards[11].xp == 850 and addon.QuestRewards[166].xp == 6200,
        "XP as the game pays it: rounded (Riverpaw Gnoll Bounty, 850) and multiplied for a dungeon quest (The Defias Brotherhood, 6,200)")
    local gnollChoices = addon.QuestRewards[11].choices
    check(#gnollChoices == 3 and gnollChoices[3][1] == 287059 and gnollChoices[3][2] == 1,
        "a choice WoW Forever added is there, with its count")
    local centaurReputation = addon.QuestRewards[1367].reputation
    check(centaurReputation[1][1] == 93 and centaurReputation[1][2] == 250 and centaurReputation[2][1] == 92 and centaurReputation[2][2] == -1250,
        "a reputation gain and the loss that comes with it")
    check(addon.QuestRewards[5708].xp == 700, "a quest EG Link doesn't have keeps Wowhead's XP, rounded")
    local rewardsFile = assert(io.open("Code/Data/QuestRewards.lua", "rb"))
    local rewardsText = rewardsFile:read("*a")
    rewardsFile:close()
    check(rewardsText:find("Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0", 1, true)
        and rewardsText:find("Changed:", 1, true) and rewardsText:find("Wowhead", 1, true)
        and rewardsText:find("Blizzard's Game Data API", 1, true),
        "the rewards file credits EG Link (CC BY 4.0), says what was changed, and names Wowhead and Blizzard's API")
    check(addon.QuestRewards[79007].money == 700 and addon.QuestRewards[8288].money == nil,
        "money only Blizzard's API has is there; its level 60 payouts are not")
    assert(loadfile("Code/Data/DungeonQuests.lua"))("Tales", addon)
    check(addon.DungeonQuests[166] and not addon.DungeonQuests[95],
        "the generated dungeon quests: The Defias Brotherhood (Deadmines) is one, Sven's Revenge isn't")
    local taleCount = #addon.TaleList
    assert(loadfile("Code/Data/TierSet.lua"))("Tales", addon)
    local tierSet = addon.TaleList[taleCount + 1]
    check(#addon.TaleList == taleCount + 16 and tierSet.tierSet and tierSet.name == "Tier 0.5 set"
        and tierSet.faction == "Alliance" and tierSet.classes[1] == "WARRIOR" and #tierSet.steps == 29,
        "the Tier 0.5 set joins the tales: 16 of them, the Alliance warriors' first, 29 steps")
    check(tierSet.names[tierSet.steps[1][1]] == "An Earnest Proposition" and #tierSet.steps[20] == 4,
        "it starts with An Earnest Proposition; the four Components of Importance are one step")
    check(addon.QuestRewards[8912].items[1][1] > 0 and addon.QuestRewards[95].xp == 1000,
        "its quests' rewards join the others', which stay as they were")
    check(addon.DungeonQuests[8966] and addon.DungeonQuests[166] and not addon.DungeonQuests[8922],
        "its dungeon quests join the others: The Left Piece of Lord Valthalak's Amulet is one, A Supernatural Device isn't")
end

-- Where a quest's giver stands, read from QuestieDB (its LibQuestieDB API).
do
    local function freshQuestieData(data)
        harness.questieDB = data
        local addon = {}
        assert(loadfile("Code/QuestieData.lua"))("Tales", addon)
        return addon.QuestieData
    end
    harness.faction = "Horde"
    local questieData = freshQuestieData({ contract = 4,
        quests = {
            [1] = { starters = { { 10, 11 } }, zone = 1519 },          -- Alliance giver first in the list
            [2] = { starters = { { 20 } }, zone = 1519 },              -- giver in two areas
            [3] = { starters = { {}, { 30 } } },                       -- an object starts it
            [4] = { starters = { { 40 } } },                           -- only inside an instance
            [5] = { starters = { {}, {}, { 6948 } } },                 -- an item starts it
            [6] = { starters = { { 60 } } },                           -- its area is hidden (override 0)
        },
        npcs = {
            [10] = { spawns = { [1519] = { { 50, 50 } } }, friendly = "A" },
            [11] = { spawns = { [1637] = { { 40, 60 } } }, friendly = "H" },
            [20] = { spawns = { [1] = { { 10, 10 } }, [1637] = { { 20, 30 } } }, zone = 1637, friendly = "AH" },
            [40] = { spawns = { [1581] = { { -1, -1 } } }, friendly = "AH" },
            [60] = { spawns = { [2257] = { { 10, 10 } } }, friendly = "AH" },
        },
        objects = { [30] = { spawns = { [1519] = { { 25, 75 } } } } },
        areas = { [1] = 1426, [1519] = 1453, [1637] = 1454, [1581] = 1415, [2257] = 1426 },
        overrides = { [2257] = 0 },
    })
    local place = questieData.Place(1)
    check(place.uiMapID == 1454 and place.x == 0.4 and place.y == 0.6, "a Horde player gets the giver friendly to the Horde")
    place = questieData.Place(2)
    check(place.uiMapID == 1454 and place.x == 0.2 and place.y == 0.3, "a giver in two areas: the zone QuestieDB says it stands in")
    place = questieData.Place(3)
    check(place.uiMapID == 1453 and place.x == 0.25 and place.y == 0.75, "an object that starts the quest has a place too")
    check(questieData.Place(4) == nil and questieData.Place(5) == nil and questieData.Place(6) == nil and questieData.Place(99) == nil,
        "no place inside an instance, for an item, in a hidden area or for a quest QuestieDB doesn't know")
    harness.faction = "Alliance"
    check(questieData.Place(1).uiMapID == 1453, "an Alliance player gets the Alliance giver")
    questieData = freshQuestieData({ contract = 3, quests = { [1] = { starters = { { 10 } } } },
        npcs = { [10] = { spawns = { [1519] = { { 50, 50 } } }, friendly = "AH" } }, objects = {}, areas = { [1519] = 1453 }, overrides = {} })
    check(questieData.Place(1) == nil, "a QuestieDB too old for Tales' API version: no places")
end

local function tale(name, status, faction, classes, level, minLevel, zoneID, steps)
    local names = {}
    for _, step in ipairs(steps) do
        for _, questID in ipairs(step) do names[questID] = "Quest" .. questID end
    end
    return { name = name, status = status, faction = faction, classes = classes, level = level, minLevel = minLevel,
             zoneID = zoneID, steps = steps, names = names }
end
local TALES = {
    tale("Short", "routine", "Both", {}, 10, 8, 12, { { 1 }, { 2 }, { 3 } }),
    tale("Long", "epic", "Alliance", {}, 20, 18, 12, { { 1 }, { 4 }, { 5, 6 }, { 7 } }),
    tale("Horde only", "immersive", "Horde", {}, 30, 28, 12, { { 8 }, { 9 }, { 10 }, { 14 }, { 15 }, { 16 } }),
    tale("Mage only", "immersive", "Both", { "MAGE" }, 30, 28, -161, { { 11 }, { 12 }, { 13 } }),
    tale("Logged", "routine", "Both", {}, 25, 22, 12, { { 20 }, { 21 }, { 22 } }),
    tale("High", "routine", "Both", {}, 30, 28, 12, { { 30 }, { 31 }, { 32 } }),
    tale("Finished", "routine", "Both", {}, 18, 15, 12, { { 40 }, { 41 }, { 42 } }),
    tale("Zone", "immersive", "Both", {}, 21, 19, 10, { { 50 }, { 51 }, { 52 } }),
    tale("Pair", "trivial", "Both", {}, 19, 17, 12, { { 60 }, { 61 } }),
}
local tierSteps = {}
for questID = 70, 89 do tierSteps[#tierSteps + 1] = { questID } end
local tierSet = tale("Tier 0.5 set", "legendary", "Alliance", { "WARRIOR" }, 60, 58, 12, tierSteps)
tierSet.tierSet = true
TALES[#TALES + 1] = tierSet
TALES[2].names[4] = "Second"
-- The data marks the tales that pay well for their level (tools/build-data.mjs).
TALES[5].gold = true
harness.areaNames = { [10] = "Duskwood", [12] = "Elwynn Forest" }

local QUEST_REWARDS = {
    [1] = { xp = 1200, money = 150, reputation = { { 72, 250 } } },
    [4] = { xp = 800, items = { { 961, 3 } }, reputation = { { 72, 250 }, { 87, -1500 } } },
    [6] = { choices = { { 2047, 1 }, { 2048, 1 } }, reputation = { { 47, 75 } } },
}
harness.factionNames = { [72] = "Stormwind", [47] = "Ironforge", [87] = "Bloodsail Buccaneers" }
local QUEST_GIVERS = { [50] = { 1429, 0.3, 0.5 } }
local DUNGEON_QUESTS = { [5] = true }
TalesDB = { showTrivial = false }   -- saved by an earlier version
local addon = harness.login(TALES, "Alliance", "WARRIOR", QUEST_REWARDS, QUEST_GIVERS, DUNGEON_QUESTS)
check(TalesDB.showTrivial == nil, "the old Trivial series option is cleared")

-- Lookups: other faction's and class's tales are left out; a shared quest goes to the longest tale.
check(addon.Tale.Find(8) == nil, "a Horde tale is left out for an Alliance character")
check(addon.Tale.Find(11) == nil, "a mage tale is left out for a warrior")
check(addon.Tale.Find(1).tale.name == "Long", "a quest in two tales belongs to the longest")
check(addon.Tale.Find(6).step == 3, "either quest of a step gets that step's number")

-- Quest log tags, after the game's own update.
harness.showLog({ { 4, "Second" }, { 99, "Not in a tale" } })
check(harness.buttons[1].Text:GetText() == "Second |cff9d9d9d2/4|r", "a step gets its 2/4 tag")
check(harness.buttons[2].Text:GetText() == "Not in a tale", "a quest outside every tale is left as the game wrote it")
harness.hooks.QuestLogQuests_Update()
check(harness.buttons[1].Text:GetText() == "Second |cff9d9d9d2/4|r", "a second update doesn't tag twice")

-- A tag that would wrap the title onto a new line is left out.
harness.showLog({ { 4, "Twenty characters ok", 26 } })
check(harness.buttons[1].Text:GetText() == "Twenty characters ok", "a tag that would wrap the title is left out")

-- Tooltip: the tale, its status and progress.
harness.done[1] = true
harness.showLog({ { 4, "Second" } })
harness.buttons[1]:Enter()
check(hasLine("Long"), "the tooltip names the tale")
check(hasLine("Epic: step 2/4, 1 done"), "the tooltip gives status, step and steps done")
harness.buttons[1]:Enter()
check(#harness.tooltipLines == 3, "the tooltip hook is added once per button")

-- Progress: a step is done when either of its quests is.
harness.done[6] = true
local info = addon.Tale.Info(addon.Tale.Find(1).tale, {})
check(info.stepsDone == 2 and info.nextStep == 2 and info.started, "steps done count either quest of a step; next is the first not done")

-- Steps the player can't take are skipped: a breadcrumb once its quest is done
-- or in the log (the player came by another road), a quest for other races.
do
    local quests = harness.questieDB.quests
    harness.raceID = 2
    quests[860] = { breadcrumbFor = 844, races = 8589934770 }   -- Horde, Blood Elves left out
    quests[900] = { races = 32 }                                -- Tauren only
    local crossroads = tale("Crossroads", "routine", "Horde", {}, 10, 10, 17, { { 860 }, { 844 }, { 845 }, { 900 } })
    info = addon.Tale.Info(crossroads, {})
    check(info.nextStep == 1 and info.stepCount == 3 and addon.Tale.StepState(crossroads.steps[4], {}) == "skipped",
        "an Orc skips the Tauren quest; the breadcrumb is next while its quest isn't taken")
    info = addon.Tale.Info(crossroads, { [844] = { complete = false } })
    check(addon.Tale.StepState(crossroads.steps[1], { [844] = {} }) == "skipped" and info.nextStep == 2 and info.stepCount == 2,
        "the breadcrumb is skipped once its quest is in the log")
    harness.done[844], harness.done[845] = true, true
    info = addon.Tale.Info(crossroads, {})
    check(info.finished and info.stepsDone == 2 and info.stepCount == 2, "the other steps done: the tale is finished")
    harness.raceID = 6
    check(addon.Tale.StepState(crossroads.steps[4], {}) == nil, "a Tauren can take the Tauren quest")
    harness.raceID, harness.done[844], harness.done[845], quests[860], quests[900] = nil, nil, nil, nil, nil
end
for _, questID in ipairs({ 40, 41, 42 }) do harness.done[questID] = true end
harness.log = { 21 }
check(addon.Tale.Info(TALES[5], addon.Tale.QuestsInLog()).started, "a quest of it in the log starts a tale")
check(addon.Tale.ZoneName(TALES[4]) == "Class quests" and addon.Tale.ZoneName(TALES[8]) == "Duskwood",
    "a tale's zone is the game's area name; class tales are class quests")

-- The window -----------------------------------------------------------------

local function children(frame, found)
    found = found or {}
    for _, child in ipairs(frame.children) do
        found[#found + 1] = child
        children(child, found)
    end
    return found
end
local function find(test)
    for _, widget in ipairs(children(TalesFrame)) do
        if test(widget) then return widget end
    end
end
-- The list's shown rows, top to bottom, as their names.
local function listedNames()
    local rows = {}
    for _, widget in ipairs(children(TalesFrame)) do
        if widget.kind == "Button" and widget.tale and widget:IsVisible() then rows[#rows + 1] = widget end
    end
    table.sort(rows, function(first, second) return first.index < second.index end)
    local names = {}
    for _, row in ipairs(rows) do names[#names + 1] = row.name:GetText() end
    return table.concat(names, ",")
end
local function row(name)
    return find(function(widget) return widget.tale and widget:IsVisible() and widget.name:GetText() == name end)
end
local function checkbox(label)
    return find(function(widget) return widget.kind == "CheckButton" and widget.Text:GetText() == label end)
end
local function countText()
    return find(function(widget) return widget.kind == "FontString" and (widget.text or ""):match(" tales?$") end).text
end
local function stepText(number)
    return find(function(widget) return widget.kind == "FontString" and widget:IsVisible() and (widget.text or ""):match("^" .. number .. "%. ") end)
end

SlashCmdList.TALES("")
harness.runTimers()
check(TalesFrame:IsShown(), "/tales opens the window")
check(listedNames() == "Short,Long,Logged,Zone", "by default: started tales first, then those for your level, by level")
check(countText() == "4 tales", "the window counts the tales listed")
check(row("Short").progress:GetText() == "1/3", "a started tale shows its steps done")
check(row("Zone").progress:GetText():find("3 steps", 1, true) ~= nil, "a tale not started shows its length")
check(row("Long").dungeonIcon:IsShown() and row("Long").dungeonIcon.atlas == "Dungeon" and not row("Short").dungeonIcon:IsShown(),
    "a tale with a quest the game tags Dungeon gets the game's dungeon icon, the others none")
check(row("Long").name.width == #"Long" * 6, "the name is as wide as its text: the icon sits right after it")
TALES[2].name = string.rep("x", 40)
addon.Window.Refresh()
check(row(TALES[2].name).name.width == 190 - 18 and row("Short").name.width == #"Short" * 6,
    "a long name shrinks to leave the dungeon icon its room")
TALES[2].name = "Long"
addon.Window.Refresh()

checkbox("My level"):Click()
check(listedNames() == "Short,Long,Logged,Zone,High,Tier 0.5 set", "My level off: tales above your level show too")
check(row("High").progress:GetText():find("Level 28", 1, true) ~= nil, "a tale you can't start yet shows its level")
checkbox("Hide done"):Click()
check(row("Finished").progress:GetText():find("Done", 1, true) ~= nil, "Hide done off: finished tales show as done")
checkbox("Started"):Click()
check(listedNames() == "Short,Finished,Long,Logged", "Started: only tales you've started")
checkbox("Started"):Click()
harness.zone = "Duskwood"
checkbox("My zone"):Click()
check(listedNames() == "Zone" and countText() == "1 tale", "My zone: only tales that start where you are")
checkbox("My zone"):Click()
TalesFrame.fewestSteps:SetValue(4)
checkbox("Dungeons"):Click()
check(listedNames() == "Long" and countText() == "1 tale" and TalesDB.fewestSteps == 2
    and TalesFrame.fewestSteps.RightText:GetText() == "2", "Dungeons: only tales with a quest the game tags Dungeon, Fewest steps at 2")
TalesFrame.fewestSteps.Forward:Click()
check(TalesDB.fewestSteps == 3, "the slider still moves with Dungeons on")
checkbox("Dungeons"):Click()
check(TalesDB.fewestSteps == 4 and TalesFrame.fewestSteps.RightText:GetText() == "4" and TalesDB.fewestStepsBeforeDungeons == nil,
    "Dungeons off: Fewest steps back to what it was")
TalesFrame.fewestSteps:SetValue(3)
check(addon.Browse.FilterOn({}, "goldOnly") == false, "Gold is off until you tick it")
checkbox("Gold"):Click()
check(listedNames() == "Logged" and countText() == "1 tale" and TalesDB.filters.goldOnly == true,
    "Gold: only the tales the data marks as paying well for their level, and it is saved")
local goldList = addon.Browse.List({ goldOnly = true, myLevel = false, hideDone = false }, "", "tales")
check(#goldList == 1 and goldList[1].tale.name == "Logged", "Browse.List with Gold on: only the marked tales")
checkbox("Gold"):Click()
check(TalesDB.filters.goldOnly == false and listedNames():find("Short", 1, true) ~= nil, "Gold off: the others are back")
check(TalesDB.filters.myLevel == false and TalesDB.filters.myZone == false, "the filters are saved")

-- Search: the tale's name or a quest's, in the game's language when it knows it.
local searchBox = _G.TalesSearchBox
searchBox:SetText("seco"); searchBox.scripts.OnTextChanged(searchBox)
check(listedNames() == "Long", "search finds a tale by one of its quests' names")
harness.titles[51] = "Zweite Aufgabe"
searchBox:SetText("zweite"); searchBox.scripts.OnTextChanged(searchBox)
check(listedNames() == "Zone", "search uses the game's quest names when it knows them")
searchBox:SetText("nothing like it"); searchBox.scripts.OnTextChanged(searchBox)
check(countText() == "0 tales" and find(function(widget) return widget.text == "No tales. Untick a filter." end):IsVisible(),
    "no match: the list says so")
searchBox:SetText(""); searchBox.scripts.OnTextChanged(searchBox)

-- The steps of the picked tale.
row("Long"):Click()
check(row("Long").highlightLocked, "the picked tale stays highlighted")
check(find(function(widget) return widget.text == "Long" and widget.kind == "FontString" and widget.template == nil
    and widget.parent ~= row("Long") end) ~= nil, "the right side names the picked tale")
check(find(function(widget) return (widget.text or ""):find("Epic, 4 steps, level 20", 1, true) end) ~= nil,
    "the right side gives status, length and level")
check(find(function(widget) return (widget.text or ""):find("Starts in Elwynn Forest", 1, true) end) ~= nil,
    "the right side says where it starts")
check(stepText(3).text == "3. Quest5 or Quest6", "a step with two quests names both")
local stepTwo = stepText(2).parent
check(stepTwo.state:GetText() == "Next", "the first step not done is next")
check(stepText(1).parent.state:GetText() == "Done", "a done step says so")
check(stepText(4).parent.state:GetText() == "", "a later step has no state")
harness.questieDB.quests[7] = { races = 32 }
harness.fire("QUEST_LOG_UPDATE")
harness.runTimers()
check(stepText(4).parent.state:GetText() == "Skipped" and stepText(4).parent.state.font == "GameFontDisable",
    "a step the player can't take says Skipped, in grey")
check(find(function(widget) return type(widget.text) == "string" and widget.text:find("%d/3 done") end) ~= nil, "a skipped step leaves the count")
harness.questieDB.quests[7] = nil
harness.log = { 4 }; harness.complete[4] = true
harness.fire("QUEST_LOG_UPDATE")
harness.runTimers()
check(stepText(2).parent.state:GetText() == "Turn in", "the window follows the quest log")

-- Rewards and reputation of the picked tale: all its steps added up; a step
-- with two quests counts the first one the rewards list has.
local function shownText(text)
    return find(function(widget) return widget.kind == "FontString" and widget:IsVisible() and widget.text == text end)
end
check(shownText("Rewards:") ~= nil, "the right side lists the tale's rewards")
check(shownText("- 2,000 XP\n- 150c") ~= nil, "XP and money of all the steps, added up")
-- The reputation lines, top to bottom: the gain, then " | " and the player's
-- reputation on the right when there is one.
local function reputationShown()
    local rows = {}
    for _, widget in ipairs(children(TalesFrame)) do
        if widget.gain and widget:IsVisible() then rows[#rows + 1] = widget end
    end
    table.sort(rows, function(first, second) return first.index < second.index end)
    local lines = {}
    for _, row in ipairs(rows) do
        local current = row.current:GetText()
        lines[#lines + 1] = row.gain:GetText() .. (current ~= "" and " | " .. current or "")
    end
    return table.concat(lines, "\n")
end
check(reputationShown() == "+500 Stormwind\n+75 Ironforge\n|cffff2020-1,500 Bloodsail Buccaneers|r",
    "reputation by faction, most first, losses in red")

-- A standing the steps left reach: the game's green arrow and that standing in
-- its color; the player's reputation with each faction on the right. Step 1
-- is done: only step 2's 250 Stormwind is left.
local ARROW = "|A:bags-greenarrow:12:12|a"
local OTHER_LINES = "\n+75 Ironforge\n|cffff2020-1,500 Bloodsail Buccaneers|r"
harness.standings[72] = { reaction = 5, currentStanding = 8750, currentReactionThreshold = 3000, nextReactionThreshold = 9000 }
addon.Window.Refresh()
check(reputationShown() == "+500 Stormwind " .. ARROW .. " |cff00991aHonored|r | 5,750 / 6,000" .. OTHER_LINES,
    "the steps left reach Honored: the arrow and Honored after the gain, the reputation on the right")
harness.standings[72].currentStanding = 8700
addon.Window.Refresh()
check(reputationShown() == "+500 Stormwind | 5,700 / 6,000" .. OTHER_LINES, "only the steps left count: 250 short of Honored, no arrow")
harness.standings[72] = { reaction = 8, currentStanding = 42000, currentReactionThreshold = 42000, nextReactionThreshold = 42999 }
addon.Window.Refresh()
check(reputationShown() == "+500 Stormwind" .. OTHER_LINES, "Exalted: no standing above it, no numbers (as the Reputation pane)")

-- My rep: the tales that give reputation with the watched faction (shown as
-- an experience bar) get a tab named after it, first: Stormwind, Tales, Short.
local function tabByKey(key) return _G["TalesFrameTab" .. ({ faction = 1, tales = 2, short = 3 })[key]] end
harness.standings[72] = { reaction = 5, currentStanding = 8750, currentReactionThreshold = 3000,
    nextReactionThreshold = 9000, isWatched = true }
checkbox("My rep"):Click()
check(tabByKey("faction"):IsShown() and tabByKey("faction").selected and tabByKey("faction"):GetText() == "Stormwind"
    and TalesFrame.heading:GetText() == "Stormwind", "My rep opens a tab named after the watched faction")
check(listedNames() == "Short,Long", "it lists the tales giving Stormwind reputation, short ones too")
check(tabByKey("tales").point[2] == tabByKey("faction") and tabByKey("short").point[2] == tabByKey("tales"),
    "left to right: the faction, Tales, Short")
tabByKey("tales"):Click()
check(row("Short") == nil and row("Long") == nil and row("Logged") ~= nil, "Tales keeps the others")
tabByKey("faction"):Click()
harness.standings[72].isWatched = false
harness.fire("UPDATE_FACTION")
harness.runTimers()
check(tabByKey("faction"):GetText() == "My rep" and countText() == "0 tales"
    and shownText("No faction shown as experience bar.") ~= nil,
    "no watched faction: the tab is My rep, empty, and says why (redrawn when reputations change)")
checkbox("My rep"):Click()
check(TalesDB.filters.myReputation == false and not tabByKey("faction"):IsShown() and tabByKey("tales").selected,
    "My rep off: the tab goes, back on Tales")
harness.standings[72] = nil
row("Long"):Click()
local function itemButton(itemID)
    return find(function(widget) return widget.item and widget.item.itemID == itemID and widget:IsVisible() end)
end
check(itemButton(961) and itemButton(2047) and itemButton(2048), "each item reward and choice gets a button")
check(itemButton(961).count:GetText() == 3 and itemButton(961).icon.file == "icon961", "with its icon and count")
itemButton(2048).scripts.OnEnter(itemButton(2048))
check(hasLine("Item 2048") and hasLine("Step 3, one of 2"), "its tooltip is the game's, with the step it comes from")
-- The game hangs the comparison tooltips on the tooltip's side with room: the
-- tooltip opens on the button's roomier side, so they never cover the button.
local rewardButton = itemButton(2048)
function rewardButton:GetLeft() return 1100 end
function rewardButton:GetRight() return 1130 end
rewardButton.scripts.OnEnter(rewardButton)
check(GameTooltip.anchor == "ANCHOR_LEFT", "a reward on the screen's right side: its tooltip opens to its left")
function rewardButton:GetLeft() return 400 end
function rewardButton:GetRight() return 430 end
rewardButton.scripts.OnEnter(rewardButton)
check(GameTooltip.anchor == "ANCHOR_RIGHT", "on the left side: to its right")
itemButton(961).scripts.OnClick(itemButton(961))
check(harness.linked[1] == "item:961", "a click goes to the game's modified item click (link, try on)")
row("Zone"):Click()
check(shownText("Rewards:") == nil and shownText("Reputation:") == nil and itemButton(961) == nil,
    "a tale the rewards list has nothing for shows no rewards")
row("Long"):Click()

-- The map button under the steps: the game's own guidance to the next step.
local function mapButton()
    return find(function(widget) return widget.kind == "Button" and (widget.text == "Map pin" or widget.text == "Focus quest") end)
end
check(mapButton():IsVisible() and mapButton().text == "Focus quest", "the next step in the log: Focus quest")
mapButton():Click()
check(harness.focusedQuestID == 4, "it focuses that quest")
row("Zone"):Click()
check(mapButton().text == "Map pin" and mapButton():IsEnabled(), "not started: a map pin on the first quest's giver")
mapButton():Click()
check(harness.pin.uiMapID == 1429 and harness.pin.x == 0.3 and harness.pin.y == 0.5 and harness.pinTracked,
    "the game's map pin where QuestieDB puts the giver, tracked")

-- The Waypoint UI pin option: through Waypoint UI's API (x and y from 0 to 100), named after the quest.
local sentToWaypointUI, reportedError
WaypointUIAPI = { Navigation = { NewUserNavigation = function(options) sentToWaypointUI = options return {} end } }
geterrorhandler = function() return function(message) reportedError = message end end
harness.pin = nil
mapButton():Click()
check(sentToWaypointUI == nil and harness.pin.uiMapID == 1429, "the option off: the game's pin, even with Waypoint UI there")
TalesDB.waypointUIPin, harness.pin = true, nil
mapButton():Click()
check(sentToWaypointUI and sentToWaypointUI.mapID == 1429 and sentToWaypointUI.x == 30 and sentToWaypointUI.y == 50
    and sentToWaypointUI.name ~= nil and sentToWaypointUI.suppressAudio and harness.pin == nil,
    "the option on: the pin goes through Waypoint UI, from 0 to 100, named, with Tales' sound only")
WaypointUIAPI.Navigation.NewUserNavigation = function() error("broken") end
mapButton():Click()
check(harness.pin and harness.pin.uiMapID == 1429 and reportedError ~= nil,
    "Waypoint UI failing: the game's pin, the error to the game's error handler")
WaypointUIAPI, harness.pin = nil, nil
mapButton():Click()
check(harness.pin and harness.pin.uiMapID == 1429, "the option on without Waypoint UI: the game's pin")
TalesDB.waypointUIPin, geterrorhandler = false, nil
harness.instanceMapID = 1429
addon.Window.Refresh()
check(not mapButton():IsEnabled(), "a map the game can't pin: the button is off")
harness.instanceMapID = nil
addon.TaleDetail.Show(TALES[7])
check(not mapButton():IsVisible(), "a finished tale has no map button")
harness.focusedQuestID, harness.pin, harness.pinTracked = nil, nil, nil
row("Long"):Click()

-- On a controller: A on a tale moves the focus into the right side, B
-- brings it back to the list (the key bar says what B does).
InputUtil = { IsGamepadUIEnabled = function() return true end }
TalesFrame:Hide()
addon.Window.Toggle()
harness.runTimers()
check(shownText("B: Close") ~= nil, "on a controller, B closes the window")
row("Long"):Click()
check(shownText("B: Back") ~= nil, "A on a tale moves into the right side, where B goes back")
TalesFrame.scripts.OnGamePadButtonDown(TalesFrame, "PAD2")
check(TalesFrame:IsShown() and shownText("B: Close") ~= nil, "B goes back to the list; the window stays")
InputUtil = nil

check(UISpecialFrames[1] == "TalesFrame", "Escape closes the window")
Tales_OnAddonCompartmentClick()
check(not TalesFrame:IsShown(), "the addon compartment entry closes it again")

-- Tales_Show, for other addons (a leveling guide): opens on the tale of a
-- quest, and never closes the window.
local function detailShows(name)
    return find(function(widget)
        return widget.kind == "FontString" and widget.text == name and not widget.parent.tale and widget:IsVisible()
    end) ~= nil
end
check(Tales_Show(31) == true and TalesFrame:IsShown() and detailShows("High"),
    "Tales_Show opens the window on the tale of the quest, even one My level keeps out of the list")
check(Tales_Show(5) == true and TalesFrame:IsShown() and detailShows("Long"), "already open, it stays open, on the new tale")
check(Tales_Show(999) == false and TalesFrame:IsShown(), "a quest in no tale: the window just stays open")
TalesFrame:Hide()
check(Tales_Show() == false and TalesFrame:IsShown(), "no quest: it just opens")
TalesFrame:Hide()

-- The Options button: closes the window, opens Options > AddOns > Quests > Tales.
SlashCmdList.TALES("")
local optionsButton = find(function(widget) return widget.template == "UIPanelButtonTemplate" and widget.text == "Options" end)
optionsButton:Click()
check(not TalesFrame:IsShown() and harness.openedOptions == "Tales of the Old Roads", "the Options button closes the window and opens its Options page")

-- The minimap button: on by default, opens and closes the window, stays where it's dragged.
local minimapButton = _G.TalesMinimapButton
check(minimapButton ~= nil and minimapButton:IsShown() and TalesDB.showMinimapButton == true, "the minimap button shows by default")
minimapButton.scripts.OnClick(minimapButton)
check(TalesFrame:IsShown(), "the minimap button opens the window")
minimapButton.scripts.OnClick(minimapButton)
check(not TalesFrame:IsShown(), "the minimap button closes it again")
harness.cursor = { 500, 600 }   -- straight above the minimap's center
minimapButton.scripts.OnDragStart(minimapButton)
minimapButton.scripts.OnUpdate()
minimapButton.scripts.OnDragStop(minimapButton)
local point = minimapButton.point
check(TalesDB.minimapAngle == 90 and math.abs(point[4]) < 0.001 and point[5] == 80, "a drag moves it around the edge and keeps where")
TalesDB.showMinimapButton = false
addon.MinimapButton.Refresh()
check(not minimapButton:IsShown(), "the option hides it")

-- The map button: a child of the quest log (the D-pad only reaches the log's
-- descendants), docked outside the map's top-right corner.
local mapButton = _G.TalesMapButton
check(mapButton.parent == QuestMapFrame and mapButton.point[2] == WorldMapFrame and mapButton.point[1] == "TOPLEFT"
    and mapButton.point[3] == "TOPRIGHT", "the map button is the quest log's child, outside the map's top-right corner")
WorldMapFrame:Show()
mapButton.scripts.OnClick(mapButton)
check(TalesFrame:IsShown(), "the map button opens the window")
mapButton.scripts.OnClick(mapButton)
check(not TalesFrame:IsShown(), "the map button closes it again")
mapButton.scripts.OnClick(mapButton)
WorldMapFrame:Hide()
check(not TalesFrame:IsShown(), "opened over the map, it closes with the map")
SlashCmdList.TALES("")
WorldMapFrame:Show(); WorldMapFrame:Hide()
check(TalesFrame:IsShown(), "opened without the map, it stays when the map closes")
SlashCmdList.TALES("")
check(mapButton.point[4] == 4 and mapButton.point[5] == -10, "the map button sits 10 px below the map's top")

-- On a controller: the quest log's D-pad starts on the focused quest, else the
-- top quest; D-pad right from a quest jumps to the map button. Out of combat only.
harness.showLog({ { 4, "Second" }, { 99, "Other" } })
check(harness.buttons[1]["smartNavigationOverride-right"] == mapButton
    and harness.buttons[2]["smartNavigationOverride-right"] == mapButton, "D-pad right from a quest jumps to the map button")
WorldMapFrame:FocusQuests()
check(harness.navigationTarget[1] == WorldMapFrame and harness.navigationTarget[2] == harness.buttons[1],
    "no focused quest: the D-pad starts on the top quest")
harness.focusedQuestID = 99
WorldMapFrame:FocusQuests()
check(harness.navigationTarget[2] == harness.buttons[2], "the D-pad starts on the focused quest")
harness.navigationTarget = nil
harness.questLogFocused = false
WorldMapFrame:FocusQuests()
check(harness.navigationTarget == nil, "the D-pad is left alone while the map has it")
harness.questLogFocused = true
harness.inCombat = true
WorldMapFrame:FocusQuests()
harness.showLog({ { 7, "In combat" } })
check(harness.navigationTarget == nil and harness.buttons[1]["smartNavigationOverride-right"] == nil,
    "in combat the D-pad is left as the game sets it")
harness.inCombat = false
harness.hooks.QuestLogQuests_Update()
check(harness.buttons[1]["smartNavigationOverride-right"] == mapButton, "after combat the next update adds the jump")

-- Short tales (under Fewest steps, 3 by default): in the quest log, and in the
-- window's Short tab; Hide short tales takes them out of both.
local function tab(key) return _G["TalesFrameTab" .. ({ faction = 1, tales = 2, short = 3 })[key]] end
check(TalesDB.fewestSteps == 3 and TalesDB.hideShort == false, "by default a tale under 3 steps is short, and shown")
harness.showLog({ { 61, "Pair two" } })
check(harness.buttons[1].Text:GetText() == "Pair two |cff9d9d9d2/2|r", "a short tale's steps get their tag")
harness.buttons[1]:Enter()
check(hasLine("Trivial: step 2/2, 0 done"), "the tooltip gives its status")
SlashCmdList.TALES("")
check(tab("tales"):IsShown() and tab("short"):IsShown() and not tab("faction"):IsShown() and tab("tales").selected
    and tab("tales").template == "PanelTopTabButtonTemplate", "the window opens on its Tales tab, the game's top tabs")
check(tab("tales").point[2] == TalesFrame and tab("short").point[2] == tab("tales"), "the tabs sit side by side from the left")
check(row("Pair") == nil and row("Long") ~= nil, "the first tab leaves the short tales out")
check(TalesFrame.list.point[5] == -112 and TalesFrame.detail.point[5] == -112, "both panels sit under the tabs")
tab("short"):Click()
check(tab("short").selected and listedNames() == "Pair" and countText() == "1 tale", "the Short tab lists the short tales")
check(TalesFrame.heading:GetText() == "Short", "the list's heading names the open tab")
row("Pair"):Click()
check(find(function(widget) return (widget.text or ""):find("Trivial, 2 steps, level 19", 1, true) end) ~= nil,
    "the right side shows the picked short tale")
tab("short").scripts.OnEnter(tab("short"))
check((harness.tooltipLines[2] or ""):find("Tales under 3 steps (Fewest steps).", 1, true) == 1, "the tab's tooltip says which tales are short")
TalesDB.fewestSteps = 4
addon.Tale.Build()
addon.Window.Refresh()
check(listedNames() == "Short,Finished,Pair,Zone,Logged,High" and tab("short").selected,
    "Fewest steps 4: the 3-step tales are short too")
tab("tales"):Click()
check(listedNames() == "Long,Tier 0.5 set", "and the first tab keeps the longer ones")
tab("short"):Click()
TalesDB.fewestSteps = 2
addon.Tale.Build()
addon.Window.Refresh()
check(not tab("tales"):IsShown() and not tab("short"):IsShown() and row("Pair") ~= nil and row("Long") ~= nil,
    "Fewest steps 2: nothing is short, one list and no tabs")
check(TalesFrame.list.point[5] == -88 and TalesFrame.detail.point[5] == -88, "without tabs, the panels start higher up")
TalesDB.fewestSteps = 3
TalesDB.hideShort = true
addon.Tale.Build()
addon.Window.Refresh()
check(addon.Tale.Find(61) == nil and not tab("short"):IsShown() and row("Pair") == nil and row("Long") ~= nil,
    "Hide short tales: out of the quest log and the window, no tabs")
harness.showLog({ { 61, "Pair two" } })
check(harness.buttons[1].Text:GetText() == "Pair two", "their steps lose the tag")
TalesDB.hideShort = false
addon.Tale.Build()
addon.Window.Refresh()
check(addon.Tale.Find(61) ~= nil and tab("short"):IsShown() and tab("tales").selected, "off again: the Short tab is back")

-- Fewest steps in the window: the game's slider with steppers, right of the
-- search box; the Options page no longer has it.
local stepsSlider = TalesFrame.fewestSteps
check(stepsSlider.template == "MinimalSliderWithSteppersTemplate" and stepsSlider.LeftText:GetText() == "Fewest steps"
    and stepsSlider.RightText:GetText() == "3", "the window's Fewest steps slider shows the setting: 3")
check(addon.Settings.MostSteps() == 4, "the longest tale this character can do: the 6-step Horde one and the Tier 0.5 set don't count")
check(stepsSlider.minValue == 2 and stepsSlider.maxValue == 5 and addon.Settings.TierSetStop() == 5,
    "it goes from 2 to the longest tale, and one more stop for the Tier 0.5 set")
stepsSlider.Forward:Click()
check(TalesDB.fewestSteps == 4 and stepsSlider.RightText:GetText() == "4" and listedNames() == "Long,Tier 0.5 set",
    "its right arrow: Fewest steps 4, the Tales tab keeps the longer tales only")
tab("short"):Click()
check(row("Short") ~= nil and row("Pair") ~= nil, "and the 3-step tales join the Short tab")
tab("tales"):Click()
stepsSlider.Back:Click()
stepsSlider.Back:Click()
check(TalesDB.fewestSteps == 2 and not tab("short"):IsShown() and row("Pair") ~= nil, "at 2: one list, no tabs")
stepsSlider.Forward:Click()
check(TalesDB.fewestSteps == 3 and tab("short"):IsShown(), "back to 3: the Short tab is back")
stepsSlider.Forward:Click()
stepsSlider.Forward:Click()
check(TalesDB.fewestSteps == 5 and stepsSlider.RightText:GetText() == "T0.5" and listedNames() == "Tier 0.5 set",
    "its last stop, T0.5: the Tales tab holds only the Tier 0.5 set")
row("Tier 0.5 set"):Click()
check(stepText(20) ~= nil and stepText(20):IsVisible(), "a tale longer than any before shows all its steps: the 20th has its row")
stepsSlider.Back:Click()
stepsSlider.Back:Click()

-- The panels wear the game's menu art: the list the communities list's, the steps a spellbook page.
local function panelHasTexture(panel, test)
    for _, widget in ipairs(children(panel)) do
        if widget.kind == "Texture" and test(widget) then return true end
    end
    return false
end
local listPanel, detailPanel = TalesListScroll.parent, TalesDetailScroll.parent
check(not listPanel.Bg.shown and panelHasTexture(listPanel, function(texture) return texture.file == "Interface\\Common\\bluemenu-main" end),
    "the list lies on the communities list's art")
check(not detailPanel.Bg.shown and panelHasTexture(detailPanel, function(texture) return texture.atlas == "spellbook-background-evergreen-right" end),
    "the steps lie on a spellbook page")
-- Options > AddOns > Quests > Tales: List art and Page art, sliders over the game's art.
local listArtSlider, pageArtSlider = harness.sliders["List art"], harness.sliders["Page art"]
check(listArtSlider.minValue == 1 and listArtSlider.maxValue == #addon.PanelArt.LIST_ART
    and listArtSlider.formatter(1) == "Communities" and pageArtSlider.formatter(1) == "Spellbook",
    "List art and Page art: sliders named after the art, the current look first")
check(TalesDB.listArt == 1 and TalesDB.pageArt == 1, "by default, the communities list and the spellbook page")
local ornament = listPanel.ornaments[1]
harness.settingChanged("Tales_listArt", 2)
check(listPanel.art.atlas == "auctionhouse-background-index" and not ornament.shown,
    "another list art: the game's atlas, without the communities list's gold ornaments")
harness.settingChanged("Tales_listArt", 4)
check(listPanel.art.file == "Interface\\FrameGeneral\\UI-Background-Rock", "a tiled file art")
harness.settingChanged("Tales_pageArt", 2)
check(detailPanel.art.atlas == "QuestBG-Parchment", "another page art")
harness.settingChanged("Tales_listArt", 99)
check(listPanel.art.file == "Interface\\Common\\bluemenu-main" and ornament.shown, "an index out of the list: the first art, ornaments back")
harness.settingChanged("Tales_listArt", 1)
harness.settingChanged("Tales_pageArt", 1)
check(detailPanel.art.atlas == "spellbook-background-evergreen-right", "back to the spellbook page")

-- Window size: the game's resize grip in the corner, and Options > Text size.
check(TalesFrame.width == 700 and TalesFrame.height == 544 and TalesFrame.scale == 1, "the window opens at 700 x 544, unscaled")
local grip = TalesFrame.resizeGrip
check(grip.template == "PanelResizeButtonTemplate" and grip.maxWidth == 1920 and grip.maxHeight == 1080,
    "the game's resize grip, as large as the screen")
local detailContent = TalesDetailScroll.children[1]
local narrowContent = detailContent.width
TalesFrame:SetSize(900, 700)
check(detailContent.width == narrowContent + 200, "a wider window gives the steps the room")
-- Letting go of the grip anchors the window again (StopMovingOrSizing): its new
-- anchor is kept too, or the next login places the new size by the old anchor.
harness.anchorAfterStop = { "TOPLEFT", UIParent, "TOPLEFT", 120, -80 }
grip:OnMouseUp()
harness.anchorAfterStop = nil
check(TalesDB.size.width == 900 and TalesDB.size.height == 700, "the size is kept once the grip is let go")
local keptPosition = TalesDB.position
check(keptPosition and keptPosition.point == "TOPLEFT" and keptPosition.relativePoint == "TOPLEFT"
    and keptPosition.x == 120 and keptPosition.y == -80, "the place is kept too once the grip is let go")
local textSizeSlider = harness.sliders["Text size"]
check(textSizeSlider.minValue == 8 and textSizeSlider.maxValue == 20 and TalesDB.textSize == 12,
    "Text size: 8 to 20, 12 (the game's) by default")
harness.settingChanged("Tales_textSize", 18)
check(TalesFrame.scale == 1.5 and grip.maxWidth == 1280 and grip.maxHeight == 720 and TalesFrame.height == 700,
    "text size 18: the window scales by 18/12, and can't grow past the screen")
harness.settingChanged("Tales_textSize", 8)
check(math.abs(TalesFrame.scale - 8 / 12) < 1e-9, "text size 8: the game's 12 px text drawn at 8")
TalesDB.size = { width = 2000, height = 300 }
harness.settingChanged("Tales_textSize", 12)
check(TalesFrame.width == 1920 and TalesFrame.height == 544, "a kept size past the screen or under the smallest is brought back in")
TalesDB.size = nil
harness.settingChanged("Tales_textSize", 12)
check(TalesFrame.width == 700 and detailContent.width == narrowContent, "no kept size: back to 700 x 544")
TalesDB.textSize, TalesDB.windowScale = nil, 125
check(addon.Settings.Get().textSize == 15 and TalesDB.windowScale == nil, "1.4.0's Window size 125% becomes text size 15")
TalesDB.textSize = 12
local smallFonts = {}
for _, widget in ipairs(children(TalesFrame)) do
    if type(widget.font) == "string" and widget.font:find("Small") then smallFonts[#smallFonts + 1] = widget.font end
end
check(#smallFonts == 0, "no 10 px text in the window: 12 px at the least by default")
check(TalesFrame.title == "Tales of the Old Roads", "the title bar names the window")
local portraitContainer = TalesFrame.PortraitContainer
check(portraitContainer.portrait.file == "Interface\\WorldMap\\UI-World-Icon", "the portrait is the game's world globe")
check(TalesFrame.portraitTrail.file == "Interface\\AddOns\\Tales\\Code\\Media\\portrait-trail"
    and TalesFrame.portraitTrail.allPointsTo == portraitContainer.portrait
    and TalesFrame.portraitTrail.mask == portraitContainer.CircleMask, "the pencil trail lies over the globe, inside its circle")
check(TalesFrame.heading:GetText() == "Tales" and TalesFrame.heading.parent == listPanel,
    "\"Tales\" heads the list")
if not TalesFrame:IsShown() then SlashCmdList.TALES("") end
local pickedRow = find(function(widget) return widget.tale and widget:IsVisible() end)
local pickedName = pickedRow.tale.name   -- the click redraws the list: rows change tale
pickedRow:Click()
local detailTitle = find(function(widget)
    return widget.kind == "FontString" and widget.text == pickedName and not widget.parent.tale
end)
check(detailTitle.parent == detailPanel, "the right side's title stays put while its steps scroll")
check(TalesFrame.heading.underline.atlas == "Options_HorizontalDivider"
    and detailTitle.underline.atlas == "Options_HorizontalDivider", "both headings have a line under them")
check(TalesFrame.heading.font == detailTitle.font, "both headings are the same size")
check(detailTitle.color == nil, "the right side's title keeps the parchment font's dark color")

-- The popup (Popup.lua): its secure Reload makes it protected, so in a fight
-- the game blocks hiding it. Closing it there waits for the fight's end.
addon.Popup.Show({ text = "Popup", copyText = "https://example", buttons = { { text = "Reload", reload = true }, { text = "Close" } } })
local popup = addon.Popup.frame
local closeButton
for _, button in ipairs(popup.buttons) do
    if button.text == "Close" and button.shown then closeButton = button end
end
check(popup.shown and closeButton ~= nil and popup.editBox.focused, "the popup opens with its Close, the copy line taking the keys")
harness.inCombat = true
closeButton:Click()
check(#harness.blocked == 0 and popup.shown, "Close in a fight: nothing the game blocks, the popup still open")
check(popup.editBox.focused == false, "Close in a fight: the copy line lets the keys go at once")
harness.inCombat = false
harness.fire("PLAYER_REGEN_ENABLED")
check(not popup.shown and #harness.blocked == 0, "the fight over: the popup closes, nothing blocked")
addon.Popup.Show({ text = "Popup", copyText = "https://example", buttons = { { text = "Reload", reload = true }, { text = "Later" } } })
harness.inCombat = true
popup.editBox.scripts.OnEscapePressed(popup.editBox)
addon.Popup.Show({ text = "Second popup", buttons = { { text = "Close" } } })
harness.inCombat = false
harness.fire("PLAYER_REGEN_ENABLED")
check(#harness.blocked == 0 and popup.shown and popup.text.text == "Second popup" and popup.buttons[1].text == "Close",
    "Escape in a fight, another popup asked for: closed, then the new one opens after the fight")
harness.blocked = {}
addon.Popup.Show({ text = "Popup" })
harness.inCombat = true
addon.Popup.Hide()
harness.inCombat = false
addon.Popup.Show({ text = "Popup again" })
harness.fire("PLAYER_REGEN_ENABLED")
check(popup.shown and popup.text.text == "Popup again" and #harness.blocked == 0,
    "a popup opened after a fight's close stays open when the fight's end comes")
addon.Popup.Hide()
-- Reload is registered for press and release; the macro runs on one of the two
-- clicks, and what's done before the reload runs once, with that click.
for _, useKeyDown in ipairs({ true, false }) do
    local beforeReloadRuns = 0
    addon.Popup.Show({ text = "Popup", buttons = { { text = "Reload", reload = true,
        beforeReload = function() beforeReloadRuns = beforeReloadRuns + 1 end } } })
    harness.actionButtonUseKeyDown = useKeyDown
    harness.pressAndRelease(popup.reloadButton)
    check(beforeReloadRuns == 1, "before the reload: run once, ActionButtonUseKeyDown " .. tostring(useKeyDown))
end
harness.actionButtonUseKeyDown = true
addon.Popup.Hide()
-- With the controller, A clicks the first button and B the last. B or a click
-- closing it in a fight lets them go at once: A (often Jump) no longer reloads.
InputUtil = { IsGamepadUIEnabled = function() return true end }
local reloadLater = { text = "Popup", buttons = { { text = "Reload", reload = true }, { text = "Later" } } }
addon.Popup.Show(reloadLater)
harness.pressKey("PAD1")
check(harness.reloads == 1, "controller: A clicks Reload")
for _, closeWith in ipairs({ "B", "a click on Later" }) do
    harness.reloads, harness.blocked = 0, {}
    addon.Popup.Show(reloadLater)
    harness.inCombat = true
    if closeWith == "B" then harness.pressKey("PAD2") else popup.buttons[1]:Click() end
    harness.pressKey("PAD1")
    check(harness.reloads == 0 and #harness.blocked == 0, "closed with " .. closeWith .. " in a fight: A no longer reloads")
    harness.inCombat = false
    harness.fire("PLAYER_REGEN_ENABLED")
    check(not popup.shown and #harness.blocked == 0, "closed with " .. closeWith .. " in a fight: closed after it")
end
InputUtil = nil

print(failures == 0 and "all passed" or (failures .. " failed"))
os.exit(failures == 0 and 0 or 1)
