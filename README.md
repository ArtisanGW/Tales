# Tales of the Old Roads

Every WoW Forever quest chain as a tale (Wowhead's quest series): a window to browse them, and their steps in the game's own quest log.

Needs QuestieDB (addon managers install it with Tales of the Old Roads): the map pins on quest givers come from it, and which steps your race or road skips.

- The window (`/tales`, the minimap button, the map button or the addon compartment): the tales you can do, started ones first, then by level.
  - The game's dungeon icon after the name of a tale that goes into a dungeon (one of its quests has the game's Dungeon tag).
  - The game's top tabs over the list: Tales, the tales of Fewest steps or more, and Short, the others (with My rep on, the faction's tab first). The list's heading names the open tab. With only one tab to show (no short tales: Fewest steps 2, or Hide short tales on) the tabs are hidden.
  - Filters: My level, My zone, My rep, Dungeons (only the tales with the dungeon icon, all lengths: Fewest steps goes to 2, back to its value once off), Gold (only the tales that pay more money than most tales around their level), Started, Hide done. They are kept.
  - My rep: the tales that give reputation with the faction you show as an experience bar (the game's Reputation pane), short ones too, get a first tab named after it: Stormwind, Tales, Short.
  - Search: a tale's name or any of its quests' names.
  - The picked tale: its status, length, level, where it starts, and each step with the game's quest icons (Done, In log, Turn in, Next).
  - Under the steps, a button to the next step: Focus quest when it's in your log (the game's focused quest), else Map pin, the game's map pin on its quest giver, tracked (it replaces your own pin). Off when the giver has no place (a quest started by an item, or in an instance).
  - Under the steps, what the whole tale gives: XP, money, the item rewards and choices (the game's item tooltip, with the step; Shift-click links, Ctrl-click tries on), and the reputation gains and losses by faction. When the steps left reach the next standing, the game's green upgrade arrow and that standing in its color follow the gain (only the next one; the game's bonuses, such as the humans' Diplomacy, aren't counted). On the right of each line, your reputation with the faction, as the Reputation pane shows it (5,750 / 6,000; none at Exalted).
  - An Options button, bottom right: closes the window and opens Options > AddOns > Quests > Tales of the Old Roads.
  - The game's resize grip in the bottom right corner (PanelResizeButtonTemplate, as on its chat windows): wider gives the steps more room, taller shows more tales; 700 x 544 at the least, the screen at the most. The size is kept.
  - On a controller: D-pad, A to pick, B to close (its own focus; Select gives the game back, Select again comes back to the window, also over the map). A on a tale moves into the right side, on its map button (no tooltip opens): the D-pad goes down to its item rewards (tooltips) and scrolls; B goes back to the list.
- For other addons, such as a leveling guide: `Tales_Show(questID)` opens the window (it never closes it) on the tale that has the quest as a step, in its tab, even when a filter keeps it out of the list; it returns true then. With no quest, or a quest in no tale, it just opens the window and returns false.
- The minimap button: click to open or close the window, drag it around the edge. Options > AddOns > Quests > Tales of the Old Roads hides it.
- The map button: a square treasure map button outside the map window's top-right corner, beside the Quests count, while the quest log is open. Click to open or close the window; it closes with the map. On a controller, the quest log starts on the focused quest, else the top one; D-pad right from a quest reaches the button.
- Fewest steps (the game's slider right of the window's search box, 3 by default, up to the longest tale your character can do): tales with fewer steps are short, in the window's Short tab. 2 puts all tales in one list. Its last stop, T0.5, keeps only the Tier 0.5 set in the Tales tab.
- The Tier 0.5 set: the Dungeon Set 2 quest line for your class, 29 steps from An Earnest Proposition.
- Hide short tales (Options > AddOns > Quests > Tales of the Old Roads, off by default): the short tales out of the window and the quest log.
- Waypoint UI pin (Options > AddOns > Quests > Tales of the Old Roads, off by default): with the Waypoint UI addon loaded, Map pin goes through its API (`WaypointUIAPI.Navigation.NewUserNavigation`), its beam named after the quest. Off, without Waypoint UI, or if its call fails, the game's own pin. Waypoint UI doesn't take up the game's pin by itself (checked in game, 1.7.5). Without Waypoint UI installed, a Get the addon button shows its CurseForge link to copy. Tales of the Old Roads doesn't depend on it.
- Text size (Options > AddOns > Quests > Tales of the Old Roads, 12 by default, the game's text size): 8 to 20. The whole window scales with it (at 16 it is 16/12 as large), so nothing in it overlaps; the controller's way to a bigger window. The window's text is 12 px at the least by default. A Window size picked in 1.4.0 carries over (125% is text size 15).
- List art and Page art (Options > AddOns > Quests > Tales of the Old Roads): the game's art behind the window's list (Communities, the default, Auction house, Categories, Rock, Marble) and steps (Spellbook, the default, Quest, Quest details). The list's art is always dark and the page's light, so the text stays readable; the gold corners and bars come with Communities only.
- A grey `2/15` after the title of each quest that is a step of a tale.
- The title's tooltip names the tale, its status (Trivial, Routine, Immersive, Epic, Legendary, in the item quality colors), the step and how many steps are done.

Only the tales your faction and class can do are used. A quest in several tales belongs to the longest one.
"My level" uses the tale's first quest: started tales always show, others when you can start them and they aren't grey.
"Gold" comes with the data (`gold = true` in `Code/Data/TaleData.lua`, set by `tools/build-data.mjs`): a tale's money is the sum of its steps' money (a step with several quests counts the first one the rewards list has; a quest that costs money counts as it is). It is marked when that sum is above 0 and above the 80th percentile of the sums of the tales whose first quest is within 5 levels of its own, itself included. The percentile is by linear interpolation: the value at position 0.8 x (count - 1) of the sorted sums, between its two neighbours. 144 of the 757 tales are marked; the Tier 0.5 set isn't in that list and is never marked.

## Data

`Code/Data/TaleData.lua` and `Code/Data/QuestRewards.lua` are generated from Story Mode's `_Dev/forever-quest-series.csv` (Wowhead's quest series of 2 or more steps: 757 tales) and `_Dev/forever-quest-rewards.csv` (each of their quests' XP, money, items, choices and reputation: EG Link's data, Wowhead's quest list for what EG Link doesn't have, and Blizzard's Game Data API for what neither has; Story Mode's `_Dev/tools/quest-rewards.mjs` writes it):

    node tools/build-data.mjs ../StoryMode/_Dev/forever-quest-series.csv ../StoryMode/_Dev/forever-quest-rewards.csv

Where each quest's giver stands comes from QuestieDB (GPLv3), which Tales of the Old Roads needs installed: `Code/QuestieData.lua` reads it in game through its public API (`LibQuestieDB`, contract 4), as the QuestieDB team asks, so each QuestieDB update's fixes reach Tales of the Old Roads. It picks a giver friendly to your faction first, then an object that starts the quest, then the other givers, in the zone QuestieDB says the giver stands in. From QuestieDB too: the races that can take a quest and the quest a breadcrumb leads to, so a step you can't take shows as Skipped.

`Code/Data/DungeonQuests.lua` holds the tales' quests the game tags Dungeon. The game knows few quests' tags until each is loaded, so the DevTools scan DevQuestTagProbe reads them all in game (its `TalesQuestIDs.lua` lists the tales' quests); after its reload:

    luajit tools/build-dungeon-quests.lua "<game>/WTF/Account/<account>/SavedVariables/DevQuestTagProbe.lua"

`Code/Data/TierSet.lua`, the Tier 0.5 (Dungeon Set 2) quest line that Wowhead's series list doesn't have, one tale per class and faction, comes from cmangos' Classic database (GPLv3, cmangos/classic-db `Full_DB`); from the Tales folder:

    node tools/build-tier-set.mjs <ClassicDB .sql.gz>

The window's portrait is the game's world globe (`Interface\WorldMap\UI-World-Icon`) with our pencil trail and two red X marks over it: `Code/Media/portrait-trail.tga`, drawn by `tools/build-portrait-trail.py` (Python 3, Pillow; the same drawing on every run). Only the trail ships, the globe stays the game's own:

    python3 tools/build-portrait-trail.py

Quest names: the game's own once it knows them, else Wowhead's (or cmangos') English ones. Wowhead's data is used with Wowhead's permission, under GPL-3.0.

Quest rewards:

- Data from [Efficient Games](https://efficient.games), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Changed: only the tales' quests and their reward fields are kept, XP and reputation are worked out as amounts (the game's XP table times the quest's multiplier, rounded as the server rounds it; the game's reputation table), and Wowhead's values, then Blizzard's, fill what EG Link doesn't have.
- From [Wowhead's WoW Forever database](https://www.wowhead.com/forever): the rewards of the 75 quests EG Link doesn't have, and a few item rewards and choices. They are facts about the game and a small part of Wowhead's list, used in a free addon as fair use.
- From Blizzard's Game Data API: the money of 13 quests and one item reward, which neither of the others has. It is used as free use in a free, non-commercial addon, with no claim on Blizzard's content. The rest was checked against the API.
- World of Warcraft and its game data belong to Blizzard Entertainment. Tales of the Old Roads is not affiliated with or endorsed by Blizzard, Efficient Games or Wowhead.

## Tests

    tests/run_both.sh

## License

GPL-3.0 (see LICENSE). Parts are adapted from QuestChain by Tom (GPL-3.0): checking done quests and reading the quest log, a quest's state and a chain's progress (`Code/Tale.lua`), the Browse filters (`Code/Browse.lua`), the step icons (`Code/TaleDetail.lua`), the `2/4` tag format and its strip pattern, and hooking each quest log title once for its tooltip (`Code/QuestLogTags.lua`).

`Code/ControllerFocus.lua` and `Code/KeyLegend.lua` are copies of the DevTools snippets (WoWDevHelpers `luaSnippets`).
