-- A popup like the game's (DialogBorderTemplate), not StaticPopup: our code
-- there breaks controller navigation. Reload is a secure /reload button (addon
-- code can't call ReloadUI()); holding it, the popup opens only out of combat.
local _, addon = ...

local Popup = { WIDTH = 440, BUTTON_WIDTH = 170, BUTTON_HEIGHT = 24, BUTTONS = 3, HINT_HEIGHT = 18 }
addon.Popup = Popup

local frame, combatEnd
-- What waits for the fight's end: the options to open with, a close, and
-- giving the controller's buttons back.
local pendingOptions, closeAfterCombat, releaseAfterCombat

local function waitForCombatEnd()
    if not combatEnd then
        combatEnd = CreateFrame("Frame")
        combatEnd:SetScript("OnEvent", function(self)
            self:UnregisterEvent("PLAYER_REGEN_ENABLED")
            -- the close first: a popup asked for after it opens
            if closeAfterCombat then closeAfterCombat = false; frame:Hide() end
            if releaseAfterCombat then
                releaseAfterCombat = false
                if not frame:IsShown() then ClearOverrideBindings(frame) end
            end
            if pendingOptions then local waiting = pendingOptions; pendingOptions = nil; Popup.Show(waiting) end
        end)
    end
    combatEnd:RegisterEvent("PLAYER_REGEN_ENABLED")
end

local function close()
    -- The keys go back to the game now, also in a fight.
    frame.editBox:ClearFocus()
    if InCombatLockdown() then
        closeAfterCombat = true
        waitForCombatEnd()
        return
    end
    frame:Hide()
end

local function build()
    frame = CreateFrame("Frame", "TalesPopup", UIParent, "SecureHandlerBaseTemplate")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetWidth(Popup.WIDTH)
    -- Where the game's popups open.
    frame:SetPoint("TOP", UIParent, "TOP", 0, -135)
    frame.Border = CreateFrame("Frame", nil, frame, "DialogBorderTemplate")
    frame.Border:SetAllPoints()

    frame.text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.text:SetPoint("TOP", frame, "TOP", 0, -20)
    frame.text:SetWidth(Popup.WIDTH - 50)

    frame.editBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    frame.editBox:SetSize(Popup.WIDTH - 70, 24)
    frame.editBox:SetPoint("TOP", frame.text, "BOTTOM", 0, -12)
    frame.editBox:SetAutoFocus(false)
    frame.editBox:SetScript("OnEscapePressed", close)

    -- Plain buttons (protected, to let A and B go in a fight), and one secure
    -- Reload (created now, out of combat).
    frame.buttons = {}
    for index = 1, Popup.BUTTONS do
        local button = CreateFrame("Button", "TalesPopupButton" .. index, frame,
            "SecureFrameTemplate,UIPanelButtonTemplate")
        button:SetSize(Popup.BUTTON_WIDTH, Popup.BUTTON_HEIGHT)
        button:RegisterForClicks("AnyUp")
        button:SetScript("OnClick", function(self)
            local onClick = self.onClick
            close()
            if onClick then onClick() end
        end)
        -- Before the click above, A and B let go, in a fight too: ClearBindings
        -- runs restricted, only for a protected button the player clicked.
        -- Else A, often Jump, would click Reload until the fight ends.
        SecureHandlerWrapScript(button, "OnClick", frame, "owner:ClearBindings()")
        frame.buttons[index] = button
    end
    frame.reloadButton = CreateFrame("Button", "TalesPopupReload", frame,
        "SecureActionButtonTemplate,UIPanelButtonTemplate")
    frame.reloadButton:SetSize(Popup.BUTTON_WIDTH, Popup.BUTTON_HEIGHT)
    frame.reloadButton:SetAttribute("type", "macro")
    frame.reloadButton:SetAttribute("macrotext", "/reload")
    frame.reloadButton:RegisterForClicks("AnyUp", "AnyDown")
    -- Registered for both, press and release each run PreClick; the macro runs
    -- on the press if useOnKeyDown or the ActionButtonUseKeyDown CVar says so,
    -- else the release. beforeReload goes with that click only.
    frame.reloadButton:SetScript("PreClick", function(self, _, down)
        local isPress = down == true
        local reloadsOnPress = SecureActionButton_ShouldUseOnKeyDown(self) == true
        if isPress ~= reloadsOnPress then return end
        if self.beforeReload then pcall(self.beforeReload) end
    end)
    -- The controller hint, under the buttons.
    frame.hint = frame:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    frame.hint:SetPoint("BOTTOM", frame, "BOTTOM", 0, 12)
    -- Closing gives the controller's buttons back (after the fight if in one).
    frame:SetScript("OnHide", function() Popup.ReleaseControllerButtons() end)
    Popup.frame = frame
end

local function controllerUIOn()
    return type(InputUtil) == "table" and type(InputUtil.IsGamepadUIEnabled) == "function"
        and InputUtil.IsGamepadUIEnabled() == true
end

-- A controller button's name as the game shows it, else a plain letter.
local function buttonLabel(key, fallback)
    local text = type(GetBindingText) == "function" and GetBindingText(key) or nil
    if type(text) ~= "string" or text == "" or text == key then return fallback end
    return text
end

function Popup.ReleaseControllerButtons()
    if not frame or type(ClearOverrideBindings) ~= "function" then return end
    if InCombatLockdown() then
        releaseAfterCombat = true
        waitForCombatEnd()
        return
    end
    ClearOverrideBindings(frame)
end

-- Shows (or hides, with no key) a controller button's icon at a button's left.
local function setButtonIcon(button, key)
    if not button.controllerIcon then
        button.controllerIcon = button:CreateTexture(nil, "OVERLAY")
        button.controllerIcon:SetSize(Popup.BUTTON_HEIGHT - 4, Popup.BUTTON_HEIGHT - 4)
        button.controllerIcon:SetPoint("LEFT", button, "LEFT", 4, 0)
    end
    -- The active controller's icon for the key, as the key bar draws it.
    local atlas = key and addon.KeyLegend.IconAtlas(key)
    if atlas then button.controllerIcon:SetAtlas(atlas); button.controllerIcon:Show() else button.controllerIcon:Hide() end
    return atlas ~= nil
end

-- A clicks the first button, B the last, by override bindings: a real press is
-- what lets the secure Reload work. Returns the hint line's height (0 when the
-- buttons show their icons).
local function takeControllerButtons(first, last)
    frame.hint:SetText("")
    for _, button in ipairs(frame.buttons) do setButtonIcon(button, nil) end
    setButtonIcon(frame.reloadButton, nil)
    if not (controllerUIOn() and type(SetOverrideBindingClick) == "function") then return 0 end
    local confirmKey, backKey = GAMEPAD_FACE_BOTTOM or "PAD1", GAMEPAD_FACE_RIGHT or "PAD2"
    ClearOverrideBindings(frame)
    SetOverrideBindingClick(frame, true, confirmKey, first:GetName(), "LeftButton")
    local iconsShown = setButtonIcon(first, confirmKey)
    local hint = buttonLabel(confirmKey, "A") .. ": " .. first:GetText()
    if last ~= first then
        SetOverrideBindingClick(frame, true, backKey, last:GetName(), "LeftButton")
        iconsShown = setButtonIcon(last, backKey) and iconsShown
        hint = hint .. "      " .. buttonLabel(backKey, "B") .. ": " .. last:GetText()
    end
    if iconsShown then return 0 end
    frame.hint:SetText(hint)   -- no icons on this client: say it in words
    return Popup.HINT_HEIGHT
