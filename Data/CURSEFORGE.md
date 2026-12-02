<!-- The project description for CurseForge, kept here to paste: not in the release zip (.pkgmeta). -->

# Name

Tales of the Old Roads

# Summary

Every quest chain in Azeroth is a tale waiting to be told. Find the ones you can start, follow each step to its end, and see the gold, gear and glory it pays.

# Categories

- Quests & Leveling

# License

GNU General Public License version 3 (GPLv3)

# Description

Azeroth's old roads were laid long before you set out on them, and each one carries a tale. The road out of Sentinel Hill ends in the Deadmines. In the Barrens, a quiet oasis hides the way down into the Wailing Caverns. The trail through Tirisfal leads to the doors of the Scarlet Monastery, and the last road east, through the Plaguelands, stops at the burning gates of Stratholme. Every tale starts with someone who needs a hand, and the longest ones take you across half the world.

Many quests are one chapter of a longer story, but the game never says which, or how far along you are. Tales of the Old Roads shows it: 757 tales for your faction and class, each step, where the next one starts, and what the whole tale pays.

[![Support me on Ko-fi](https://raw.githubusercontent.com/ArtisanGW/assets/main/kofi-button.png)](https://ko-fi.com/artisangw)

**In your quest log:** a grey `2/15` after each quest that is a step of a tale. Its tooltip names the tale, its status (Trivial to Legendary, in the item quality colors) and the steps you've done.

**The window:** /tales, the minimap button, the treasure map button beside the map's quest log, or the addon compartment.
- The tales you can do, started ones first, then by level
- The game's dungeon icon after each tale that goes into a dungeon
- The short tales in their own Short tab; Fewest steps (3 by default) sets which are short
- The Tier 0.5 set: the Dungeon Set 2 quest line for your class, at the slider's last stop, T0.5
- Filters: My level, My zone, My rep, Dungeons, Gold, Started, Hide done; they are kept
- Gold: only the tales that pay more money than most tales around their level
- My rep: the tales that give reputation with the faction you show as an experience bar get their own tab, named after it
- Search: a tale's name or any of its quests' names
- The picked tale: its status, length, level, where it starts, and each step with the game's quest icons (Done, In log, Turn in, Next)
- A button to the next step: Focus quest when it's in your log, else a map pin on its quest giver
- What the whole tale gives: XP, money, items (Shift-click links, Ctrl-click tries on) and reputation by faction
- A green arrow and the next standing when the steps left would reach it; your reputation with each faction on the right
- An Options button: opens Options > AddOns > Quests > Tales of the Old Roads
- A resize grip in the bottom right corner: drag it wider or taller; the size is kept

**On a controller:** the D-pad moves, A picks, B closes. Select switches between the window and the game, over the map too.

**Options > AddOns > Quests > Tales of the Old Roads:**
- Minimap button: on by default
- Hide short tales: takes them out of the window and the quest log, off by default
- Waypoint UI pin: with the Waypoint UI addon, Map pin goes through it, its beam named after the quest; off by default. Without Waypoint UI, a button gives its CurseForge link
- Text size: 8 to 20 (12 by default, the game's), the whole window with it
- List art and Page art: the game's art behind the list and the steps

The tales are Wowhead's quest series; the quest givers' places come from QuestieDB, which Tales of the Old Roads needs: your addon manager installs it too. Quest names are the game's own once it knows them.

Quest rewards: data from [Efficient Games](https://efficient.games), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Changed: only the tales' quests are kept, XP and reputation are worked out as amounts, and Wowhead's values fill what it doesn't have (facts about the game, used in a free addon as fair use). A few values neither has come from Blizzard's API, used as free use in a free, non-commercial addon, with no claim on Blizzard's content. World of Warcraft and its game data belong to Blizzard Entertainment; Tales of the Old Roads is not affiliated with Blizzard, Efficient Games or Wowhead.

The code is free to copy under the GPL-3.0: credit it and share your changes the same way. Parts are adapted from QuestChain by Tom (GPL-3.0).
