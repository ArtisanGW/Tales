-- The Options page (Options > AddOns > Quests > Tales): plain settings only, so
-- the page stays controller-safe. The window's Options button opens it
-- (TalesSettings.Open).
--   showMinimapButton: the minimap button (MinimapButton.lua; on).
--   fewestSteps: tales with fewer steps are short, in the window's Short tab (Tale.lua; 3); set by the
--     window's Fewest steps slider only (Window.lua, TalesSettings.SetFewestSteps).
--   hideShort: the short tales out of the window and the quest log (Tale.lua; off).
--   waypointUIPin: the Map pin goes through Waypoint UI's API (its beam named after the
--     quest) when Waypoint UI is there (Tale.ShowPlace; off).
--   textSize: the window's text size, 8 to 20; the whole window scales with it, so
--     nothing overlaps: at 12, the game's text size, it is as built (Window.ApplyScale; 12).
--     1.4.0 kept windowScale (100 to 150%) instead: Get turns it into the same text size.
--   listArt, pageArt: the art behind the window's list and steps, a PanelArt.LIST_ART
--     and PAGE_ART index (Window.ShowArt; 1, the communities list and the spellbook page).
local _, addon = ...
-- addon.Settings: named TalesSettings here, as Settings is the game's own settings API.
local TalesSettings = {
    DEFAULTS = { showMinimapButton = true, fewestSteps = 3, hideShort = false, waypointUIPin = false,
        textSize = 12, listArt = 1, pageArt = 1 },
    TEXT_SIZE_LOWEST = 8, TEXT_SIZE_HIGHEST = 20,
}
addon.Settings = TalesSettings

local category

-- Waypoint UI, the addon the Waypoint UI pin option goes through: named here
-- only to check it's installed and to give its CurseForge page; Tale.lua
-- calls its API only with the option on.
local WAYPOINT_UI = {
    NAME = "WaypointUI", TITLE = "Waypoint UI", LINK = "https://www.curseforge.com/wow/addons/waypointui",
}

local function WaypointUIInstalled()
    local addOns = C_AddOns
    if not (addOns and addOns.DoesAddOnExist) then return false end
    local succeeded, exists = pcall(addOns.DoesAddOnExist, WAYPOINT_UI.NAME)
    return succeeded and exists == true
end

-- Its link to copy, and a Reload for once it's installed (Popup.lua).
local function ShowWaypointUILink()
    addon.Popup.Show({
        text = "To get " .. WAYPOINT_UI.TITLE .. ":\n"
            .. "• Copy the link (Ctrl+C)\n"
            .. "• Install it\n"
            .. "• Reload",
        copyText = WAYPOINT_UI.LINK,
        buttons = { { text = "Reload", reload = true }, { text = "Close" } },
    })
end

function TalesSettings.Get()
    if TalesDB.windowScale then
        TalesDB.textSize = TalesDB.textSize or math.floor(TalesDB.windowScale * TalesSettings.DEFAULTS.textSize / 100 + 0.5)
        TalesDB.windowScale = nil
    end
    for key, defaultValue in pairs(TalesSettings.DEFAULTS) do
        if TalesDB[key] == nil then TalesDB[key] = defaultValue end
    end
    return TalesDB
end