end

local function layout(options)
    frame.text:SetText(options.text or "")
    -- Centered like the game's popups; a list ("•" lines) left-aligned.
    frame.text:SetJustifyH((options.text or ""):find("•", 1, true) and "LEFT" or "CENTER")
    local height = 20 + (frame.text:GetStringHeight() or 40) + 16
    frame.editBox:SetShown(options.copyText ~= nil)
    frame.editBox:SetText(options.copyText or "")
    if options.copyText then height = height + 36 end

    for _, button in ipairs(frame.buttons) do button:Hide() end
    frame.reloadButton:Hide()
    local shown = {}
    local plainIndex = 0
    for _, buttonSpec in ipairs(options.buttons or { { text = CLOSE or "Close" } }) do
        local button
        if buttonSpec.reload then
            button = frame.reloadButton
            button.beforeReload = buttonSpec.beforeReload
        else
            plainIndex = plainIndex + 1
            button = frame.buttons[plainIndex]
            button.onClick = buttonSpec.onClick
        end
        button:SetText(buttonSpec.text)
        shown[#shown + 1] = button
    end
    -- A centered row at the bottom, as the game's popups have them.
    local gap = 10
    local rowWidth = #shown * Popup.BUTTON_WIDTH + (#shown - 1) * gap
    for _, button in ipairs(shown) do
        button:ClearAllPoints()
        button:Show()
    end
    local hintHeight = takeControllerButtons(shown[1], shown[#shown])
    for index, button in ipairs(shown) do
        button:SetPoint("BOTTOMLEFT", frame, "BOTTOM", -rowWidth / 2 + (index - 1) * (Popup.BUTTON_WIDTH + gap), 16 + hintHeight)
    end
    frame:SetHeight(height + Popup.BUTTON_HEIGHT + 16 + hintHeight)
end

-- Show({ text, copyText (a link, selected for Ctrl+C), buttons = { { text,
-- onClick } or { text, reload = true, beforeReload } } }), up to three; one
-- without onClick closes the popup.
function Popup.Show(options)
    if InCombatLockdown() then
        -- A frame holding a secure button can't show in combat: after it.
        pendingOptions = options
        waitForCombatEnd()
        return false
    end
    if not frame then build() end
    closeAfterCombat = false   -- opened again since: it stays open
    layout(options)
    frame:Show()
    if options.copyText then
        frame.editBox:SetFocus()
        frame.editBox:HighlightText()
    end
    return true
end

function Popup.Hide() if frame then close() end end
