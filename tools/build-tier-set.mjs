// Writes Data/TierSet.lua: the Tier 0.5 (Dungeon Set 2) quest line, one series
// per class and faction, which Wowhead's series list doesn't have. The quests,
// their order and rewards come from cmangos' Classic database (GPLv3), where
// each quest's giver stands from QuestieDB's data (GPLv3).
//
//   node tools/build-tier-set.mjs <ClassicDB .sql.gz> <QuestieDB folder>
//
// Run from the Tales folder: it reads QuestieDB with Story Mode's
// ../StoryMode/_Dev/tools/questiedb-quest-givers.mjs.
//
// The dump: cmangos/classic-db, Full_DB. Its quest_template links a quest to
// the next (NextQuestId, NextQuestInChain) and to the one before (PrevQuestId).
// A step is every quest the same number of links after the first one: the
// four Components of Importance, any one completes it.

import { createReadStream, readFileSync, writeFileSync } from "node:fs";
import { createInterface } from "node:readline";
import { createGunzip } from "node:zlib";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const OUTPUT_FILE = path.join(path.dirname(fileURLToPath(import.meta.url)), "..", "Data", "TierSet.lua");
const FIRST_QUEST = "An Earnest Proposition";
const SERIES_NAME = "Tier 0.5 set";
const CLASS_BITS = { WARRIOR: 1, PALADIN: 2, HUNTER: 4, ROGUE: 8, PRIEST: 16, SHAMAN: 64, MAGE: 128, WARLOCK: 256, DRUID: 1024 };
const FACTION_RACES = { Alliance: 1 | 4 | 8 | 64, Horde: 2 | 16 | 32 | 128 };
// At the top level a quest's XP comes as money: cmangos keeps that money
// (RewMoneyMaxLevel), 0.6 copper per XP point.
const COPPER_PER_XP = 0.6;
// quest_template's Type for the quests the game tags Dungeon.
const DUNGEON_TYPE = 81;

// The rows of one INSERT's VALUES: ( 'text', 12, ... ), ...
export function sqlRows(body) {
  const rows = [];
  let index = 0;
  while (index < body.length) {
    if (body[index] !== "(") { index += 1; continue; }
    index += 1;
    const row = [];
    let text = "";
    let quoted = false;
    for (;;) {
      const character = body[index];
      if (quoted) {
        if (character === "\\") { text += body[index + 1]; index += 2; continue; }
        if (character === "'" && body[index + 1] === "'") { text += "'"; index += 2; continue; }
        if (character === "'") quoted = false;
        else text += character;
        index += 1;
        continue;
      }
      index += 1;
      if (character === "'") quoted = true;
      else if (character === "," || character === ")") {
        row.push(text);
        text = "";
        if (character === ")") break;
      } else text += character;
    }
    rows.push(row);
  }
  return rows;
}

async function readQuests(dumpFile) {
  const columns = [];
  const quests = new Map();
  let inTable = false;
  let insert = null;
  const keep = (body) => {
    for (const row of sqlRows(body)) {
      const quest = Object.fromEntries(columns.map((column, index) => [column, row[index]]));
      quests.set(Number(quest.entry), quest);
    }
  };
  const lines = createInterface({ input: createReadStream(dumpFile).pipe(createGunzip()), crlfDelay: Infinity });
  for await (const line of lines) {
    if (insert !== null) {
      insert += "\n" + line;
      if (line.trimEnd().endsWith(";")) { keep(insert); insert = null; }
      continue;
    }
    if (line.startsWith("CREATE TABLE `quest_template`")) { inTable = true; continue; }
    if (inTable && line.startsWith("  `")) { columns.push(line.split("`")[1]); continue; }
    if (inTable && line.startsWith(")")) inTable = false;
    if (line.startsWith("INSERT INTO `quest_template`")) {
      const body = line.slice(line.indexOf("VALUES") + 6);
      if (body.trimEnd().endsWith(";")) keep(body);
      else insert = body;
    }
  }
  return quests;
}

const number = (quest, column) => Number(quest[column] || 0);

function fits(quest, classBit, races) {
  const classes = number(quest, "RequiredClasses");
  const questRaces = number(quest, "RequiredRaces");
  return (classes === 0 || (classes & classBit) !== 0) && (questRaces === 0 || (questRaces & races) !== 0);
}

// The quest line from its first quest, as steps: each quest goes at the
// longest run of links from the first one.
export function tierSteps(quests, classBit, races) {
  const first = [...quests.entries()].find(([, quest]) => quest.Title === FIRST_QUEST && fits(quest, classBit, races));
  if (!first) return null;
  const after = new Map();
  for (const [id, quest] of quests) {
    const previous = Math.abs(number(quest, "PrevQuestId"));
    if (previous) after.set(previous, [...(after.get(previous) || []), id]);
  }
  const nextOf = (id) => {
    const quest = quests.get(id);
    return [number(quest, "NextQuestInChain"), Math.max(number(quest, "NextQuestId"), 0), ...(after.get(id) || [])]
      .filter((next) => next && quests.has(next) && fits(quests.get(next), classBit, races));
  };
  const depth = new Map([[first[0], 0]]);
  const waiting = [first[0]];
  while (waiting.length) {
    const id = waiting.shift();
    for (const next of nextOf(id)) {
      if ((depth.get(next) ?? -1) < depth.get(id) + 1) {
        depth.set(next, depth.get(id) + 1);
        waiting.push(next);
      }
    }
  }
  const steps = [];
  for (const [id, stepIndex] of depth) (steps[stepIndex] ||= []).push(id);
  return steps.filter(Boolean).map((step) => step.sort((first, second) => first - second));
}

