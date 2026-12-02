-- Tales
-- Wowhead's quest series for WoW Forever: a browse window of the tales you
-- can do, and their steps in the game's quest log.
-- It uses the game and QuestieDB, through QuestieDB's public API (LibQuestieDB,
-- QuestieData.lua); Waypoint UI's API only behind its off-by-default option
-- (Tale.lua). Its own event frame, slash command (/tales), addon compartment
-- entry, minimap and map buttons, Options page and saved variables (TalesDB). The tale lookup
-- is Code/Tale.lua, the quest log tags Code/QuestLogTags.lua, the window
-- Code/Window.lua.
--
-- Files, one job each (in the .toc's load order):
--   SettingsGroup.lua       the Options > AddOns row our Quests addons share
--   Data/TaleData.lua       generated: the tales and their steps
--   Data/QuestRewards.lua   generated: each quest's rewards
--   Data/DungeonQuests.lua  generated: the tales' quests the game tags Dungeon
--   Data/TierSet.lua        generated: the Tier 0.5 quest line
--   KeyLegend.lua           the bar of controller keys, drawn like the game's own
--   ControllerFocus.lua     the window's own controller focus
--   QuestieData.lua         what QuestieDB knows of a quest: giver, breadcrumb, races
--   Tale.lua                which tale a quest belongs to, and how far you are
--   QuestLogTags.lua        quest log: "2/15" after each tale step's title
--   Browse.lua              the window's list: your tales, filtered and in order
--   TaleDetail.lua          the window's right side: the picked tale and its steps
--   PanelArt.lua            the window's panels in the look of the game's menus
--   Window.lua              the browse window
--   Popup.lua               a popup in the game's style
--   Settings.lua            the Options page
--   MinimapButton.lua       the minimap button
--   MapButton.lua           the button beside the map window
--   Tales.lua               saved settings, events, /tales
local addonName, addon = ...

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(_, event, loadedName)
    if event == "ADDON_LOADED" and loadedName == addonName then
        TalesDB = TalesDB or {}
        TalesDB.filters = TalesDB.filters or {}
        TalesDB.showTrivial = nil   -- the old Trivial series option, now Fewest steps and Hide short tales
        addon.Settings.Register()
    elseif event == "PLAYER_LOGIN" then
        addon.Tale.Build()
        addon.QuestLogTags.Hook()
        addon.MinimapButton.Refresh()
        addon.MapButton.Build()
    end
end)

SLASH_TALES1 = "/tales"
SlashCmdList.TALES = function() addon.Window.Toggle() end

-- For other addons, such as a leveling guide: opens the window (never closes
-- it) on the tale that has this quest as a step; with no quest, or a quest in
-- no tale, just opens it. Returns true when a tale was picked.
function Tales_Show(questID)
    local place = questID and addon.Tale.Find(questID)
    addon.Window.Show(place and place.tale)
    return place ~= nil
end

-- The toc's AddonCompartmentFunc.
function Tales_OnAddonCompartmentClick()
    addon.Window.Toggle()
end
