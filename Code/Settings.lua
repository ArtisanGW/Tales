-- The Options page (Options > AddOns > Tales): plain settings only, so
-- the page stays controller-safe. The window's Options button opens it
-- (Settings_.Open).
--   showMinimapButton: the minimap button (MinimapButton.lua; on).
--   fewestSteps: series with fewer steps are short, in the window's Short tab (Series.lua, Window.lua; 3);
--     the window has the same slider (Settings_.SetFewestSteps).
--   hideShort: the short series out of the window and the quest log (Series.lua; off).
local _, addon = ...
local Settings_ = {
    DEFAULTS = { showMinimapButton = true, fewestSteps = 3, hideShort = false },
    FEWEST_STEPS_TIP = "Series with fewer steps go to the Short tab of the Tales window.\n\nAt 2, all series are in one list.",
}
addon.Settings = Settings_

local category

function Settings_.Get()
    for key, defaultValue in pairs(Settings_.DEFAULTS) do
        if TalesDB[key] == nil then TalesDB[key] = defaultValue end
    end
    return TalesDB
end

-- The most steps a series has: the Fewest steps slider's top.
function Settings_.MostSteps()
    local most = 2
    for _, series in ipairs(addon.SeriesList) do most = math.max(most, #series.steps) end
    return most
end

local function seriesChanged()
    addon.Series.Build()
    addon.Window.Refresh()
end

function Settings_.Register()
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
    category = Settings.RegisterVerticalLayoutCategory("Tales")
    local minimapSetting = Settings.RegisterAddOnSetting(category, "Tales_showMinimapButton", "showMinimapButton", Settings_.Get(),
        Settings.VarType.Boolean, "Minimap button", Settings_.DEFAULTS.showMinimapButton)
    Settings.CreateCheckbox(category, minimapSetting, "A button on the minimap's edge that opens the Tales window.\n\nOff, /tales or the AddOns menu opens it.")
    Settings.SetOnValueChangedCallback("Tales_showMinimapButton", function() addon.MinimapButton.Refresh() end)

    local fewestSetting = Settings.RegisterAddOnSetting(category, "Tales_fewestSteps", "fewestSteps", Settings_.Get(),
        Settings.VarType.Number, "Fewest steps", Settings_.DEFAULTS.fewestSteps)
    local sliderOptions = Settings.CreateSliderOptions(2, Settings_.MostSteps(), 1)
    local rightLabel = MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label
        and MinimalSliderWithSteppersMixin.Label.Right
    if rightLabel and sliderOptions.SetLabelFormatter then
        sliderOptions:SetLabelFormatter(rightLabel, function(value) return tostring(math.floor((tonumber(value) or 0) + 0.5)) end)
    end
    Settings.CreateSlider(category, fewestSetting, sliderOptions, Settings_.FEWEST_STEPS_TIP)
    Settings.SetOnValueChangedCallback("Tales_fewestSteps", seriesChanged)

    local hideSetting = Settings.RegisterAddOnSetting(category, "Tales_hideShort", "hideShort", Settings_.Get(),
        Settings.VarType.Boolean, "Hide short series", Settings_.DEFAULTS.hideShort)
    Settings.CreateCheckbox(category, hideSetting, "Takes the series under Fewest steps out of the Tales window and the quest log.")
    Settings.SetOnValueChangedCallback("Tales_hideShort", seriesChanged)
    Settings.RegisterAddOnCategory(category)
end

-- The window's Fewest steps slider: through the Options page's setting when
-- it's registered, so its slider follows.
function Settings_.SetFewestSteps(value)
    if Settings_.Get().fewestSteps == value then return end
    if category then
        Settings.SetValue("Tales_fewestSteps", value)
    else
        TalesDB.fewestSteps = value
        seriesChanged()
    end
end

-- Opens Options > AddOns > Tales.
function Settings_.Open()
    if category then Settings.OpenToCategory(category:GetID()) end
end
