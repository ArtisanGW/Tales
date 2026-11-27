-- The window's two panels in the look of the game's own menus:
-- - the series list as the communities list by default: Blizzard_Communities'
--   CommunitiesListFrameTemplate, drawn here from the same files and texture
--   coordinates (Interface\Common\bluemenu-*) because that template only
--   loads with the Communities window. A navy background, gold filigree at
--   the top and bottom, gold corners and bars around it (its ornaments);
-- - the steps on a spellbook page (spellbook-background-evergreen-right) by default.
-- Options > AddOns > Tales picks each panel's art from the game's own
-- (PanelArt.LIST_ART, PanelArt.PAGE_ART). The list's art is always dark (its
-- text is light) and the page's always light (its text is dark ink); the
-- gold ornaments go with the communities list's art only.
-- Each panel is an InsetFrameTemplate of ours: its dark background gives way
-- to the art, its thin border stays.
-- Each panel has a heading that stays put while the panel scrolls; both
-- headings end at the same height, over a line that fades out at both ends.
local _, addon = ...
local PanelArt = {}
addon.PanelArt = PanelArt

local BLUE_MENU = "Interface\\Common\\bluemenu-main"
local BLUE_MENU_BARS = "Interface\\Common\\bluemenu-vert"
local GOLD_BORDER = "Interface\\Common\\bluemenu-goldborder-horiz"
local CORNER_SIZE = 64
local BAR_SIZE = 43
local FILIGREE_WIDTH, FILIGREE_HEIGHT = 155, 55
-- From the panel's top: where the headings end, and where what's under them starts.
local HEADING_BOTTOM = 36
PanelArt.BELOW_HEADING = 46
-- The heading's line keeps this far from the panel's sides.
PanelArt.HEADING_INSET = 20

-- The art each panel can wear, the first by default: an atlas, or a file
-- (with texture coordinates); tile repeats it instead of stretching it.
PanelArt.LIST_ART = {
    { name = "Communities", file = BLUE_MENU, coordinates = { 0.00390625, 0.82421875, 0.18554688, 0.58984375 }, ornaments = true },
    { name = "Auction house", atlas = "auctionhouse-background-index" },
    { name = "Categories", atlas = "auctionhouse-background-categories" },
    { name = "Professions", atlas = "Professions-background-summarylist" },
    { name = "Character", atlas = "character-panel-background" },
    { name = "Collections", atlas = "collections-background-tile", tile = true },
    { name = "Rock", file = "Interface\\FrameGeneral\\UI-Background-Rock", tile = true },
    { name = "Marble", file = "Interface\\FrameGeneral\\UI-Background-Marble", tile = true },
}
PanelArt.PAGE_ART = {
    { name = "Spellbook", atlas = "spellbook-background-evergreen-right" },
    { name = "Quest", atlas = "QuestBG-Parchment" },
    { name = "Quest details", atlas = "QuestDetailsBackgrounds" },
    { name = "Quest log", atlas = "QuestLog-main-background" },
    { name = "Lore", atlas = "campaign-questlog-lorebackground" },
    { name = "Old quest", file = "Interface\\QuestFrame\\QuestBG" },
}

-- A texture showing part of a file (left, right, top, bottom), tiled along
-- "horizontal" or "vertical" when tile says so.
local function piece(parent, layer, subLevel, file, coordinates, tile)
    local texture = parent:CreateTexture(nil, layer, nil, subLevel)
    texture:SetTexture(file, tile == "horizontal" and "REPEAT" or nil, tile == "vertical" and "REPEAT" or nil)
    texture:SetTexCoord(coordinates[1], coordinates[2], coordinates[3], coordinates[4])
    if tile == "horizontal" then texture:SetHorizTile(true) end
    if tile == "vertical" then texture:SetVertTile(true) end
    return texture
end

local function corner(border, coordinates, point, x, y)
    local texture = piece(border, "ARTWORK", 0, BLUE_MENU, coordinates)
    texture:SetSize(CORNER_SIZE, CORNER_SIZE)
    texture:SetPoint(point, x, y)
    return texture
end