-- The most steps a tale this character can do has, the Tier 0.5 set left
-- out: the Fewest steps slider's top.
function TalesSettings.MostSteps()
    local most = 2
    for _, tale in ipairs(addon.Tale.ForPlayer()) do
        if not tale.tierSet then most = math.max(most, #tale.steps) end
    end
    return most
end

-- With a Tier 0.5 set for this character, the slider's one more stop past
-- MostSteps: only the set is long enough for the Tales tab. Else nil.
function TalesSettings.TierSetStop()
    for _, tale in ipairs(addon.Tale.ForPlayer()) do
        if tale.tierSet then return TalesSettings.MostSteps() + 1 end
    end
end

local function taleChanged()
    addon.Tale.Build()
    addon.Window.Refresh()
end

function TalesSettings.Register()
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
    local layout
    category, layout = addon.SettingsGroup.Register("Quests", "Tales of the Old Roads")
    local minimapSetting = Settings.RegisterAddOnSetting(category, "Tales_showMinimapButton", "showMinimapButton", TalesSettings.Get(),
        Settings.VarType.Boolean, "Minimap button", TalesSettings.DEFAULTS.showMinimapButton)
    Settings.CreateCheckbox(category, minimapSetting, "A button on the minimap's edge that opens Tales of the Old Roads.\n\nOff, /tales or the AddOns menu opens it.")
    Settings.SetOnValueChangedCallback("Tales_showMinimapButton", function() addon.MinimapButton.Refresh() end)

    local hideSetting = Settings.RegisterAddOnSetting(category, "Tales_hideShort", "hideShort", TalesSettings.Get(),
        Settings.VarType.Boolean, "Hide short tales", TalesSettings.DEFAULTS.hideShort)
    Settings.CreateCheckbox(category, hideSetting, "Takes the tales under the window's Fewest steps out of the window and the quest log.")
    Settings.SetOnValueChangedCallback("Tales_hideShort", taleChanged)

    local waypointUISetting = Settings.RegisterAddOnSetting(category, "Tales_waypointUIPin", "waypointUIPin",
        TalesSettings.Get(), Settings.VarType.Boolean, "Waypoint UI pin", TalesSettings.DEFAULTS.waypointUIPin)
    Settings.CreateCheckbox(category, waypointUISetting, "With the Waypoint UI addon, the Map pin goes through it: "
        .. "its beam to the quest giver, named after the quest.\n\n"
        .. "Off, or without Waypoint UI, the game's own map pin.")
    if not WaypointUIInstalled() and layout and CreateSettingsButtonInitializer then
        layout:AddInitializer(CreateSettingsButtonInitializer(WAYPOINT_UI.TITLE, "Get the addon", ShowWaypointUILink,
            "Waypoint UI: a beam in the world to your map pin.\n\nA separate addon; Tales of the Old Roads works without it.", true))
    end

    local textSizeSetting = Settings.RegisterAddOnSetting(category, "Tales_textSize", "textSize", TalesSettings.Get(),
        Settings.VarType.Number, "Text size", TalesSettings.DEFAULTS.textSize)
    local textSizeOptions = Settings.CreateSliderOptions(TalesSettings.TEXT_SIZE_LOWEST, TalesSettings.TEXT_SIZE_HIGHEST, 1)
    textSizeOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
    Settings.CreateSlider(category, textSizeSetting, textSizeOptions,
        "The size of the Tales window and its text. 12 is the game's text size.\n\n"
        .. "With a mouse, the window's bottom right corner also drags it wider or taller.")
    Settings.SetOnValueChangedCallback("Tales_textSize", function() addon.Window.ApplyScale() end)

    local function artSlider(key, label, artList, tip)
        local setting = Settings.RegisterAddOnSetting(category, "Tales_" .. key, key, TalesSettings.Get(),
            Settings.VarType.Number, label, TalesSettings.DEFAULTS[key])
        local sliderOptions = Settings.CreateSliderOptions(1, #artList, 1)
        sliderOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            return artList[math.floor(value + 0.5)].name
        end)
        Settings.CreateSlider(category, setting, sliderOptions, tip)
        Settings.SetOnValueChangedCallback("Tales_" .. key, function() addon.Window.ShowArt() end)
    end
    artSlider("listArt", "List art", addon.PanelArt.LIST_ART, "The game's art behind the Tales window's list.")
    artSlider("pageArt", "Page art", addon.PanelArt.PAGE_ART, "The game's art behind the Tales window's steps.")
end

-- The window's Fewest steps slider.
function TalesSettings.SetFewestSteps(value)
    if TalesSettings.Get().fewestSteps == value then return end
    TalesDB.fewestSteps = value
    taleChanged()
end

-- Opens Options > AddOns > Quests > Tales.
function TalesSettings.Open()
    if category then Settings.OpenToCategory(category:GetID()) end
end
