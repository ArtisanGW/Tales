-- Quest Series (proof of concept)
-- Wowhead's quest series for WoW Forever: a browse window of the series you
-- can do, and their steps in the game's quest log.
-- A vanilla addon: it uses only the game, never another addon. Its own event
-- frame, slash command (/qser), addon compartment entry, minimap and map
-- buttons, Options page and saved variables (QuestSeriesDB). The series lookup
-- is Code/Series.lua, the quest log tags Code/QuestLogTags.lua, the window
-- Code/Window.lua.
local ADDON, addon = ...

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON then
        QuestSeriesDB = QuestSeriesDB or {}
        QuestSeriesDB.filters = QuestSeriesDB.filters or {}
        addon.Settings.Register()
    elseif event == "PLAYER_LOGIN" then
        local playerFaction = UnitFactionGroup("player")
        local _, playerClass = UnitClass("player")
        addon.Series.Build(playerFaction, playerClass)
        addon.QuestLogTags.Hook()
        addon.MinimapButton.Refresh()
        addon.MapButton.Build()
    end
end)

SLASH_QUESTSERIES1 = "/qser"
SLASH_QUESTSERIES2 = "/questseries"
SlashCmdList.QUESTSERIES = function() addon.Window.Toggle() end

-- The toc's AddonCompartmentFunc.
function QuestSeries_OnAddonCompartmentClick()
    addon.Window.Toggle()
end
