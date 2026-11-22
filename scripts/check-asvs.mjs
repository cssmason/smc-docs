#!/usr/bin/env node
// Keeps security/asvs-l3.md true to itself. Run from the root of smc-docs (scripts/check.sh does):
//   - every requirement of tools/asvs/5.0.0.tsv has exactly one row, in the same order, at the same level
//   - a row has an owner and one of the eleven states
//   - a row that says "decided not to do" says on which day that was decided
//   - the numbers under 〈總覽〉 are the numbers of the rows
//   - a rule that is cited (SEC-, AUTHZ-, LOG-, T-, API-, DC-, ADR) exists where such rules are kept
//   - what is not done yet is listed under 〈缺口〉, and nothing that is done or does not apply is listed there
import { readFileSync, readdirSync } from "node:fs";

const MATRIX = "security/asvs-l3.md";
const CANON = "tools/asvs/5.0.0.tsv";
const STATES = ["有", "有，沒測", "部分", "審查", "每張票", "還沒", "沒有規則", "待確認", "外部", "不做", "不適用"];
const OWNERS = new Set(["平台", "契約", "功能", "前端", "基礎設施", "身分提供者", "流程"]);
const NOT_A_GAP = new Set(["有", "不適用"]);
const ALWAYS_A_GAP = new Set(["還沒", "沒有規則"]);
const HOME_OF = {
  SEC: "security/baseline.md",
  AUTHZ: "security/authorization.md",
  LOG: "security/audit-and-logging.md",
  T: "security/threat-model.md",
  API: "contracts/conventions.md",
  DC: "docs/data-design.md",
};

const problems = [];
let drifted = false; // a number or the list of gaps no longer follows the rows: say how the three go together
const say = (text) => problems.push(text);
const sayDrift = (text) => {
  drifted = true;
  say(text);
};
const read = (path) => readFileSync(path, "utf8");

const canon = read(CANON).split("\n").filter((line) => line && !line.startsWith("#")).map((line) => line.split("\t"));
const levelOf = new Map();
for (const [id, level] of canon) {
  if (!/^\d{1,2}\.\d{1,2}\.\d{1,2}$/.test(id ?? "") || !/^[123]$/.test(level ?? "")) say(`${CANON}：看不懂這一列「${id}\t${level}」`);
  if (levelOf.has(id)) say(`${CANON}：${id} 重複`);
  levelOf.set(id, level);
}

const text = read(MATRIX);
// The part of the document under a heading of the second level, up to the next one
const section = (title) => {
  const start = text.indexOf(`\n## ${title}\n`);
  if (start < 0) {
    say(`${MATRIX}：找不到〈${title}〉`);
    return "";
  }
  const end = text.indexOf("\n## ", start + 1);
  return text.slice(start, end < 0 ? text.length : end);
};
const cells = (line) => line.split("|").slice(1, -1).map((cell) => cell.trim());

// Rows
const rows = [];
for (const line of section("逐條對照").split("\n")) {
  if (!/^\| \d+\.\d+\.\d+ \|/.test(line)) continue;
  const row = cells(line);
  if (row.length !== 7) {
    say(`${row[0]}：這一列要有 7 格（編號、級、要求、誰負責、現況、依據、說明），現在是 ${row.length} 格`);
    continue;
  }
  const [id, level, topic, owner, state, , note] = row;
  rows.push({ id, level, state });
  if (!levelOf.has(id)) say(`${id}：${CANON} 沒有這個編號`);
  else if (levelOf.get(id) !== level) say(`${id}：級別寫 ${level}，${CANON} 是 ${levelOf.get(id)}`);
  if (!topic) say(`${id}：「要求」是空的`);
  if (!STATES.includes(state)) say(`${id}：現況只能是 ${STATES.join("、")}，現在是「${state}」`);
  if (state === "不適用" ? owner !== "" : owner === "") say(`${id}：不適用的不寫「誰負責」，其他的都要寫`);
  if (state === "不做" && !/\d{4}-\d{2}-\d{2} 決定不做/.test(note)) {
    say(`${id}：決定不做的要寫是哪一天決定的，「說明」裡要有「<日期> 決定不做」，後面接理由`);
  }
  for (const who of owner.split("、").filter(Boolean)) {
    if (!OWNERS.has(who)) say(`${id}：「誰負責」只能是 ${[...OWNERS].join("、")}，現在有「${who}」`);
  }
}
const seen = rows.map((row) => row.id);
const missing = canon.map(([id]) => id).filter((id) => !seen.includes(id));
if (missing.length) say(`〈逐條對照〉少了：${missing.join("、")}`);
const twice = seen.filter((id, at) => seen.indexOf(id) !== at);
if (twice.length) say(`〈逐條對照〉重複：${[...new Set(twice)].join("、")}`);
if (!missing.length && !twice.length && seen.join() !== canon.map(([id]) => id).join()) {
  const at = seen.findIndex((id, index) => id !== canon[index]?.[0]);
  say(`〈逐條對照〉的順序和 ${CANON} 不同，從 ${seen[at]} 開始`);
}

