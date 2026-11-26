-- The window's two panels in the look of the game's own menus:
-- - the series list as the communities list: Blizzard_Communities'
--   CommunitiesListFrameTemplate, drawn here from the same files and texture
--   coordinates (Interface\Common\bluemenu-*) because that template only
--   loads with the Communities window. A navy background, gold filigree at
--   the top and bottom, gold corners and bars around it;
-- - the steps on a spellbook page (spellbook-background-evergreen-right).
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
-- From the panel's top: the headings' baseline, and where what's under them starts.
local HEADING_BASELINE = 32
PanelArt.BELOW_HEADING = 46
-- The heading's line keeps this far from the panel's sides.
PanelArt.HEADING_INSET = 20
-- A font string's bottom lies below its baseline by about a fifth of its
-- font's size (Morpheus, measured in game): a bigger heading sits lower.
local DESCENDER = 1 / 5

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

function PanelArt.CommunitiesList(panel)
    panel.Bg:Hide()
    local background = piece(panel, "BACKGROUND", 0, BLUE_MENU, { 0.00390625, 0.82421875, 0.18554688, 0.58984375 })
    background:SetPoint("TOPLEFT", 2, 0)
    background:SetPoint("BOTTOMRIGHT", -2, 0)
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
end

-- A heading in fontObject, centered, over the settings panel's divider
-- (Options_HorizontalDivider) in the heading's color. The line is
-- heading.underline.
function PanelArt.Heading(panel, fontObject)
    local heading = panel:CreateFontString(nil, "OVERLAY", fontObject)
    local _, fontSize = heading:GetFont()
    local descender = math.floor((fontSize or 0) * DESCENDER + 0.5)
    heading:SetPoint("BOTTOM", panel, "TOP", 0, -HEADING_BASELINE - descender)
    heading.underline = panel:CreateTexture(nil, "OVERLAY")
    heading.underline:SetAtlas("Options_HorizontalDivider", true)
    heading.underline:SetPoint("TOPLEFT", panel, "TOPLEFT", PanelArt.HEADING_INSET, -HEADING_BASELINE - 6)
    heading.underline:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PanelArt.HEADING_INSET, -HEADING_BASELINE - 6)
    heading.underline:SetVertexColor(heading:GetTextColor())
    return heading
end

function PanelArt.SpellbookPage(panel)
    panel.Bg:Hide()
    local page = panel:CreateTexture(nil, "BACKGROUND")
    page:SetAtlas("spellbook-background-evergreen-right")
    page:SetAllPoints()
end
