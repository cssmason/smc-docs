#!/usr/bin/env node
// Keeps a number on the overview and the list behind it the same thing. scripts/check.sh runs it from the root of
// smc-docs and says where the YAML parser of the pinned Spectral tree is (SMC_YAML):
//   - an operation marked x-smc-count-of names a list of the same contract, asks for the same permission, answers
//     with CountResult and takes the conditions of that list, no more and no fewer: the same query parameters, or the
//     same request body. groupBy and groupLimit come on top, as pageSize, pageToken and sort do on the list
//   - an operation marked x-smc-rate-groups gives one rate and names the list that gives the same rate for each
//     group of one kind: the two ask for the same permission and take the same conditions, so that a rate split
//     by something is the rate of the same things
//   - domains/widgets.md lists every kind of widget the contract knows, once: the ones that show a count under
//     〈清單〉, the ones that show a rate under 〈比率的清單〉. Each row names its operation, conditions that
//     operation takes and breakdowns it can group by
// A contract without count operations and without widget kinds has nothing to keep.
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { createRequire } from "node:module";

const LIST = "domains/widgets.md";
const METHODS = ["get", "put", "post", "patch", "delete"];
const ON_COUNT = new Set(["groupBy", "groupLimit"]);
const ON_LIST = new Set(["pageSize", "pageToken", "sort"]);
const ON_GROUPS = new Set(["groupBy", "pageSize", "pageToken", "sort"]);
const ZONE_QUERY = ["withinZoneId", "zoneEnvironment", "zoneCloudProvider"];
const ZONE_BODY = ["withinZoneIds", "zoneEnvironments", "zoneCloudProviders"];
const CODE = /^[a-z][a-z0-9]*(-[a-z0-9]+)*$/;
const problems = [];
const say = (text) => problems.push(text);
const read = (path) => readFileSync(path, "utf8");
const bare = (cell) => cell.replace(/^`|`$/g, "");
const sorted = (value) =>
  Array.isArray(value) ? value.map(sorted) : value && typeof value === "object" ? Object.fromEntries(Object.keys(value).sort().map((k) => [k, sorted(value[k])])) : value;
const same = (a, b) => JSON.stringify(sorted(a)) === JSON.stringify(sorted(b));

const names = existsSync("contracts/openapi") ? readdirSync("contracts/openapi").filter((name) => name.endsWith(".yaml")).sort() : [];
if (names.length === 0) process.exit(0);
if (!process.env.SMC_YAML) {
  console.log("scripts/check-counts.mjs 要由 scripts/check.sh 執行：它會告訴這支程式 YAML 的解析器在哪裡（SMC_YAML）");
  process.exit(1);
}
const { parse } = createRequire(import.meta.url)(process.env.SMC_YAML);

