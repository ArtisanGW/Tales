#!/bin/sh
# Cuts the CurseForge page pictures out of the game screenshots the dev probe
# /talestour takes (devAddons/DevQuestTagProbe/TalesTour.lua): each shot's
# rectangles, saved in DevQuestTagProbeDB.talesTour, into Media/Screenshots/<name>.png.
# From anywhere: tools/crop_screenshots.sh   (needs luajit and ImageMagick)
cd "$(dirname "$0")/.." || exit 1
GAME="/var/mnt/data/Jeux - Installations/World of Warcraft/_forever_"
SAVED="$GAME/WTF/Account/129527646#1/SavedVariables/DevQuestTagProbe.lua"
SHOTS="$GAME/Screenshots"
mkdir -p Media/Screenshots

# One line per rectangle: name, screenshot time (MMDDYY_HHMMSS), then the
# crop in pixels: width height x y (from the top left).
luajit - "$SAVED" <<'LUA' | while read -r name time width height x y; do
dofile(arg[1])
local tour = DevQuestTagProbeDB and DevQuestTagProbeDB.talesTour
if not tour then io.stderr:write("no talesTour in the saved variables\n") os.exit(1) end
local ratio = tour.screenHeight / 768
for _, shot in ipairs(tour.shots) do
    for name, rect in pairs(shot.rects or {}) do
        local x, y = math.max(0, math.floor(rect.left * ratio)), math.max(0, math.floor((768 - rect.top) * ratio))
        local width = math.min(tour.screenWidth, math.ceil(rect.right * ratio)) - x
        local height = math.min(tour.screenHeight, math.ceil((768 - rect.bottom) * ratio)) - y
        print(name, shot.time, width, height, x, y)
    end
end
LUA
    # The game saves at the frame's end: the file can be a second later.
    file=""
    for offset in 0 1 2; do
        stamp=$(date -d "$(echo "$time" | sed -E 's/(..)(..)(..)_(..)(..)(..)/20\3-\1-\2 \4:\5:\6/') $offset seconds" +%m%d%y_%H%M%S)
        [ -f "$SHOTS/WoWScrnShot_$stamp.png" ] && { file="$SHOTS/WoWScrnShot_$stamp.png"; break; }
    done
    if [ -z "$file" ]; then echo "no screenshot for $name ($time)" >&2; continue; fi
    magick "$file" -crop "${width}x${height}+${x}+${y}" +repage "Media/Screenshots/$name.png" && echo "Media/Screenshots/$name.png"
done
