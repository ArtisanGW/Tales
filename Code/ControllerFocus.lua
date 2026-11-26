-- A window of ours, used with the controller, without joining the game's
-- controller window list: a snippet to copy as is into an addon
-- (devAddons/luaSnippets; README.md there says how to use it).
--
-- Joining that list (GamepadMode.FrameControlsManager:FrameShown) from addon
-- code taints the game's controller state: "Interface action failed", then
-- ADDON_ACTION_FORBIDDEN SetPreferredGamepadInteractTarget, a tainted map
-- opened from the radial menu (AuctionVendorSniper 2026-11-22, StoryMode
-- 2026-11-25). So the window has its own focus instead:
--   • it's focused when it opens with the controller UI on, and by Select (the
--     game's "Focus UI" key) whenever it's shown and not focused, even when
--     the same press focuses one of the game's windows (the map under it):
--     Select always comes back to it; a click outside it, Select or Start
--     unfocus it;
--   • focused, it takes the controller's buttons (EnableGamePadButton on the
--     window only; an OnGamePadButtonDown frame takes every button while
--     enabled, so it's off whenever the window isn't focused):
--       D-pad   moves to the nearest control that way (and scrolls a scroll
--               frame when there's none that way)
--       A       presses it (OnClick, or OnMouseDown/OnMouseUp for controls
--               that act on those, such as the game's side tabs)
--       B       closes the window (options.onBack instead, if given); in
--               an area (below), goes back out of it
--   • the focused control gets the mouse's hover (its OnEnter: highlight,
--     tooltip) and a gold frame; under the window, the keys in a bar like the
--     game's own (KeyLegend.lua);
--   • on focus no control is picked yet, so opening the window shows no gold
--     frame or tooltip: the first D-pad or A press picks the top-left control
--     (or options.firstControl, or the one nearest to where the focus last
--     was) and only shows it;
--   • areas (options.areas): parts of the window, such as a details pane, the
--     D-pad stays out of until focus.EnterArea(area, startControl) (a list
--     row's OnClick): the focus goes to startControl, else to no control (the
--     area gets the gold frame, and no tooltip opens until the D-pad picks a
--     control). The D-pad and its scrolling then stay inside the area until B,
--     which goes back to where the focus was. With no control in reach, the
--     D-pad scrolls the area;
--   • a scroll frame's own scroll bar is no stop (the D-pad scrolls), and a
--     control more than a scroll step outside its scroll frame is out of
--     reach: the D-pad goes to a list's next row, but scrolls a long page
--     step by step rather than jumping down it.
-- Nothing of the game's is replaced: a post-hook (hooksecurefunc) on its
-- ToggleUIFocus reads its state.
--
-- Use: addonTable.ControllerFocus.New(window, options), once, after the window
-- exists. options (all optional):
--   onBack()            B; default: window:Hide()
--   firstControl()      the control the first D-pad or A press picks after the
--                       window opens (e.g. a list's first row); default: the
--                       top-left control
--   areas               { frame, ... }: the window's areas (see above)
--   labels              the key bar's words: { move =, press =, back =, leave =,
--                       select = } (English by default; leave: B in an area)
-- Returns focus: focus.focused, focus.SetFocused(on), focus.EnterArea(area, startControl).
-- Needs KeyLegend.lua (the key bar) loaded before it.
local _, addonTable = ...

local ControllerFocus = {}
addonTable.ControllerFocus = ControllerFocus

local KEYS = {
    up = GAMEPAD_DPAD_TOP or "PADDUP",
    down = GAMEPAD_DPAD_BOTTOM or "PADDDOWN",
    left = GAMEPAD_DPAD_LEFT or "PADDLEFT",
    right = GAMEPAD_DPAD_RIGHT or "PADDRIGHT",
    press = GAMEPAD_FACE_BOTTOM or "PAD1",
    back = GAMEPAD_FACE_RIGHT or "PAD2",
    select = GAMEPAD_MENU_LEFT or "PADBACK",
    start = GAMEPAD_MENU_RIGHT or "PADFORWARD",
}
local DIRECTIONS = {
    [KEYS.up] = { x = 0, y = 1 },
    [KEYS.down] = { x = 0, y = -1 },
    [KEYS.left] = { x = -1, y = 0 },
    [KEYS.right] = { x = 1, y = 0 },
}
local SCROLL_STEP = 60          -- pixels the D-pad scrolls when no control is that way
local SIDEWAYS_WEIGHT = 3       -- how much being off to the side counts against a control
local BORDER_COLOR = { 1, 0.82, 0, 1 }
local BORDER_SIZE = 2
local BORDER_OUTSET = 3
local DEFAULT_LABELS = { move = "Move", press = "Select", back = "Close", leave = "Back", select = "Back to game" }

local function ControllerUIOn()
    return type(InputUtil) == "table" and type(InputUtil.IsGamepadUIEnabled) == "function"
        and InputUtil.IsGamepadUIEnabled() == true
end

local function Center(frame)
    local x, y = frame:GetCenter()
    if not x then return nil end
    local scale = frame:GetEffectiveScale()
    return x * scale, y * scale
end

-- A control the player could click: shown, takes the mouse, enabled, and acts
-- on a click or a mouse press.
local function IsControl(frame)
    if frame:IsForbidden() or not frame:IsVisible() or not frame:IsMouseEnabled() then return false end
    if (frame:GetWidth() or 0) < 4 or (frame:GetHeight() or 0) < 4 then return false end
    if frame:IsObjectType("Button") then
        return frame:IsEnabled() and frame:GetScript("OnClick") ~= nil
    end
    return frame:GetScript("OnMouseUp") ~= nil or frame:GetScript("OnMouseDown") ~= nil
end

-- The controls under parent, leaving out the frames in skip (other areas)
-- and scroll bars.
local function CollectControls(parent, controls, skip)
    for _, child in ipairs({ parent:GetChildren() }) do
        local scrollBar = parent:IsObjectType("ScrollFrame") and child == parent.ScrollBar
        if child:IsVisible() and not child:IsForbidden() and not skip[child] and not scrollBar then
            if IsControl(child) then controls[#controls + 1] = child end
            CollectControls(child, controls, skip)
        end
    end
    return controls
end

-- The nearest control from (x, y) in direction, or nil.
local function NearestControl(controls, fromX, fromY, direction, exclude)
    local best, bestScore
    for _, control in ipairs(controls) do
        local x, y = Center(control)
        if x and control ~= exclude then
            local ahead = (x - fromX) * direction.x + (y - fromY) * direction.y
            local sideways = math.abs((x - fromX) * direction.y) + math.abs((y - fromY) * direction.x)
            -- Within 45 degrees of the direction: right never picks what's below.
            if ahead > 1 and ahead >= sideways then
                local score = ahead + sideways * SIDEWAYS_WEIGHT
                if not bestScore or score < bestScore then best, bestScore = control, score end
            end
        end
    end
    return best
end

local function ScrollFramesAround(frame)
    local scrollFrames = {}
    local parent = frame:GetParent()
    while parent do
        if parent:IsObjectType("ScrollFrame") then scrollFrames[#scrollFrames + 1] = parent end
        parent = parent:GetParent()
    end
    return scrollFrames
end

-- No further than a scroll step outside the scroll frames around it.
local function WithinReach(control)
    for _, scrollFrame in ipairs(ScrollFramesAround(control)) do
        local top, bottom = scrollFrame:GetTop(), scrollFrame:GetBottom()
        local controlTop, controlBottom = control:GetTop(), control:GetBottom()
        if top and controlTop and (controlTop < bottom - SCROLL_STEP or controlBottom > top + SCROLL_STEP) then
            return false
        end
    end
    return true
end

-- All of it shows in the scroll frames around it.
local function InView(control)
    for _, scrollFrame in ipairs(ScrollFramesAround(control)) do
        local top, bottom = scrollFrame:GetTop(), scrollFrame:GetBottom()
        local controlTop, controlBottom = control:GetTop(), control:GetBottom()
        if top and controlTop and (controlTop > top + 0.5 or controlBottom < bottom - 0.5) then return false end
    end
    return true
end

-- Scrolls each scroll frame around control so all of it shows.
local function ScrollIntoView(control)
    for _, scrollFrame in ipairs(ScrollFramesAround(control)) do
        local top, bottom = scrollFrame:GetTop(), scrollFrame:GetBottom()
        local controlTop, controlBottom = control:GetTop(), control:GetBottom()
        if top and controlTop then
            local scroll = scrollFrame:GetVerticalScroll()
            if controlTop > top then
                scroll = scroll - (controlTop - top)
            elseif controlBottom < bottom then
                scroll = scroll + (bottom - controlBottom)
            end
            scrollFrame:SetVerticalScroll(math.max(0, math.min(scroll, scrollFrame:GetVerticalScrollRange())))
        end
    end
end

-- Scrolls the first scroll frame under root that can move that way, leaving
-- out the frames in skip.
local function ScrollWindow(root, direction, skip)
    if direction.y == 0 then return end
    local function Search(parent)
        for _, child in ipairs({ parent:GetChildren() }) do
            if child:IsVisible() and not child:IsForbidden() and not skip[child] then
                if child:IsObjectType("ScrollFrame") and child:GetVerticalScrollRange() > 0 then
                    local scroll = child:GetVerticalScroll()
                    local wanted = math.max(0, math.min(scroll - direction.y * SCROLL_STEP, child:GetVerticalScrollRange()))
                    if wanted ~= scroll then child:SetVerticalScroll(wanted) return true end
                end
                if Search(child) then return true end
            end
        end
    end
    return Search(root)
end

local function CreateBorder(window)
    local border = CreateFrame("Frame", nil, window)
    border:SetFrameStrata("TOOLTIP")
    border:Hide()
    local edges = {
        { "TOPLEFT", "TOPRIGHT", nil, BORDER_SIZE },
        { "BOTTOMLEFT", "BOTTOMRIGHT", nil, BORDER_SIZE },
        { "TOPLEFT", "BOTTOMLEFT", BORDER_SIZE, nil },
        { "TOPRIGHT", "BOTTOMRIGHT", BORDER_SIZE, nil },
    }
    for _, edge in ipairs(edges) do
        local texture = border:CreateTexture(nil, "OVERLAY")
        texture:SetColorTexture(unpack(BORDER_COLOR))
        texture:SetPoint(edge[1])
        texture:SetPoint(edge[2])
        if edge[3] then texture:SetWidth(edge[3]) else texture:SetHeight(edge[4]) end
    end
    return border
end

local function Press(control)
    if control:IsObjectType("Button") then
        control:Click("LeftButton")
        return
    end
    local mouseDown, mouseUp = control:GetScript("OnMouseDown"), control:GetScript("OnMouseUp")
    if mouseDown then mouseDown(control, "LeftButton") end
    if mouseUp then mouseUp(control, "LeftButton", true) end
end

function ControllerFocus.New(window, options)
    options = options or {}
    local focus = { focused = false }
    local current, lastX, lastY
    -- The area the focus is in (nil: the window), and where the focus was before it.
    local area, beforeAreaX, beforeAreaY
    local areas = {}
    for _, areaFrame in ipairs(options.areas or {}) do areas[areaFrame] = true end
    local border = CreateBorder(window)

    local labels = options.labels or {}
    local legend = addonTable.KeyLegend.New(window)
    legend:SetPoint("TOP", window, "BOTTOM", 0, -6)
    local function ShowPrompts()
        local back = area and (labels.leave or DEFAULT_LABELS.leave) or (labels.back or DEFAULT_LABELS.back)
        legend.SetPrompts({
            { key = "DIRPAD", fallback = "D-pad", label = labels.move or DEFAULT_LABELS.move },
            { key = KEYS.press, fallback = "A", label = labels.press or DEFAULT_LABELS.press },
            { key = KEYS.back, fallback = "B", label = back },
            { key = KEYS.select, fallback = "Select", label = labels.select or DEFAULT_LABELS.select },
        })
    end
    ShowPrompts()
    legend:Hide()   -- until focused

    -- Where the D-pad works: the area the focus is in, without the other areas.
    local function Root()
        return area or window
    end
    local function OtherAreas()
        local others = {}
        for areaFrame in pairs(areas) do
            if areaFrame ~= area then others[areaFrame] = true end
        end
        return others
    end
    local function ControlsInReach()
        local controls = {}
        for _, control in ipairs(CollectControls(Root(), {}, OtherAreas())) do
            if WithinReach(control) then controls[#controls + 1] = control end
        end
        return controls
    end

    local function Frame(target)
        border:ClearAllPoints()
        border:SetPoint("TOPLEFT", target, "TOPLEFT", -BORDER_OUTSET, BORDER_OUTSET)
        border:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", BORDER_OUTSET, -BORDER_OUTSET)
        border:Show()
    end

    local function Leave()
        -- Also once the window closed: its tooltip would stay up.
        if current then
            local onLeave = current:GetScript("OnLeave")
            if onLeave then pcall(onLeave, current) end
        end
        current = nil
        border:Hide()
    end

    -- The focus on control: its gold frame and OnEnter. nil: on no control,
    -- which in an area frames the area.
    local function Enter(control)
        Leave()
        current = control
        if not control then
            if area then Frame(area) end
            return
        end
        ScrollIntoView(control)
        lastX, lastY = Center(control)
        Frame(control)
        local onEnter = control:GetScript("OnEnter")
        if onEnter then pcall(onEnter, control) end
    end

    -- After the D-pad scrolled: the control while all of it shows; scrolled
    -- away, it stays where the D-pad moves from, and an area gets the frame.
    local function ShowScrolled()
        if current and InView(current) then return Enter(current) end
        local scrolledAway = current
        Leave()
        current = scrolledAway
        if area then Frame(area) end
    end

    -- The one nearest to where the focus last was; else options.firstControl()
    -- when it gives a control (not in an area); else the top-left control.
    local function FirstControl()
        if not lastX and not area and options.firstControl then
            local control = options.firstControl()
            if control and IsControl(control) then return control end
        end
        local best, bestScore
        for _, control in ipairs(ControlsInReach()) do
            local x, y = Center(control)
            if x then
                local score
                if lastX then
                    score = math.abs(x - lastX) + math.abs(y - lastY)
                else
                    score = x - y   -- left and high first
                end
                if not bestScore or score < bestScore then best, bestScore = control, score end
            end
        end
        return best
    end

    function focus.SetFocused(focused)
        focus.focused = focused and ControllerUIOn() and window:IsShown()
        window:EnableGamePadButton(focus.focused)
        if focus.focused then
            legend.Refresh()   -- the controller in use may have changed
            legend:Show()
        else
            legend:Hide()
            Leave()
        end
    end

    -- The D-pad and its scrolling stay in areaFrame (one of options.areas)
    -- until B; the focus goes to startControl, else to the area itself. Only
    -- while focused: a mouse click leaves the focus alone.
    function focus.EnterArea(areaFrame, startControl)
        if not focus.focused or not areas[areaFrame] or area == areaFrame then return end
        beforeAreaX, beforeAreaY = lastX, lastY
        area = areaFrame
        lastX, lastY = nil, nil
        ShowPrompts()
        Enter(startControl and IsControl(startControl) and startControl or nil)
    end

    local function LeaveArea()
        area = nil
        ShowPrompts()
        lastX, lastY = beforeAreaX, beforeAreaY
        Enter(FirstControl())
    end

    local function OnButton(_, key)
        if not focus.focused then return end
        if key == KEYS.select or key == KEYS.start then return focus.SetFocused(false) end
        if key == KEYS.back then
            if area then
                LeaveArea()
            elseif options.onBack then
                options.onBack()
            else
                window:Hide()
            end
            return
        end
        local direction = DIRECTIONS[key]
        if not direction and key ~= KEYS.press then return end
        if current and not IsControl(current) then current = nil end   -- it went away
        -- No control picked yet (just focused, or it went away), or A on one
        -- scrolled away: this press only shows where the focus is. An area
        -- with no control in reach: the D-pad scrolls it.
        if not current or (not direction and not InView(current)) then
            local first = FirstControl()
            if not first and direction and ScrollWindow(Root(), direction, OtherAreas()) then return ShowScrolled() end
            Enter(first)
            return
        end
        if direction then
            local fromX, fromY = Center(current)
            if not fromX then return end
            local nextControl = NearestControl(ControlsInReach(), fromX, fromY, direction, current)
            if nextControl then
                Enter(nextControl)
            elseif ScrollWindow(Root(), direction, OtherAreas()) then
                ShowScrolled()
            end
            return
        end
        Press(current)
        -- What it opened may have moved or hidden it, or entered an area: show
        -- the focus where it is now (in an area with none: the area).
        C_Timer.After(0, function()
            if not focus.focused then return end
            if current and IsControl(current) then
                Enter(current)
            else
                Enter(not area and FirstControl() or nil)
            end
        end)
    end

    window:SetScript("OnGamePadButtonDown", OnButton)
    window:EnableGamePadButton(false)
    window:HookScript("OnShow", function()
        lastX, lastY = nil, nil
        area = nil
        ShowPrompts()
        -- A frame later: the window lays itself out on show.
        C_Timer.After(0, function() focus.SetFocused(window:IsShown()) end)
    end)
    window:HookScript("OnHide", function() focus.SetFocused(false) end)

    local events = CreateFrame("Frame")
    events:RegisterEvent("GLOBAL_MOUSE_DOWN")
    events:RegisterEvent("PLAYER_LOGIN")
    events:RegisterEvent("ADDON_LOADED")
    local hooked = false
    -- Select: the window takes the focus whenever it's shown and not focused,
    -- also when the same press focused one of the game's windows (the map the
    -- window opened over): Select from the game always comes back here.
    local function HookSelect()
        local gamepadMode = _G.GamepadMode
        if hooked or type(gamepadMode) ~= "table" or type(rawget(gamepadMode, "ToggleUIFocus")) ~= "function" then return end
        hooksecurefunc(gamepadMode, "ToggleUIFocus", function()
            local manager = gamepadMode.FrameControlsManager
            if type(manager) ~= "table" or focus.focused or not window:IsShown() then return end
            focus.SetFocused(true)
            -- The game's "no window to focus", when it had none.
            if manager.isUIFocused ~= true and UIErrorsFrame then UIErrorsFrame:Clear() end
        end)
        hooked = true
    end
    events:SetScript("OnEvent", function(_, event, name)
        if event == "GLOBAL_MOUSE_DOWN" then
            if focus.focused and not window:IsMouseOver() then focus.SetFocused(false) end
        elseif event == "PLAYER_LOGIN" or name == "Blizzard_Gamepad" then
            HookSelect()
        end
    end)
    HookSelect()

    return focus
end
