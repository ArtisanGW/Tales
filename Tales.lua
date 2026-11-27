-- Tales (proof of concept)
-- Wowhead's quest series for WoW Forever: a browse window of the series you
-- can do, and their steps in the game's quest log.
-- A vanilla addon: it uses only the game, never another addon. Its own event
-- frame, slash command (/tales), addon compartment entry, minimap and map
-- buttons, Options page and saved variables (TalesDB). The series lookup
-- is Code/Series.lua, the quest log tags Code/QuestLogTags.lua, the window
-- Code/Window.lua.
local ADDON, addon = ...

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON then
        TalesDB = TalesDB or {}
        TalesDB.filters = TalesDB.filters or {}
        TalesDB.showTrivial = nil   -- the old Trivial series option, now Fewest steps and Hide short series
        addon.Settings.Register()
    elseif event == "PLAYER_LOGIN" then
        addon.Series.Build()
        addon.QuestLogTags.Hook()
        addon.MinimapButton.Refresh()
        addon.MapButton.Build()
    end
end)

SLASH_TALES1 = "/tales"
SlashCmdList.TALES = function() addon.Window.Toggle() end

-- The toc's AddonCompartmentFunc.
function Tales_OnAddonCompartmentClick()
    addon.Window.Toggle()
end
