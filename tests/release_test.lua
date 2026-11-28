-- The release: what the zip holds and what the game reads. From the repo root:
-- luajit tests/release_test.lua (run.sh runs it).
local function readFile(path) local file = assert(io.open(path, "rb")); local text = file:read("*a"); file:close(); return text end
local toc = readFile("Tales.toc"):gsub("\r", "")
assert(toc:match("## Version: @project%-version@"), "the version comes from the tag")
assert(toc:match("## IconTexture: Interface\\AddOns\\Tales\\Code\\Media\\icon%-64%.png"), "its icon in the AddOns list")
assert(readFile("Code/Media/icon-64.png"):sub(2, 4) == "PNG", "the icon is a PNG")
local trail = readFile("Code/Media/portrait-trail.tga")
assert(trail:byte(3) == 2 and trail:byte(13) + trail:byte(14) * 256 == 128 and trail:byte(17) == 32,
    "the portrait trail is an uncompressed 128 px 32-bit TGA")
local packaging = readFile(".pkgmeta")
for _, ignored in ipairs({ "tests", "tools", "Data" }) do
    assert(packaging:find("\n  - " .. ignored .. "\n", 1, true), ignored .. " left out of the zip")
end
assert(packaging:find("manual%-changelog:"), "the hand-written changelog")
assert(readFile("CHANGELOG.md"):find("\n## %d+%.%d+%.%d+\n"), "a Major.Minor.Patch section")
assert(readFile("LICENSE"):find("GNU GENERAL PUBLIC LICENSE", 1, true), "GPL-3.0, as QuestChain's adapted parts")
print("release_test: ok")
