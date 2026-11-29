#!/usr/bin/env node
// Keeps the kind codes of entities in one list. Run from the root of smc-docs (scripts/check.sh does):
//   - domains/entity-kinds.md lists every code once, in lower case with hyphens
//   - every targetKind of an x-smc-read-audit in a contract is in the list
//   - every entity a domains/<module>/events.md names is in the list
// Without the list there is nothing to keep: that is fine as long as no contract and no event names a kind.
import { existsSync, readFileSync, readdirSync } from "node:fs";

const LIST = "domains/entity-kinds.md";
const CODE = /^[a-z][a-z0-9]*(-[a-z0-9]+)*$/;
const problems = [];
const say = (text) => problems.push(text);
const read = (path) => readFileSync(path, "utf8");
const cellsOf = (line) => line.trim().replace(/^\|/, "").replace(/\|$/, "").split("|").map((cell) => cell.trim());
const bare = (cell) => cell.replace(/^`|`$/g, "");

const used = []; // { kind, where }
const contracts = existsSync("contracts/openapi") ? readdirSync("contracts/openapi").filter((name) => name.endsWith(".yaml")) : [];
for (const name of contracts.sort()) {
  const path = `contracts/openapi/${name}`;
  read(path).split("\n").forEach((line, index) => {
    const found = /^\s*targetKind:\s*([^\s#]+)/.exec(line);
    if (found) used.push({ kind: found[1].replace(/^["']|["']$/g, ""), where: `${path}:${index + 1}` });
  });
}
const modules = existsSync("domains") ? readdirSync("domains", { withFileTypes: true }).filter((entry) => entry.isDirectory()) : [];
for (const module of modules.map((entry) => entry.name).sort()) {
  const path = `domains/${module}/events.md`;
  if (!existsSync(path)) continue;
  let column = -1;
  read(path).split("\n").forEach((line, index) => {
    if (!line.trim().startsWith("|")) {
      column = -1;
      return;
    }
    const cells = cellsOf(line);
    if (column < 0) {
      column = cells.indexOf("實體");
      if (column < 0) say(`${path}:${index + 1}：事件的表要有「實體」這一欄`);
      return;
    }
    if (cells.every((cell) => /^:?-+:?$/.test(cell))) return;
    const kind = bare(cells[column] ?? "");
    if (!kind) say(`${path}:${index + 1}：這個事件沒有寫是哪一種實體`);
    else used.push({ kind, where: `${path}:${index + 1}` });
  });
}

const listed = new Set();
if (existsSync(LIST)) {
  for (const [index, line] of read(LIST).split("\n").entries()) {
    const found = /^\|\s*`([^`]*)`\s*\|/.exec(line);
    if (!found) continue;
    const code = found[1];
    if (!CODE.test(code)) say(`${LIST}:${index + 1}：種類代碼「${code}」要用小寫英文，單字之間用連字號`);
    if (listed.has(code)) say(`${LIST}:${index + 1}：種類代碼「${code}」重複`);
    listed.add(code);
  }
  if (listed.size === 0) say(`${LIST}：表裡沒有任何種類代碼`);
} else if (used.length > 0) {
  say(`契約或事件用到了種類代碼，但是沒有 ${LIST}`);
}
for (const { kind, where } of used) {
  if (existsSync(LIST) && !listed.has(kind)) say(`${where}：種類代碼「${kind}」不在 ${LIST}`);
}

if (problems.length > 0) {
  for (const problem of problems) console.log(problem);
  console.log(`種類代碼只在 ${LIST} 管：先在那裡加一列，再用它`);
  process.exit(1);
}
if (existsSync(LIST)) console.log(`✓ ${listed.size} 個種類代碼；契約和事件用到 ${used.length} 次，都在清單裡`);