// Numbers
const count = (states, level) => rows.filter((row) => states.includes(row.state) && (!level || row.level === level)).length;
const overview = section("總覽");
const numbersOf = new Map();
for (const line of overview.split("\n")) {
  const row = cells(line);
  if (row.length === 5 && /^\d+$/.test(row[4])) numbersOf.set(row[0], row.slice(1).map(Number));
}
for (const state of [...STATES, "合計"]) {
  const states = state === "合計" ? STATES : [state];
  const want = [count(states, "1"), count(states, "2"), count(states, "3"), count(states)];
  const got = numbersOf.get(state);
  if (!got) say(`〈總覽〉少了「${state}」那一列`);
  else if (got.join() !== want.join()) sayDrift(`〈總覽〉的「${state}」寫 ${got.join("、")}，照〈逐條對照〉算是 ${want.join("、")}`);
}
for (const line of overview.split("\n")) {
  const row = cells(line);
  if (row.length !== 3 || !/^\d+$/.test(row[2])) continue;
  const states = row[1].split("、");
  const unknown = states.filter((state) => !STATES.includes(state));
  if (unknown.length) say(`〈總覽〉的「${row[0]}」列了沒有的現況：${unknown.join("、")}`);
  else if (count(states) !== Number(row[2])) sayDrift(`〈總覽〉的「${row[0]}」寫 ${row[2]}，照〈逐條對照〉算是 ${count(states)}`);
}
const applies = overview.match(/適用的是 (\d+) 條/);
if (applies && Number(applies[1]) !== rows.length - count(["不適用"])) {
  sayDrift(`〈總覽〉寫適用的是 ${applies[1]} 條，照〈逐條對照〉算是 ${rows.length - count(["不適用"])}`);
}

// Gaps
const stateOf = new Map(rows.map((row) => [row.id, row.state]));
const listed = new Set(section("缺口").match(/(?<![\d.])\d{1,2}\.\d{1,2}\.\d{1,2}(?![\d.])/g) ?? []);
for (const id of listed) {
  if (!stateOf.has(id)) say(`〈缺口〉列了 ${id}，〈逐條對照〉沒有這一條`);
  else if (NOT_A_GAP.has(stateOf.get(id))) sayDrift(`〈缺口〉列了 ${id}，它的現況是「${stateOf.get(id)}」：從〈缺口〉拿掉`);
}
const unlisted = rows.filter((row) => ALWAYS_A_GAP.has(row.state) && !listed.has(row.id)).map((row) => row.id);
if (unlisted.length) sayDrift(`還沒做或沒有規則，卻沒有列在〈缺口〉：${unlisted.join("、")}`);

// Rules that are cited
const homes = new Map();
const kept = (path) => {
  if (!homes.has(path)) homes.set(path, read(path));
  return homes.get(path);
};
const cited = new Map([...text.matchAll(/\b(SEC|AUTHZ|LOG|API|DC|T)-\d+\b/g)].map((match) => [match[0], match[1]]));
for (const [rule, prefix] of cited) {
  if (!new RegExp(`(^|[^A-Za-z0-9-])${rule}([^0-9]|$)`, "m").test(kept(HOME_OF[prefix]))) say(`引用了 ${rule}，${HOME_OF[prefix]} 沒有這一條`);
}
const decisions = readdirSync("docs/adr");
for (const number of new Set([...text.matchAll(/\bADR (\d{4})\b/g)].map((match) => match[1]))) {
  if (!decisions.some((file) => file.startsWith(`${number}-`))) say(`引用了 ADR ${number}，docs/adr/ 沒有這一份`);
}

if (problems.length) {
  for (const problem of problems) console.log(`✗ ${MATRIX}：${problem}`);
  if (drifted) console.log("改一條的「現況」時，〈總覽〉的數字和〈缺口〉的清單要跟著改。");
  process.exit(1);
}
console.log(`${rows.length} 條都在，數字、缺口和引用的規則對得起來`);
