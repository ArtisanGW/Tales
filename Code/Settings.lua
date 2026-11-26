-- The Options page (Options > AddOns > Quest Series): plain settings only, so
-- the page stays controller-safe.
--   showMinimapButton: the minimap button (MinimapButton.lua; on).
--   showTrivial: the Trivial series, of 2 steps, in the window and the quest log (Series.lua; off).
local _, addon = ...
local Settings_ = {
    DEFAULTS = { showMinimapButton = true, showTrivial = false },
}
addon.Settings = Settings_

function Settings_.Get()
    for key, defaultValue in pairs(Settings_.DEFAULTS) do
        if QuestSeriesDB[key] == nil then QuestSeriesDB[key] = defaultValue end
    end
    return QuestSeriesDB
end

function Settings_.Register()
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
    local category = Settings.RegisterVerticalLayoutCategory("Quest Series")
    local minimapSetting = Settings.RegisterAddOnSetting(category, "QuestSeries_showMinimapButton", "showMinimapButton", Settings_.Get(),
        Settings.VarType.Boolean, "Minimap button", Settings_.DEFAULTS.showMinimapButton)
    Settings.CreateCheckbox(category, minimapSetting, "A button on the minimap's edge that opens the quest series window.\n\nOff, /qser or the AddOns menu opens it.")
    Settings.SetOnValueChangedCallback("QuestSeries_showMinimapButton", function() addon.MinimapButton.Refresh() end)
    local trivialSetting = Settings.RegisterAddOnSetting(category, "QuestSeries_showTrivial", "showTrivial", Settings_.Get(),
        Settings.VarType.Boolean, "Trivial series", Settings_.DEFAULTS.showTrivial)
    Settings.CreateCheckbox(category, trivialSetting, "Also the series of only 2 steps, as Trivial, in the window and the quest log.")
    Settings.SetOnValueChangedCallback("QuestSeries_showTrivial", function()
        addon.Series.Build()
        addon.Window.Refresh()
    end)
    Settings.RegisterAddOnCategory(category)
end
