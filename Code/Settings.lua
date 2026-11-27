-- The Options page (Options > AddOns > Tales): plain settings only, so
-- the page stays controller-safe. The window's Options button opens it
-- (Settings_.Open).
--   showMinimapButton: the minimap button (MinimapButton.lua; on).
--   fewestSteps: series with fewer steps are short, in the window's Short tab (Series.lua; 3); set by the
--     window's Fewest steps slider only (Window.lua, Settings_.SetFewestSteps).
--   hideShort: the short series out of the window and the quest log (Series.lua; off).
--   listArt, pageArt: the art behind the window's list and steps, a PanelArt.LIST_ART
--     and PAGE_ART index (Window.ShowArt; 1, the communities list and the spellbook page).
local _, addon = ...
local Settings_ = {
    DEFAULTS = { showMinimapButton = true, fewestSteps = 3, hideShort = false, listArt = 1, pageArt = 1 },
}
addon.Settings = Settings_

local category

function Settings_.Get()
    for key, defaultValue in pairs(Settings_.DEFAULTS) do
        if TalesDB[key] == nil then TalesDB[key] = defaultValue end
    end
    return TalesDB
end

-- The most steps a series this character can do has, the Tier 0.5 set left
-- out: the Fewest steps slider's top.
function Settings_.MostSteps()
    local most = 2
    for _, series in ipairs(addon.Series.ForPlayer()) do
        if not series.tierSet then most = math.max(most, #series.steps) end
    end
    return most
end

-- With a Tier 0.5 set for this character, the slider's one more stop past
-- MostSteps: only the set is long enough for the Tales tab. Else nil.
function Settings_.TierSetStop()
    for _, series in ipairs(addon.Series.ForPlayer()) do
        if series.tierSet then return Settings_.MostSteps() + 1 end
    end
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

    local hideSetting = Settings.RegisterAddOnSetting(category, "Tales_hideShort", "hideShort", Settings_.Get(),
        Settings.VarType.Boolean, "Hide short series", Settings_.DEFAULTS.hideShort)
    Settings.CreateCheckbox(category, hideSetting, "Takes the series under the Tales window's Fewest steps out of the window and the quest log.")
    Settings.SetOnValueChangedCallback("Tales_hideShort", seriesChanged)

    local function artSlider(key, label, artList, tip)
        local setting = Settings.RegisterAddOnSetting(category, "Tales_" .. key, key, Settings_.Get(),
            Settings.VarType.Number, label, Settings_.DEFAULTS[key])
        local sliderOptions = Settings.CreateSliderOptions(1, #artList, 1)
        sliderOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            return artList[math.floor(value + 0.5)].name
        end)
        Settings.CreateSlider(category, setting, sliderOptions, tip)
        Settings.SetOnValueChangedCallback("Tales_" .. key, function() addon.Window.ShowArt() end)
    end
    artSlider("listArt", "List art", addon.PanelArt.LIST_ART, "The game's art behind the Tales window's list.")
    artSlider("pageArt", "Page art", addon.PanelArt.PAGE_ART, "The game's art behind the Tales window's steps.")
    Settings.RegisterAddOnCategory(category)
end

-- The window's Fewest steps slider.
function Settings_.SetFewestSteps(value)
    if Settings_.Get().fewestSteps == value then return end
    TalesDB.fewestSteps = value
    seriesChanged()
end

-- Opens Options > AddOns > Tales.
function Settings_.Open()
    if category then Settings.OpenToCategory(category:GetID()) end
end