-- The list panel's art: its background (panel.art) and the communities
-- list's ornaments (panel.ornaments), shown by PanelArt.Show.
function PanelArt.List(panel)
    panel.Bg:Hide()
    panel.art = panel:CreateTexture(nil, "BACKGROUND", nil, 0)
    panel.art:SetPoint("TOPLEFT", 2, 0)
    panel.art:SetPoint("BOTTOMRIGHT", -2, 0)
    local topFiligree = piece(panel, "BACKGROUND", 1, BLUE_MENU, { 0.00390625, 0.72656250, 0.12988281, 0.18359375 })
    topFiligree:SetSize(FILIGREE_WIDTH, FILIGREE_HEIGHT)
    topFiligree:SetPoint("TOPLEFT", 14, -6)
    local bottomFiligree = piece(panel, "BACKGROUND", 1, BLUE_MENU, { 0.26171875, 0.98437500, 0.06542969, 0.11914063 })
    bottomFiligree:SetSize(FILIGREE_WIDTH, FILIGREE_HEIGHT)
    bottomFiligree:SetPoint("BOTTOMLEFT", 14, 1)

    -- Corners and bars lie over the rows, as the game's filigree overlay does.
    local border = CreateFrame("Frame", nil, panel)
    border:SetPoint("TOPLEFT", 3, -1)
    border:SetPoint("BOTTOMRIGHT", -2, 0)
    border:SetFrameLevel(panel:GetFrameLevel() + 10)
    local topLeft = corner(border, { 0.00390625, 0.25390625, 0.00097656, 0.06347656 }, "TOPLEFT", 0, 3)
    local topRight = corner(border, { 0.51953125, 0.76953125, 0.00097656, 0.06347656 }, "TOPRIGHT", -1, 3)
    local bottomRight = corner(border, { 0.51171875, 0.26171875, 0.00097656, 0.06347656 }, "BOTTOMRIGHT", 0, 0)
    local bottomLeft = corner(border, { 0.26171875, 0.51171875, 0.00097656, 0.06347656 }, "BOTTOMLEFT", 0, 0)
    local leftBar = piece(border, "OVERLAY", 0, BLUE_MENU_BARS, { 0.06250000, 0.39843750, 0, 1 }, "vertical")
    leftBar:SetWidth(BAR_SIZE)
    leftBar:SetPoint("TOPLEFT", topLeft, "BOTTOMLEFT")
    leftBar:SetPoint("BOTTOMLEFT", bottomLeft, "TOPLEFT")
    local rightBar = piece(border, "OVERLAY", 0, BLUE_MENU_BARS, { 0.41406250, 0.75000000, 0, 1 }, "vertical")
    rightBar:SetWidth(BAR_SIZE)
    rightBar:SetPoint("TOPRIGHT", topRight, "BOTTOMRIGHT")
    rightBar:SetPoint("BOTTOMRIGHT", bottomRight, "TOPRIGHT")
    local topBar = piece(border, "BORDER", 0, GOLD_BORDER, { 0, 1, 0.00781250, 0.34375000 }, "horizontal")
    topBar:SetHeight(BAR_SIZE)
    topBar:SetPoint("TOPLEFT", topLeft, "TOPRIGHT")
    topBar:SetPoint("TOPRIGHT", topRight, "TOPLEFT")
    local bottomBar = piece(border, "BORDER", 0, GOLD_BORDER, { 0, 1, 0.35937500, 0.69531250 }, "horizontal")
    bottomBar:SetHeight(BAR_SIZE)
    bottomBar:SetPoint("BOTTOMLEFT", bottomLeft, "BOTTOMRIGHT")
    bottomBar:SetPoint("BOTTOMRIGHT", bottomRight, "BOTTOMLEFT")
    panel.ornaments = { topFiligree, bottomFiligree, border }
end

-- A heading, centered, in the game's quest title font (Morpheus) in color
-- (a ColorMixin; nil keeps the font's dark ink), over the settings panel's
-- divider (Options_HorizontalDivider) in the same color. Both panels use it,
-- so their headings match in size and height. The line is heading.underline.
function PanelArt.Heading(panel, color)
    local heading = panel:CreateFontString(nil, "OVERLAY", "QuestTitleFont")
    if color then heading:SetTextColor(color:GetRGB()) end
    heading:SetPoint("BOTTOM", panel, "TOP", 0, -HEADING_BOTTOM)
    heading.underline = panel:CreateTexture(nil, "OVERLAY")
    heading.underline:SetAtlas("Options_HorizontalDivider", true)
    heading.underline:SetPoint("TOPLEFT", panel, "TOPLEFT", PanelArt.HEADING_INSET, -HEADING_BOTTOM - 2)
    heading.underline:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PanelArt.HEADING_INSET, -HEADING_BOTTOM - 2)
    heading.underline:SetVertexColor(heading:GetTextColor())
    return heading
end

-- The steps panel's art (panel.art), shown by PanelArt.Show.
function PanelArt.Page(panel)
    panel.Bg:Hide()
    panel.art = panel:CreateTexture(nil, "BACKGROUND")
    panel.art:SetAllPoints()
end

-- Puts art (a LIST_ART or PAGE_ART entry) on a panel made by List or Page.
function PanelArt.Show(panel, art)
    if art.atlas then
        panel.art:SetAtlas(art.atlas)
    else
        panel.art:SetTexture(art.file, art.tile and "REPEAT" or nil, art.tile and "REPEAT" or nil)
        local coordinates = art.coordinates or { 0, 1, 0, 1 }
        panel.art:SetTexCoord(coordinates[1], coordinates[2], coordinates[3], coordinates[4])
    end
    panel.art:SetHorizTile(art.tile == true)
    panel.art:SetVertTile(art.tile == true)
    for _, ornament in ipairs(panel.ornaments or {}) do ornament:SetShown(art.ornaments == true) end
end
