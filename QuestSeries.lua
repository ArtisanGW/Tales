-- Quest Series (proof of concept)
-- Wowhead's quest series for WoW Forever, shown in the game's quest log.
-- A vanilla addon: it uses only the game, never another addon. Its own event
-- frame and slash command (/qser). The series lookup is Code/Series.lua, the
-- quest log tags Code/QuestLogTags.lua.
local _, addon = ...

local function print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66bbffQuest Series:|r " .. message)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
    local playerFaction = UnitFactionGroup("player")
    local _, playerClass = UnitClass("player")
    addon.Series.Build(playerFaction, playerClass)
    addon.QuestLogTags.Hook()
end)

local function listStarted()
    local started = addon.Series.Started()
    if #started == 0 then
        print("No series started.")
        return
    end
    print("Series started:")
    for _, entry in ipairs(started) do
        local series = entry.series
        print(("- %s (%d): %d/%d done"):format(series.name, series.level, entry.stepsDone, #series.steps))
    end
end

SLASH_QUESTSERIES1 = "/qser"
SLASH_QUESTSERIES2 = "/questseries"
SlashCmdList.QUESTSERIES = listStarted
