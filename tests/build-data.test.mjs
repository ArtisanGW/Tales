// node --test tests/build-data.test.mjs
import assert from "node:assert/strict";
import test from "node:test";
import { markGold, percentile, readTales, taleMoney, toLua } from "../tools/build-data.mjs";

const tale = (name, level, steps) => ({ name, status: "routine", faction: "Both", classes: [], level, minLevel: level, zoneID: 12, steps, names: {} });
const quest = (id, money) => ({ id, xp: 0, money, items: [], choices: [], reputation: [] });

test("percentile: linear interpolation between the sorted values", () => {
  assert.equal(percentile([10, 20, 30, 40, 50], 0.8), 42, "position 3.2: a fifth of the way from 40 to 50");
  assert.equal(percentile([50, 10, 40, 20, 30], 0.8), 42, "the order given doesn't matter");
  assert.equal(percentile([0, 100], 0.8), 80);
  assert.equal(percentile([7], 0.8), 7, "one value: that value");
  assert.equal(percentile([0, 0, 0, 0, 0, 5], 0.8), 0, "position 4: the fifth value");
});

test("taleMoney adds the steps up: the first quest of a step the list has, costs as they are", () => {
  const rewards = new Map([quest(1, 100), quest(2, -30), quest(4, 500), quest(5, 7)].map((entry) => [entry.id, entry]));
  assert.equal(taleMoney(tale("Plain", 10, [[1], [2]]), rewards), 70);
  assert.equal(taleMoney(tale("Either", 10, [[3, 4, 5], [1]]), rewards), 600, "quest 3 isn't in the list: quest 4 counts, not 5");
  assert.equal(taleMoney(tale("Unknown", 10, [[8], [9]]), rewards), 0);
});

test("markGold: above 0 and above the 80th percentile of the tales within 5 levels", () => {
  const quests = [quest(1, 10), quest(2, 20), quest(3, 30), quest(4, 40), quest(5, 50), quest(6, 45), quest(7, 5), quest(8, -5)];
  const taleList = [
    tale("Ten", 10, [[1]]), tale("Twenty", 11, [[2]]), tale("Thirty", 12, [[3]]), tale("Forty", 13, [[4]]), tale("Fifty", 15, [[5]]),
    tale("Far", 30, [[6]]), tale("Far poor", 31, [[7]]),
    tale("Alone", 50, [[9]]), tale("Costs", 60, [[8]]),
  ];
  markGold(taleList, quests);
  const gold = taleList.filter((entry) => entry.gold).map((entry) => entry.name);
  // Levels 10 to 15 are each other's peers: 80th percentile 42, only 50 is above it.
  // "Far" (45) is richer than "Forty" but is only compared with "Far poor": percentile 37.
  assert.deepEqual(gold, ["Fifty", "Far"]);
  assert.equal(taleList.find((entry) => entry.name === "Alone").gold, undefined, "no money: never gold, even alone at its level");
  assert.equal(taleList.find((entry) => entry.name === "Costs").gold, undefined, "money below 0: never gold");
});

test("markGold: the level range is 5 levels each way, its ends included", () => {
  const quests = [quest(1, 100), quest(2, 1000), quest(3, 1000), quest(4, 1000), quest(5, 1000), quest(6, 1000), quest(7, 10)];
  const richTales = [2, 3, 4, 5, 6].map((id) => tale(`Rich ${id}`, 15, [[id]]));
  const within = [tale("Low", 10, [[1]]), tale("Lowest", 10, [[7]]), ...richTales];
  assert.equal(markGold(within, quests)[0].gold, undefined, "5 levels away: compared with the rich ones, and not above");
  const outside = [tale("Low", 9, [[1]]), tale("Lowest", 9, [[7]]), ...richTales.map((entry) => ({ ...entry }))];
  assert.equal(markGold(outside, quests)[0].gold, true, "6 levels away: only compared with Lowest");
});

test("toLua writes gold = true only on the marked tales", () => {
  const lua = toLua([{ ...tale("Rich", 10, [[1]]), gold: true }, tale("Poor", 10, [[2]])]);
  assert.match(lua, /name = "Rich".*zoneID = 12, gold = true,\n/);
  assert.doesNotMatch(lua, /name = "Poor".*gold/);
});

test("readTales: an unnamed tale takes its first named quest's name; one of unused quests only is left out", () => {
  const csv = [
    "id,name,status,quests,faction,classes,level,min_level,zone_id,quest_ids,quest_names",
    "988,,trivial,2,Both,,20,10,148,988 995, | Escape Through Stealth",
    "5665,,trivial,2,Alliance,PRIEST,15,15,-262,5665/5666/5667 5664, / <UNUSED> / <UNUSED> | <UNUSED>",
    "7,Named,trivial,2,Both,,5,1,12,7 8,First | Second",
  ].join("\n");
  const rows = readTales(csv);
  assert.deepEqual(rows.map((row) => row.name), ["Escape Through Stealth", "Named"]);
  assert.deepEqual(rows[0].names, { 995: "Escape Through Stealth" });
});
