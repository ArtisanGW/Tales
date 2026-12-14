-- Tales: Wowhead's quest series for WoW Forever, browsed in a window and tagged
-- in the quest log. QuestieDB via LibQuestieDB only; Waypoint UI only behind
-- its off-by-default option. This file: saved settings, events, /tales.
local addonName, addon = ...

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(_, event, loadedName)
    if event == "ADDON_LOADED" and loadedName == addonName then
        TalesDB = TalesDB or {}
        TalesDB.filters = TalesDB.filters or {}
        -- The old Trivial series option, now Fewest steps and Hide short tales.
        TalesDB.showTrivial = nil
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
