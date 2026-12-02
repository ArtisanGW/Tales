-- A popup that looks like the game's own: its dialog border (DialogBorderTemplate,
-- forever branch Blizzard_SharedXML/Shared/Dialog/DialogTemplates.xml:69, the frame
-- of the game's popups), its fonts and buttons. A message, an optional line to copy
-- (a web link: the game can't open one, so it's shown selected for Ctrl+C), and up
-- to three buttons; one can be Reload, a secure /reload button (addon code can't
-- call ReloadUI() on this client), with something to do just before it reloads.
--   addon.Popup.Show({ text = "...", copyText = "https://...",
--       buttons = { { text = "Reload", reload = true, beforeReload = function() end },
--                   { text = "Close" } } })
-- A button without onClick closes the popup.
--
-- On the controller UI, while it's open, the controller's bottom face button (A)
-- clicks the first button and the right one (B) the last, through the popup's own
-- override bindings (GAMEPAD_FACE_BOTTOM/RIGHT, Shared/GamepadConstants.lua:7-8,
-- forever branch), cleared when it closes: the game's controller navigation
-- doesn't reach it (kept apart on purpose), and a real button press is what lets
-- the secure Reload work. Each of the two buttons then shows the controller
-- button's icon at its left, as the game marks its own buttons in controller mode
-- (GamepadMode.AddGamepadIconToButton, FrameReformUtility.lua:25): the active
-- controller's atlas from InputIconTextureSetUtility (InputIconTexture.lua:565).
-- Without one, a hint line says which does what instead. It's our own frame, not the game's
-- StaticPopup (shared windows the controller steers: our code in them breaks its
-- navigation). Holding a secure button makes it protected: in a fight the game
-- blocks showing or hiding it, so it opens, or closes, once the fight is over.
--
-- A and B are let go at once, also in a fight, where addon code can't clear
-- bindings (ClearOverrideBindings is blocked): the popup is a secure handler
-- header (SecureHandlerBaseTemplate), and each plain button's click first runs
-- owner:ClearBindings() in the game's restricted environment
-- (SecureHandlerWrapScript, SecureHandlers.lua:602; HANDLE:ClearBindings,
-- RestrictedFrames.lua:537, forever branch). That only runs for a protected
-- button clicked by the player (mouse or bound key), so the plain buttons are
-- protected too (SecureFrameTemplate). Else A, often Jump, would click Reload
-- until the fight ends. Escape or Popup.Hide() in a fight is addon code: the
-- popup, A and B stay until the fight ends.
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
    frame.editBox:ClearFocus()   -- the keys go back to the game now, also in a fight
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
    frame:SetPoint("TOP", UIParent, "TOP", 0, -135)   -- where the game's popups open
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
        -- Before the click above: A and B let go, in a fight too.
        SecureHandlerWrapScript(button, "OnClick", frame, "owner:ClearBindings()")
        frame.buttons[index] = button
    end
    frame.reloadButton = CreateFrame("Button", "TalesPopupReload", frame,
        "SecureActionButtonTemplate,UIPanelButtonTemplate")
    frame.reloadButton:SetSize(Popup.BUTTON_WIDTH, Popup.BUTTON_HEIGHT)
    frame.reloadButton:SetAttribute("type", "macro")
    frame.reloadButton:SetAttribute("macrotext", "/reload")
    frame.reloadButton:RegisterForClicks("AnyUp", "AnyDown")
    -- Registered for both, a press and release are two clicks, each with its
    -- PreClick; the macro runs on one: the press when the button's useOnKeyDown
    -- or the ActionButtonUseKeyDown CVar says so, else the release
    -- (SecureActionButton_OnClick, SecureTemplates.lua:802, forever branch).
    -- What's done before the reload goes with that click only.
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
    -- The active controller's icon for the key (an atlas), as the key bar draws it (KeyLegend.lua).
    local atlas = key and addon.KeyLegend.IconAtlas(key)
    if atlas then button.controllerIcon:SetAtlas(atlas); button.controllerIcon:Show() else button.controllerIcon:Hide() end
    return atlas ~= nil
end

-- A clicks the first button, B the last, while the popup is open. Returns the
-- hint line's height (0 when the buttons show their icons).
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
    -- Centered as the game's popups are; a list ("•" lines) reads better left-aligned.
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
    -- The buttons in a centered row at the bottom, as the game's popups have them.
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

function Popup.Show(options)
    if InCombatLockdown() then
        -- A frame holding a secure button can't be shown in combat: after the fight.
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
