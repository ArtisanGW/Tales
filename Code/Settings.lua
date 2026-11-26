-- The Options page (Options > AddOns > Quest Series): plain settings only, so
-- the page stays controller-safe.
--   showMinimapButton: the minimap button (MinimapButton.lua; on).
local _, addon = ...
local Settings_ = {
    DEFAULTS = { showMinimapButton = true },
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
    local setting = Settings.RegisterAddOnSetting(category, "QuestSeries_showMinimapButton", "showMinimapButton", Settings_.Get(),
        Settings.VarType.Boolean, "Minimap button", Settings_.DEFAULTS.showMinimapButton)
    Settings.CreateCheckbox(category, setting, "A button on the minimap's edge that opens the quest series window.\n\nOff, /qser or the AddOns menu opens it.")
    Settings.SetOnValueChangedCallback("QuestSeries_showMinimapButton", function() addon.MinimapButton.Refresh() end)
    Settings.RegisterAddOnCategory(category)
end
