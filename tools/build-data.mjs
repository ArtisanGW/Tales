// Writes Data/SeriesData.lua and Data/QuestRewards.lua from Story Mode's quest
// series list (Wowhead) and quest rewards list (EG Link's data, Wowhead's for
// what EG Link doesn't have, Blizzard's API for what neither has; Story Mode's
// _Dev/tools/quest-rewards.mjs writes it).
//
//   node tools/build-data.mjs <forever-quest-series.csv> <forever-quest-rewards.csv>
//
// The CSV is StoryMode's _Dev/forever-quest-series.csv: one series of 2 or more
// steps per line. In quest_ids, steps are split by spaces and the quests of one
// step (either one counts) by "/"; quest_names matches it with " | " and " / ".
//
// gold: a series whose money is well above that of the series around its
// level (the Gold filter). Its money is the sum of its steps' money; it is
// marked when that sum is above 0 and above the 80th percentile of the sums
// of the series whose first quest is within 5 levels of its own (itself
// included). The percentile is the linear interpolation one: the value at
// position 0.8 x (count - 1) of the sorted sums, between its two neighbours.

import { readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const DATA_FOLDER = path.join(path.dirname(fileURLToPath(import.meta.url)), "..", "Data");
const OUTPUT_FILE = path.join(DATA_FOLDER, "SeriesData.lua");
const REWARDS_FILE = path.join(DATA_FOLDER, "QuestRewards.lua");

// One CSV line as fields: commas split them, except inside "quoted" fields.
export function parseCsvLine(line) {
  const fields = [];
  let field = "";
  let quoted = false;
  for (let index = 0; index < line.length; index++) {
    const character = line[index];
    if (quoted) {
      if (character === '"' && line[index + 1] === '"') { field += '"'; index++; }
      else if (character === '"') quoted = false;
      else field += character;
    } else if (character === '"') quoted = true;
    else if (character === ",") { fields.push(field); field = ""; }
    else field += character;
  }
  fields.push(field);
  return fields;
}

export function readSeries(csvText) {
  const [header, ...lines] = csvText.split(/\r?\n/).filter((line) => line !== "");
  const columns = parseCsvLine(header);
  return lines.map((line) => {
    const fields = parseCsvLine(line);
    const row = Object.fromEntries(columns.map((column, index) => [column, fields[index]]));
    const names = questNames(row);
    const steps = row.quest_ids.split(" ").map((step) => step.split("/").map(Number));
    // Wowhead leaves some series unnamed: the first of its quests that has a name.
    const firstQuestName = steps.flat().map((questID) => names[questID]).find(Boolean);
    return {
      name: row.name || firstQuestName,
      status: row.status,
      faction: row.faction,
      classes: row.classes ? row.classes.split(" ") : [],
      level: Number(row.level),
      minLevel: Number(row.min_level),
      zoneID: Number(row.zone_id),
      steps,
      names,
    };
  // A series with no name left is made of quests the game doesn't use.
  }).filter((series) => series.name);
}

// Wowhead's name for quests left in the game's data but never given.
const UNUSED_QUEST_NAME = "<UNUSED>";

// questID -> Wowhead's name, when the names line up with the IDs.
function questNames(row) {
  const ids = row.quest_ids.split(" ").map((step) => step.split("/"));
  const names = row.quest_names.split(" | ").map((step) => step.split(" / "));
  const byID = {};
  ids.forEach((step, stepIndex) => step.forEach((id, index) => {
    const name = names[stepIndex]?.[index];
    if (name && name !== UNUSED_QUEST_NAME && names[stepIndex].length === step.length) byID[id] = name;
  }));
  return byID;
}

const GOLD_PERCENTILE = 0.8;
const GOLD_LEVEL_RANGE = 5;

// The value below which the given fraction (0 to 1) of the values lies, by
// linear interpolation: position fraction x (count - 1) in the sorted values,
// between the two values around it. One value: that value.
export function percentile(values, fraction) {
  const sorted = [...values].sort((first, second) => first - second);
  const position = fraction * (sorted.length - 1);
  const below = Math.floor(position);
  const above = Math.min(below + 1, sorted.length - 1);
  return sorted[below] + (sorted[above] - sorted[below]) * (position - below);
}

// A series' money in copper: each step's money added up. A step with several
// quests counts the first one the rewards list has, as the window does. A
// quest that costs money counts as it is (below 0).
export function seriesMoney(series, rewardsByQuestID) {
  let money = 0;
  for (const step of series.steps) {
    const questID = step.find((id) => rewardsByQuestID.has(id));
    if (questID !== undefined) money += rewardsByQuestID.get(questID).money;
  }
  return money;
}

// Sets gold = true on the series whose money is above 0 and above the 80th
// percentile of the series within 5 levels of it (see the top of this file).
export function markGold(seriesList, quests) {
  const rewardsByQuestID = new Map(quests.map((quest) => [quest.id, quest]));
  const moneyOf = new Map(seriesList.map((series) => [series, seriesMoney(series, rewardsByQuestID)]));
  for (const series of seriesList) {
    const peers = seriesList.filter((other) => Math.abs(other.level - series.level) <= GOLD_LEVEL_RANGE);
    const threshold = percentile(peers.map((peer) => moneyOf.get(peer)), GOLD_PERCENTILE);
    const money = moneyOf.get(series);
    if (money > 0 && money > threshold) series.gold = true;
  }
  return seriesList;
}

const luaString = (text) => JSON.stringify(text);

export function toLua(seriesList) {
  const lines = [
    "-- Generated by tools/build-data.mjs from Story Mode's Wowhead quest series list. Do not edit.",
    "-- steps: one list of quest IDs per step; any one of them completes the step.",
    "-- names: questID -> Wowhead's English name. zoneID: the game's area ID, or below 0 a Wowhead category (class quests).",
    "-- gold: its money is above the 80th percentile of the series within 5 levels of it (the Gold filter).",
    "local _, addon = ...",
    "addon.SeriesList = {",
  ];
  for (const series of seriesList) {
    const classes = series.classes.length ? `{ ${series.classes.map(luaString).join(", ")} }` : "{}";
    const steps = series.steps.map((step) => `{ ${step.join(", ")} }`).join(", ");
    const names = Object.entries(series.names).map(([id, name]) => `[${id}] = ${luaString(name)}`).join(", ");
    lines.push(`  { name = ${luaString(series.name)}, status = ${luaString(series.status)}, faction = ${luaString(series.faction)}, `
      + `classes = ${classes}, level = ${series.level}, minLevel = ${series.minLevel}, zoneID = ${series.zoneID},${series.gold ? " gold = true," : ""}\n`
      + `    steps = { ${steps} },\n    names = { ${names} } },`);
  }
  lines.push("}", "");
  return lines.join("\n");
}

// The rewards CSV (Story Mode's _Dev/forever-quest-rewards.csv): one quest
// per line; items, choices and reputation as space separated "id:amount".
export function readRewards(csvText) {
  const [header, ...lines] = csvText.split(/\r?\n/).filter((line) => line !== "");
  const columns = parseCsvLine(header);
  const pairs = (field) => (field ? field.split(" ").map((pair) => pair.split(":").map(Number)) : []);
  return lines.map((line) => {
    const fields = parseCsvLine(line);
    const row = Object.fromEntries(columns.map((column, index) => [column, fields[index]]));
    return { id: Number(row.id), xp: Number(row.xp), money: Number(row.money),
      items: pairs(row.items), choices: pairs(row.choices), reputation: pairs(row.reputation) };
  });
}

export function rewardsToLua(quests) {
  const list = (pairs) => `{ ${pairs.map(([id, amount]) => `{ ${id}, ${amount} }`).join(", ")} }`;
  const lines = [
    "-- Generated by tools/build-data.mjs from Story Mode's quest rewards list. Do not edit.",
    "-- Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).",
    "-- Changed: only the series' quests are kept, XP and reputation are worked out as amounts, and Wowhead's",
    "-- values (https://www.wowhead.com/forever) fill what EG Link doesn't have, and Blizzard's Game Data API's",
    "-- what neither has (the money of 13 quests and one item).",
    "-- questID -> xp, money (copper), items and choices ({ itemID, count }), reputation ({ factionID, amount }); empty ones left out.",
    "local _, addon = ...",
    "addon.QuestRewards = {",
  ];
  for (const quest of quests) {
    const fields = [];
    if (quest.xp) fields.push(`xp = ${quest.xp}`);
    if (quest.money) fields.push(`money = ${quest.money}`);
    if (quest.items.length) fields.push(`items = ${list(quest.items)}`);
    if (quest.choices.length) fields.push(`choices = ${list(quest.choices)}`);
    if (quest.reputation.length) fields.push(`reputation = ${list(quest.reputation)}`);
    if (fields.length) lines.push(`  [${quest.id}] = { ${fields.join(", ")} },`);
  }
  lines.push("}", "");
  return lines.join("\n");
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [csvFile, rewardsFile] = process.argv.slice(2);
  if (!csvFile || !rewardsFile) {
    console.error("Usage: node tools/build-data.mjs <forever-quest-series.csv> <forever-quest-rewards.csv>");
    process.exit(1);
  }
  const quests = readRewards(readFileSync(rewardsFile, "utf8"));
  const seriesList = markGold(readSeries(readFileSync(csvFile, "utf8")), quests);
  writeFileSync(OUTPUT_FILE, toLua(seriesList));
  console.log(`Wrote ${seriesList.length} series to ${OUTPUT_FILE}, ${seriesList.filter((series) => series.gold).length} of them marked gold`);
  writeFileSync(REWARDS_FILE, rewardsToLua(quests));
  console.log(`Wrote the rewards of ${quests.length} quests to ${REWARDS_FILE}`);
}