// operationId of a count -> { path, conditions: Map(name -> schema), groupedBy: the operation that has groupBy, groups: [values] }
const counts = new Map();
const rates = new Map(); // operationId of a rate -> the same; the groups come from the list it names
let kinds = null; // { path, request: [codes], response: [codes], breakdowns: [codes], responseBreakdowns: [codes] }
for (const name of names) {
  const path = `contracts/openapi/${name}`;
  const doc = parse(read(path)) ?? {};
  const deref = (node) => {
    if (!node || typeof node.$ref !== "string") return node;
    const found = node.$ref.replace(/^#\//, "").split("/").reduce((at, key) => at?.[key], doc);
    if (found === undefined) say(`${path}：找不到 ${node.$ref}`);
    return found;
  };
  const operations = new Map();
  for (const [route, item] of Object.entries(doc.paths ?? {})) {
    for (const method of METHODS) if (item?.[method]?.operationId) operations.set(item[method].operationId, { route, method, ...item[method] });
  }
  const filters = (operation, extra) => {
    const found = new Map();
    for (const raw of operation.parameters ?? []) {
      const parameter = deref(raw);
      if (parameter?.in === "query" && !extra.has(parameter.name)) found.set(parameter.name, parameter);
    }
    return found;
  };
  const body = (operation) => operation.requestBody?.content?.["application/json"]?.schema;
  for (const [id, count] of operations) {
    const of = count["x-smc-count-of"];
    if (of === undefined) continue;
    const where = `${path}：${id}`;
    const list = operations.get(of);
    if (!list) {
      say(`${where} 的 x-smc-count-of 寫「${of}」，契約裡沒有這個操作`);
      continue;
    }
    if (!/^list[A-Z]/.test(of)) say(`${where} 的 x-smc-count-of 要指到一個清單（list 開頭的操作），不是「${of}」`);
    if (count["x-smc-permission"] !== list["x-smc-permission"]) say(`${where} 和清單 ${of} 的權限不一樣：數得到的人要和列得出來的人相同`);
    const mine = filters(count, ON_COUNT);
    const theirs = filters(list, ON_LIST);
    for (const [name, parameter] of theirs) {
      if (!mine.has(name)) say(`${where} 少了清單 ${of} 有的條件「${name}」`);
      else if (!same(parameter, mine.get(name))) say(`${where} 的條件「${name}」和清單 ${of} 寫的不一樣：兩邊引用同一個共用的參數`);
    }
    for (const name of mine.keys()) if (!theirs.has(name)) say(`${where} 多了清單 ${of} 沒有的條件「${name}」`);
    if (!same(body(count) ?? null, body(list) ?? null)) say(`${where} 和清單 ${of} 的請求 body 不一樣：兩邊引用同一個 schema`);
    const answer = count.responses?.["200"]?.content?.["application/json"]?.schema?.$ref;
    if (answer !== "#/components/schemas/CountResult") say(`${where} 的 200 要回 components.schemas.CountResult`);
    const conditions = new Map([...mine].map(([name, parameter]) => [name, deref(parameter.schema) ?? {}]));
    for (const [name, schema] of Object.entries(deref(body(count))?.properties ?? {})) conditions.set(name, deref(schema) ?? {});
    const groupBy = (count.parameters ?? []).map(deref).find((parameter) => parameter?.name === "groupBy");
    counts.set(id, { path, conditions, deref, groupedBy: id, groups: deref(groupBy?.schema)?.enum ?? [] });
  }
  for (const [id, rate] of operations) {
    const by = rate["x-smc-rate-groups"];
    if (by === undefined) continue;
    const where = `${path}：${id}`;
    const list = operations.get(by);
    if (!list) {
      say(`${where} 的 x-smc-rate-groups 寫「${by}」，契約裡沒有這個操作`);
      continue;
    }
    if (!/^list[A-Z]/.test(by)) say(`${where} 的 x-smc-rate-groups 要指到一個清單（list 開頭的操作），不是「${by}」`);
    if (rate["x-smc-permission"] !== list["x-smc-permission"]) say(`${where} 和 ${by} 的權限不一樣：看得到比率的人要和看得到各類比率的人相同`);
    const mine = filters(rate, new Set());
    const theirs = filters(list, ON_GROUPS);
    for (const [name, parameter] of mine) {
      if (!theirs.has(name)) say(`${where} 的條件「${name}」${by} 不收：分開看的時候少了這個條件`);
      else if (!same(parameter, theirs.get(name))) say(`${where} 的條件「${name}」和 ${by} 寫的不一樣：兩邊引用同一個共用的參數`);
    }
    for (const name of theirs.keys()) if (!mine.has(name)) say(`${where} 少了 ${by} 有的條件「${name}」`);
    const groupBy = (list.parameters ?? []).map(deref).find((parameter) => parameter?.name === "groupBy");
    if (!groupBy) say(`${where} 指到的 ${by} 沒有 groupBy`);
    const conditions = new Map([...mine].map(([name, parameter]) => [name, deref(parameter.schema) ?? {}]));
    rates.set(id, { path, conditions, deref, groupedBy: by, groups: deref(groupBy?.schema)?.enum ?? [] });
  }
  const schemas = doc.components?.schemas ?? {};
  if (schemas.WidgetKind) {
    kinds = {
      path,
      request: schemas.WidgetKind.enum ?? [],
      response: schemas.DashboardWidget?.properties?.kind?.["x-extensible-enum"] ?? [],
      breakdowns: schemas.WidgetBreakdown?.enum ?? [],
      responseBreakdowns: schemas.DashboardWidget?.properties?.breakdown?.["x-extensible-enum"] ?? [],
    };
    if (!same([...kinds.request].sort(), [...kinds.response].sort())) say(`${path}：WidgetKind 和 DashboardWidget 的 kind 列的代碼不一樣`);
    if (!same([...kinds.breakdowns].sort(), [...kinds.responseBreakdowns].sort())) say(`${path}：WidgetBreakdown 和 DashboardWidget 的 breakdown 列的代碼不一樣`);
  }
}

// The value of a condition as the table writes it, against the schema the count operation gives that condition
const fits = (value, schema, deref) => {
  const item = schema.type === "array" ? (deref(schema.items) ?? {}) : schema;
  if (item.type === "boolean") return value === "true" || value === "false";
  if (item.type === "integer") return /^-?\d+$/.test(value) && (item.minimum === undefined || Number(value) >= item.minimum) && (item.maximum === undefined || Number(value) <= item.maximum);
  if (Array.isArray(item.enum)) return item.enum.includes(value);
  return value.length > 0;
};

let rows = 0;
const listed = new Set();
const used = new Set();
// One table of domains/widgets.md: the rows under a heading, each naming an operation of the given kind
const table = (lines, heading, operationColumn, operations, mark, required) => {
  const start = lines.findIndex((line) => line.trim() === heading);
  const cellsOf = (line) => line.trim().replace(/^\|/, "").replace(/\|$/, "").split("|").map((cell) => cell.trim());
  let header = null;
  for (let index = start + 1; start >= 0 && index < lines.length; index++) {
    const line = lines[index];
    if (line.startsWith("## ")) break;
    if (!line.trim().startsWith("|")) {
      if (header) break;
      continue;
    }
    const cells = cellsOf(line);
    if (!header) {
      header = cells;
      for (const column of ["代碼", operationColumn, "條件", "可以分", "跟環境範圍", "存快照"]) if (!header.includes(column)) say(`${LIST}：〈${heading.slice(3)}〉的表要有「${column}」這一欄`);
      continue;
    }
    if (cells.every((cell) => /^:?-+:?$/.test(cell))) continue;
    const cell = (column) => cells[header.indexOf(column)] ?? "";
    const parts = (column) => cell(column).split("、").map((part) => bare(part.trim())).filter(Boolean);
    const code = bare(cell("代碼"));
    const where = `${LIST}:${index + 1}：小工具「${code}」`;
    rows += 1;
    if (!CODE.test(code)) say(`${where}的代碼要用小寫英文，單字之間用連字號`);
    if (listed.has(code)) say(`${where}重複`);
    listed.add(code);
    if (!kinds.request.includes(code)) say(`${where}不在契約的 WidgetKind 裡`);
    const name = bare(cell(operationColumn));
    const operation = operations.get(name);
    if (!operation) {
      say(`${where}的${operationColumn}「${name}」不是契約裡標著 ${mark} 的操作`);
      continue;
    }
    for (const condition of parts("條件")) {
      const [key, value, ...rest] = condition.split("=");
      if (!key || value === undefined || rest.length > 0) say(`${where}的條件「${condition}」要寫成 名稱=值`);
      else if (!operation.conditions.has(key)) say(`${where}的條件「${key}」不是 ${name} 收的條件`);
      else if (!fits(value, operation.conditions.get(key), operation.deref)) say(`${where}的條件「${condition}」的值不合契約寫的型別或範圍`);
    }
    for (const breakdown of parts("可以分")) {
      used.add(breakdown);
      if (!operation.groups.includes(breakdown)) say(`${where}的分類「${breakdown}」不是 ${operation.groupedBy} 的 groupBy 分得出來的`);
      if (!kinds.breakdowns.includes(breakdown)) say(`${where}的分類「${breakdown}」不在契約的 WidgetBreakdown 裡`);
    }
    for (const column of ["跟環境範圍", "存快照"]) if (!["是", "否"].includes(cell(column))) say(`${where}的「${column}」要寫「是」或「否」`);
    if (cell("跟環境範圍") === "是" && !ZONE_QUERY.every((key) => operation.conditions.has(key)) && !ZONE_BODY.every((key) => operation.conditions.has(key))) {
      say(`${where}寫著跟環境範圍，但是 ${name} 不收依區域縮小的三個條件（API-39）`);
    }
  }
  if (required && (start < 0 || !header)) say(`${LIST}：找不到〈${heading.slice(3)}〉那張表`);
  return header !== null;
};
if (kinds && !existsSync(LIST)) say(`${kinds.path} 有小工具的種類（WidgetKind），但是沒有 ${LIST}`);
if (kinds && existsSync(LIST)) {
  const lines = read(LIST).split("\n");
  const found = table(lines, "## 清單", "筆數操作", counts, "x-smc-count-of", true);
  table(lines, "## 比率的清單", "比率操作", rates, "x-smc-rate-groups", false);
  for (const code of kinds.request) if (!listed.has(code)) say(`${kinds.path}：小工具「${code}」不在 ${LIST}`);
  for (const breakdown of kinds.breakdowns) if (found && !used.has(breakdown)) say(`${kinds.path}：WidgetBreakdown 的「${breakdown}」沒有任何小工具用到`);
}

if (problems.length > 0) {
  for (const problem of problems) console.log(problem);
  console.log(`總覽的數字要點得進同一批東西：筆數操作照它的清單寫，比率操作和分開看的那一個收一樣的條件，小工具只在 ${LIST} 管`);
  process.exit(1);
}
if (counts.size > 0 || rates.size > 0 || kinds) {
  const rated = rates.size > 0 ? `；${rates.size} 個比率操作和分開看的那一個收的條件一樣` : "";
  console.log(`✓ ${counts.size} 個筆數操作收的條件和它的清單一樣${rated}${kinds ? `；${rows} 種小工具都在清單裡，條件和分類契約都收` : ""}`);
}
