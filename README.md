# Quest Series (proof of concept)

Wowhead's quest series for WoW Forever, shown in the game's own quest log.

- A grey `2/15` after the title of each quest that is a step of a series.
- The title's tooltip names the series, its status (Routine, Immersive, Epic, Legendary, in the item quality colors), the step and how many steps are done.
- `/qser` lists the series you have started, by level, with steps done.

Only the series your faction and class can do are used. A quest in several series belongs to the longest one.

## Data

`Data/SeriesData.lua` is generated from Story Mode's `_Dev/forever-quest-series.csv` (375 Wowhead series of 3 or more steps):

    node tools/build-data.mjs ../StoryMode.worktrees/new-quest-lines/_Dev/forever-quest-series.csv

Quest names are Wowhead's English ones. Wowhead's data is for this private proof of concept; check Wowhead's terms before publishing it.

## Tests

    tests/run_both.sh

## License

GPL-3.0 (see LICENSE). Parts of `Code/Series.lua` and `Code/QuestLogTags.lua` are adapted from QuestChain by Tom (GPL-3.0): checking done quests and reading the quest log, the `2/4` tag format and its strip pattern, and hooking each quest log title once for its tooltip.
