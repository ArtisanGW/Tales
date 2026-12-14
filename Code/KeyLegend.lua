-- A controller key bar drawn like the game's input legend, from its art and
-- sizes (InputLegendPromptGroup.lua, InputPrompts.xml), not its code (that is
-- the game's controller UI). DevTools snippet, copied as is.
local _, addonTable = ...

local KeyLegend = {
    PADDING = 10,
    ICON_SIZE = 24,
    ICON_TEXT_GAP = 4,
    PROMPT_GAP = 15,
    SLOT_ATLAS = "gamepad-footer-slot-bg",
    BORDER_ATLAS = "gamepad-footer-slot-frameneutral",
}
addonTable.KeyLegend = KeyLegend

-- The connected controller's icon for a key (an atlas), or nil.
function KeyLegend.IconAtlas(key)
    local iconUtility = _G.InputIconTextureSetUtility
    if type(iconUtility) ~= "table" or type(iconUtility.GetNormalActiveInputIconButtonTexture) ~= "function" then
        return nil
    end
    local succeeded, atlas = pcall(iconUtility.GetNormalActiveInputIconButtonTexture, key)
    return succeeded and type(atlas) == "string" and atlas or nil
end

-- New(parent): anchor and show it. SetPrompts({ { key = "PAD1", fallback =
-- "A", label = "Buy" }, ... }) lays it out (empty hides it); Refresh() when
-- the controller may have changed; Describe() gives "A: Buy   B: Close".
function KeyLegend.New(parent)
    local legend = CreateFrame("Frame", nil, parent)
    local slot = legend:CreateTexture(nil, "BACKGROUND")
    slot:SetAtlas(KeyLegend.SLOT_ATLAS)
    slot:SetAllPoints()
    local border = legend:CreateTexture(nil, "BORDER")
    border:SetAtlas(KeyLegend.BORDER_ATLAS)
    border:SetAllPoints()

    local prompts = {}
    local entries = {}   -- an icon and a text per prompt, made once and reused

    local function entryAt(index)
        if not entries[index] then
            local icon = legend:CreateTexture(nil, "ARTWORK")
            icon:SetSize(KeyLegend.ICON_SIZE, KeyLegend.ICON_SIZE)
            entries[index] = { icon = icon, text = legend:CreateFontString(nil, "OVERLAY", "GameFontNormal") }
        end
        return entries[index]
    end

    function legend.Refresh()
        local left = KeyLegend.PADDING   -- where the next prompt starts
        for index, prompt in ipairs(prompts) do
            local entry = entryAt(index)
            local atlas = KeyLegend.IconAtlas(prompt.key)
            entry.icon:ClearAllPoints()
            entry.text:ClearAllPoints()
            entry.text:Show()
            if atlas then
                entry.icon:SetAtlas(atlas)
                entry.icon:SetPoint("LEFT", legend, "LEFT", left, 0)
                entry.icon:Show()
                entry.text:SetPoint("LEFT", entry.icon, "RIGHT", KeyLegend.ICON_TEXT_GAP, 0)
                entry.text:SetText(prompt.label)
                left = left + KeyLegend.ICON_SIZE + KeyLegend.ICON_TEXT_GAP
            else
                entry.icon:Hide()
                entry.text:SetPoint("LEFT", legend, "LEFT", left, 0)
                entry.text:SetText(prompt.fallback .. ": " .. prompt.label)
            end
            left = left + entry.text:GetStringWidth() + KeyLegend.PROMPT_GAP
        end
        for index = #prompts + 1, #entries do
            entries[index].icon:Hide()
            entries[index].text:Hide()
        end
        legend:SetSize(left - KeyLegend.PROMPT_GAP + KeyLegend.PADDING, KeyLegend.PADDING * 2 + KeyLegend.ICON_SIZE)
    end

    function legend.SetPrompts(newPrompts)
        prompts = newPrompts or {}
        legend:SetShown(#prompts > 0)
        legend.Refresh()
    end

    function legend.Describe()
        local words = {}
        for _, prompt in ipairs(prompts) do words[#words + 1] = prompt.fallback .. ": " .. prompt.label end
        return table.concat(words, "   ")
    end

    return legend
end
