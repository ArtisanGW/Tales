-- Quest Series with stand-ins for the game.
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

-- The real data loads, and the longest Alliance series starts with quest 95.
do
    local addon = {}
    assert(loadfile("Data/SeriesData.lua"))("QuestSeries", addon)
    check(#addon.SeriesList > 300, "the generated data holds the series")
    local sven = addon.SeriesList[1]
    check(sven.name == "Sven's Revenge" and #sven.steps == 15 and sven.steps[1][1] == 95, "Sven's Revenge: 15 steps from quest 95")
end

local SERIES = {
    { name = "Short", status = "routine", faction = "Both", classes = {}, level = 10, steps = { { 1 }, { 2 }, { 3 } } },
    { name = "Long", status = "epic", faction = "Alliance", classes = {}, level = 20, steps = { { 1 }, { 4 }, { 5, 6 }, { 7 } } },
    { name = "Horde only", status = "immersive", faction = "Horde", classes = {}, level = 30, steps = { { 8 }, { 9 }, { 10 } } },
    { name = "Mage only", status = "immersive", faction = "Both", classes = { "MAGE" }, level = 30, steps = { { 11 }, { 12 }, { 13 } } },
    { name = "Logged", status = "routine", faction = "Both", classes = {}, level = 25, steps = { { 20 }, { 21 }, { 22 } } },
}

local addon = harness.login(SERIES, "Alliance", "WARRIOR")

-- Lookups: other faction's and class's series are left out; a shared quest goes to the longest series.
check(addon.Series.Find(8) == nil, "a Horde series is left out for an Alliance character")
check(addon.Series.Find(11) == nil, "a mage series is left out for a warrior")
check(addon.Series.Find(1).series.name == "Long", "a quest in two series belongs to the longest")
check(addon.Series.Find(6).step == 3, "either quest of a step gets that step's number")

-- Quest log tags, after the game's own update.
harness.showLog({ { 4, "Second" }, { 99, "Not in a series" } })
check(harness.buttons[1].Text:GetText() == "Second |cff9d9d9d2/4|r", "a step gets its 2/4 tag")
check(harness.buttons[2].Text:GetText() == "Not in a series", "a quest outside every series is left as the game wrote it")
harness.hooks.QuestLogQuests_Update()
check(harness.buttons[1].Text:GetText() == "Second |cff9d9d9d2/4|r", "a second update doesn't tag twice")

-- A tag that would wrap the title onto a new line is left out.
harness.showLog({ { 4, "Twenty characters ok", 26 } })
check(harness.buttons[1].Text:GetText() == "Twenty characters ok", "a tag that would wrap the title is left out")

-- Tooltip: the series, its status and progress.
harness.done[1] = true
harness.showLog({ { 4, "Second" } })
harness.buttons[1]:Enter()
check(hasLine("Long"), "the tooltip names the series")
check(hasLine("Epic: step 2/4, 1 done"), "the tooltip gives status, step and steps done")
harness.buttons[1]:Enter()
check(#harness.tooltipLines == 3, "the tooltip hook is added once per button")

-- Progress: a step is done when either of its quests is.
harness.done[6] = true
local stepsDone, nextStep = addon.Series.Progress(addon.Series.Find(1).series)
check(stepsDone == 2 and nextStep == 2, "steps done count either quest of a step; next is the first not done")

-- /qser lists started series only, by level.
harness.log = { 21 }
harness.chat = {}
SlashCmdList.QUESTSERIES("")
check(harness.chat[1]:find("Series started:", 1, true) ~= nil, "/qser has a header")
check(harness.chat[2]:find("- Short (10): 1/3 done", 1, true) ~= nil, "a series with a step done is started")
check(harness.chat[3]:find("- Long (20): 2/4 done", 1, true) ~= nil, "started series come by level")
check(harness.chat[4]:find("- Logged (25): 0/3 done", 1, true) ~= nil, "a series with a quest in the log is started")
check(#harness.chat == 4, "series not started aren't listed")

print(failures == 0 and "all passed" or (failures .. " failed"))
os.exit(failures == 0 and 0 or 1)
