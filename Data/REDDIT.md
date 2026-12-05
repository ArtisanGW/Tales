<!-- Reddit post for r/wowaddons, kept here to paste. Upload the 3 screenshots in Reddit's image gallery, in this order. -->

# Title

[Forever] Tales of the Old Roads: every quest chain as a tale, drawn only with the game's own art

# Post

Many quests are one chapter of a longer story, but the game never says which, or how far along you are. Tales of the Old Roads shows it: 757 tales for your faction and class, each step, where the next one starts, and what the whole tale pays.

![The tales you can start at your level](../../../Addons_ReleaseAssets/Tales/Unreleased/Screenshots/01_tales-tab.png)

**What it does:**
- A grey `2/15` after each quest in your quest log that is a step of a tale; its tooltip names the tale and the steps done
- A window (/tales, minimap button, a button on the map, or the addon compartment) with the tales you can do, started ones first
- Filters: My level, My zone, My rep, Dungeons, Gold, Started, Hide done
- Each tale: its steps with the game's quest icons, and a button to the next one: Focus quest when it's in your log, else a map pin on its quest giver
- What the whole tale pays: XP, money, items, and reputation, with the game's green arrow when the steps left reach the next standing
- Short tales in their own tab; a slider sets how many steps make a tale long
- Controller support: D-pad, A, B, Select

**Dungeon tales:**
The game's dungeon icon follows each tale that leads into a dungeon, and the Dungeons filter keeps only those. Hamuul Runetotem ends in Wailing Caverns, the road out of Sentinel Hill ends in the Deadmines. The tags are the game's own Dungeon tags, read from every tale quest in game, not a hand-made list.

![Dungeons: the tales that lead into one](../../../Addons_ReleaseAssets/Tales/Unreleased/Screenshots/05_dungeons.png)

**Tier 0.5:**
The Dungeon Set 2 quest line for your class, all 29 steps from An Earnest Proposition, at the slider's last stop.

![The Tier 0.5 set](../../../Addons_ReleaseAssets/Tales/Unreleased/Screenshots/04_tier-set.png)

**Only the game's art:**
No custom skin. Every frame, background, border and icon in the window is a texture already in the game: the Communities list art, the Spellbook page, the gossip quest icons, the ready-check mark, the world map globe. Options lets you swap the list and page art for other game backgrounds (Auction house, Rock, Marble, Quest). The only files of mine: a pencil trail drawn over the game's globe in the portrait, and the icon in the addon list.

**How it was made (AI):**
I used Claude Code (Anthropic's AI) heavily: it wrote most of the code, 93 of the 103 commits are co-authored by it. I designed the addon, chose every feature and label, and tested each change in game. The quest data is not AI-made: the tales are Wowhead's quest series, quest givers come from QuestieDB, rewards from Efficient Games (CC BY 4.0) and Wowhead. The code is GPL-3.0 and public, so you can read all of it.

Needs QuestieDB (your addon manager installs it too).

- CurseForge: https://www.curseforge.com/projects/1836251
- Code: https://github.com/ArtisanGW/Tales

Feedback welcome, especially tales with a wrong step or a pin in the wrong place.