function rewards(quest) {
  const pairs = (idColumn, countColumn, count) => Array.from({ length: count }, (_, index) =>
    [number(quest, `${idColumn}${index + 1}`), number(quest, `${countColumn}${index + 1}`)]).filter(([id]) => id > 0);
  return {
    xp: Math.round(number(quest, "RewMoneyMaxLevel") / COPPER_PER_XP),
    money: Math.max(number(quest, "RewOrReqMoney"), 0),
    items: pairs("RewItemId", "RewItemCount", 4),
    choices: pairs("RewChoiceItemId", "RewChoiceItemCount", 6),
    reputation: pairs("RewRepFaction", "RewRepValue", 5),
  };
}

const luaString = (text) => JSON.stringify(text);
const luaPairs = (pairs) => `{ ${pairs.map(([id, amount]) => `{ ${id}, ${amount} }`).join(", ")} }`;

function toLua(seriesList, quests, givers) {
  const lines = [
    "-- Generated by tools/build-tier-set.mjs from cmangos' Classic database (GPLv3) and QuestieDB's data (GPLv3). Do not edit.",
    "-- The Tier 0.5 quest line, one series per class and faction (tierSet: the Fewest steps slider's last stop),",
    "-- added to SeriesData's list; its quests' rewards, givers and Dungeon tags added to QuestRewards, QuestGivers and DungeonQuests.",
    "local _, addon = ...",
    "local tierSeries = {",
  ];
  for (const series of seriesList) {
    const names = series.steps.flat().map((id) => `[${id}] = ${luaString(quests.get(id).Title)}`).join(", ");
    lines.push(`  { name = ${luaString(SERIES_NAME)}, status = "legendary", faction = ${luaString(series.faction)}, `
      + `classes = { ${luaString(series.className)} }, level = 60, minLevel = 58, zoneID = ${series.zoneID}, tierSet = true,\n`
      + `    steps = { ${series.steps.map((step) => `{ ${step.join(", ")} }`).join(", ")} },\n    names = { ${names} } },`);
  }
  lines.push("}", "for _, series in ipairs(tierSeries) do table.insert(addon.SeriesList, series) end", "", "local rewards = {");
  const questIDs = [...new Set(seriesList.flatMap((series) => series.steps.flat()))].sort((first, second) => first - second);
  for (const id of questIDs) {
    const reward = rewards(quests.get(id));
    const fields = [];
    if (reward.xp) fields.push(`xp = ${reward.xp}`);
    if (reward.money) fields.push(`money = ${reward.money}`);
    if (reward.items.length) fields.push(`items = ${luaPairs(reward.items)}`);
    if (reward.choices.length) fields.push(`choices = ${luaPairs(reward.choices)}`);
    if (reward.reputation.length) fields.push(`reputation = ${luaPairs(reward.reputation)}`);
    if (fields.length) lines.push(`  [${id}] = { ${fields.join(", ")} },`);
  }
  lines.push("}", "for questID, reward in pairs(rewards) do addon.QuestRewards[questID] = addon.QuestRewards[questID] or reward end", "", "local givers = {");
  for (const id of questIDs) {
    const giver = givers(id);
    if (giver) lines.push(`  [${id}] = { ${giver.map}, ${Number((giver.x / 100).toFixed(4))}, ${Number((giver.y / 100).toFixed(4))} },`);
  }
  lines.push("}", "for questID, giver in pairs(givers) do addon.QuestGivers[questID] = addon.QuestGivers[questID] or giver end", "");
  const dungeonIDs = questIDs.filter((id) => number(quests.get(id), "Type") === DUNGEON_TYPE);
  lines.push(`for _, questID in ipairs({ ${dungeonIDs.join(", ")} }) do addon.DungeonQuests[questID] = true end`, "");
  return lines.join("\n");
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [dumpFile, questieFolder] = process.argv.slice(2);
  if (!dumpFile || !questieFolder) {
    console.error("Usage: node tools/build-tier-set.mjs <ClassicDB .sql.gz> <QuestieDB folder>");
    process.exit(1);
  }
  const { readStore, readUiMaps, questGiver } = await import(
    pathToFileURL(path.resolve("../StoryMode/_Dev/tools/questiedb-quest-givers.mjs")).href);
  const quests = await readQuests(dumpFile);
  const store = readStore(readFileSync(path.join(questieFolder, "QuestieDB_Forever.toc"), "utf8"));
  const uiMapOf = readUiMaps(readFileSync(path.join(questieFolder, "support", "Forever", "Zones", "areaIdToUiMapId.lua"), "utf8"));
  const seriesList = [];
  for (const [faction, races] of Object.entries(FACTION_RACES)) {
    for (const [className, classBit] of Object.entries(CLASS_BITS)) {
      const steps = tierSteps(quests, classBit, races);
      if (steps) seriesList.push({ faction, className, steps, zoneID: number(quests.get(steps[0][0]), "ZoneOrSort") });
    }
  }
  writeFileSync(OUTPUT_FILE, toLua(seriesList, quests, (id) => questGiver(store, uiMapOf, id)));
  console.log(`Wrote ${seriesList.length} Tier 0.5 series (${seriesList.map((series) => `${series.faction} ${series.className} ${series.steps.length}`).join(", ")}) to ${OUTPUT_FILE}`);
}
