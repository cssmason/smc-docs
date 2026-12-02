#!/usr/bin/env node
// Builds one self-contained HTML page from the roadmap, the architecture overview, the feature list, the modules and
// the component pages of this repo, and checks that those files agree with each other. Run from the root of smc-docs:
//   node scripts/book.mjs --check      only the checks; exit 1 when one fails (scripts/check.sh runs this)
//   node scripts/book.mjs [--out F]    the checks, then the page (default build/smc-book.html)
//   node scripts/book.mjs --artifact   the same page with the part that only works inside a Claude artifact
//   node scripts/book.mjs --records D  also the records of the project kept outside this repo, when folder D has
//                                      them: context/decisions.md, context/open-questions.md, PROGRESS.md,
//                                      TUNING-LOG.md and other context/*.md (decisions, open questions, progress)
// The page is also where a discussion is written down: every item takes a conclusion, the conclusions leave the
// browser as a file of discussions/, and the next build shows them where they belong.
// Node.js only, no packages: the page has to build on a machine that reaches no registry, and it loads nothing from
// outside when it is opened.
import { readFileSync, writeFileSync, mkdirSync, existsSync, readdirSync, statSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { dirname, join } from "node:path";

const FEATURES = "product/features.md";
const ROADMAP = "product/roadmap.md";
const MODULES = "domains/modules.md";
const MODULES_README = "domains/README.md";
const ARCHITECTURE = "docs/architecture.md";
const PAGE_RULES = "domains/component-page.md";
const ADR_DIR = "docs/adr";
const TOKENS = "design/tokens.json";
const ASVS = "security/asvs-l3.md";
const RULE_HOMES = {
  SEC: "security/baseline.md",
  AUTHZ: "security/authorization.md",
  LOG: "security/audit-and-logging.md",
  API: "contracts/conventions.md",
  DC: "docs/data-design.md",
};
const AREAS = ["AST", "EXP", "SCR", "GRC", "NET", "EXC", "REM", "RPT", "PLT", "AWR", "EWL", "IAM", "TPR", "AUD", "GOV", "NTF"];
const PHASES = ["MVP", "P2", "P3"];
const PAGE_SECTIONS = [
  "誰用、用它決定什麼", "看得到和做得到的事", "資料模型", "資料來源", "需要與提供", "權限與資料範圍",
  "用詞", "已經定的事", "要決定的事", "不做的事", "決定紀錄",
];
const PAGE_STATES = ["草稿", "討論中", "可以轉規格", "已轉規格"];
const BLOCKS = ["規格", "開發", "之後"];
const DISCUSSIONS = "discussions";
const VERDICTS = ["同意", "要改", "不做", "延後", "還要再問", "記下"];
const ADD_KINDS = ["資料來源", "功能", "題目", "其他"];
const ADD_ANYWHERE = "全部";
const ARTIFACT = process.argv.includes("--artifact");
const RECORDS = process.argv.includes("--records") ? process.argv[process.argv.indexOf("--records") + 1] ?? "" : "";
// The files of this repo that the page shows whole, besides the ones that have a section of their own
const LIBRARY = ["AGENTS.md", "README.md", "GLOSSARY.md", "product", "docs", "domains", "contracts", "security", "design", "specs", "discussions", "scripts/harness"];

const problems = [];
const say = (text) => problems.push(text);
const read = (path) => readFileSync(path, "utf8");

// ---------------------------------------------------------------------------------------------------------------
// Markdown: the subset these files use. A construct outside it is a problem, not a guess
// ---------------------------------------------------------------------------------------------------------------

function splitRow(line) {
  const cells = [];
  let cell = "";
  let inCode = false;
  const body = line.trim().replace(/^\|/, "").replace(/\|$/, "");
  for (let i = 0; i < body.length; i++) {
    const ch = body[i];
    if (ch === "`") inCode = !inCode;
    if (ch === "\\" && body[i + 1] === "|") {
      cell += "|";
      i++;
    } else if (ch === "|" && !inCode) {
      cells.push(cell.trim());
      cell = "";
    } else {
      cell += ch;
    }
  }
  cells.push(cell.trim());
  return cells;
}

function parseList(lines) {
  const items = [];
  const stack = [{ indent: -1, children: items }];
  for (const line of lines) {
    const m = /^(\s*)([-*]|\d+\.)\s+(.*)$/.exec(line);
    if (!m) {
      const last = stack[stack.length - 1];
      if (last.item) last.item.text += " " + line.trim();
      continue;
    }
    const node = { ordered: /\d/.test(m[2]), text: m[3], children: [] };
    while (stack.length > 1 && stack[stack.length - 1].indent >= m[1].length) stack.pop();
    stack[stack.length - 1].children.push(node);
    stack.push({ indent: m[1].length, children: node.children, item: node });
  }
  return items;
}

// With no file name, what is outside the subset is skipped without a word: that is for files this script only quotes
function parseBlocks(text, file) {
  const say = file ? (t) => problems.push(t) : () => {};
  const lines = text.split("\n");
  const blocks = [];
  let i = 0;
  while (i < lines.length) {
    const line = lines[i];
    if (!line.trim()) {
      i++;
    } else if (/^```/.test(line)) {
      const info = line.slice(3).trim();
      const body = [];
      i++;
      while (i < lines.length && !/^```/.test(lines[i])) body.push(lines[i++]);
      if (i >= lines.length) say(`${file}：有一個沒有結束的程式碼區塊`);
      i++;
      blocks.push({ type: "code", info, text: body.join("\n") });
    } else if (/^#{1,6} /.test(line)) {
      const m = /^(#{1,6}) (.*)$/.exec(line);
      blocks.push({ type: "heading", level: m[1].length, text: m[2].trim() });
      i++;
    } else if (/^\|/.test(line)) {
      const rows = [];
      while (i < lines.length && /^\|/.test(lines[i])) rows.push(splitRow(lines[i++]));
      if (rows.length < 2 || !rows[1].every((c) => /^:?-+:?$/.test(c))) {
        say(`${file}：「${rows[0].join(" | ").slice(0, 30)}…」這張表少了表頭下面的分隔線`);
        // a file that is only quoted loses nothing: rows that follow an interrupted table go on under its header
        const before = [...blocks].reverse().find((b) => b.type === "table");
        if (!file && before && rows.every((r) => r.length === before.headers.length)) blocks.push({ type: "table", headers: before.headers, rows: rows.map((r) => Object.fromEntries(before.headers.map((h, k) => [h, r[k] ?? ""]))) });
        else if (!file) blocks.push({ type: "para", text: rows.map((r) => r.join(" ｜ ")).join("；") });
        continue;
      }
      const headers = rows[0];
      const body = rows.slice(2);
      for (const r of body) {
        if (r.length !== headers.length) say(`${file}：表「${headers.join("、")}」有一列是 ${r.length} 欄，表頭是 ${headers.length} 欄：${r[0]}`);
      }
      blocks.push({ type: "table", headers, rows: body.map((r) => Object.fromEntries(headers.map((h, k) => [h, r[k] ?? ""]))) });
    } else if (/^\s*([-*]|\d+\.)\s+/.test(line)) {
      const body = [];
      while (i < lines.length && lines[i].trim() && (/^\s*([-*]|\d+\.)\s+/.test(lines[i]) || /^\s+/.test(lines[i]))) body.push(lines[i++]);
      blocks.push({ type: "list", items: parseList(body) });
    } else {
      const body = [];
      while (i < lines.length && lines[i].trim() && !/^(```|#{1,6} |\||\s*([-*]|\d+\.)\s+)/.test(lines[i])) body.push(lines[i++].trim());
      blocks.push({ type: "para", text: body.reduce((all, l) => all + (/[\x21-\x7e]$/.test(all) && /^[\x21-\x7e]/.test(l) ? " " : "") + l, "") });
    }
  }
  return blocks;
}

// The blocks under each heading of one level, by the heading's text; "" holds what comes before the first one
function sectionsAt(blocks, level) {
  const sections = new Map([["", []]]);
  let current = "";
  for (const b of blocks) {
    if (b.type === "heading" && b.level === level) {
      current = b.text;
      sections.set(current, []);
    } else if (!(b.type === "heading" && b.level < level)) {
      sections.get(current).push(b);
    }
  }
  return sections;
}
const firstTable = (blocks) => (blocks ?? []).find((b) => b.type === "table");

function tableOf(sections, title, file, headers) {
  const table = firstTable(sections.get(title));
  if (!table) {
    say(`${file}：找不到〈${title}〉的表`);
    return { headers, rows: [] };
  }
  const missing = headers.filter((h) => !table.headers.includes(h));
  if (missing.length) say(`${file}：〈${title}〉的表少了欄位：${missing.join("、")}`);
  return table;
}

// ---------------------------------------------------------------------------------------------------------------
// Reading the files
// ---------------------------------------------------------------------------------------------------------------

const FEATURE_ID = new RegExp(`\\b(?:${AREAS.join("|")})-\\d{2}\\b`, "g");
const idsIn = (text, re) => [...String(text).matchAll(re)].map((m) => m[0]);
const featureIdsIn = (text) => idsIn(text, FEATURE_ID);

function readFeatures() {
  const blocks = parseBlocks(read(FEATURES), FEATURES);
  const features = new Map();
  const areaNames = new Map();
  for (const [title, body] of sectionsAt(blocks, 2)) {
    if (!title) continue;
    const m = /^([A-Z]{3}) (.+)$/.exec(title);
    if (!m || !AREAS.includes(m[1])) {
      say(`${FEATURES}：「${title}」不是功能領域的標題（要寫成「AST 資產與情境」）`);
      continue;
    }
    areaNames.set(m[1], m[2]);
    const table = firstTable(body);
    if (!table) {
      say(`${FEATURES}：〈${title}〉沒有表`);
      continue;
    }
    for (const row of table.rows) {
      const id = row["編號"];
      if (!new RegExp(`^${m[1]}-\\d{2}$`).test(id)) say(`${FEATURES}：〈${title}〉裡的編號「${id}」不是 ${m[1]}-兩位數`);
      if (features.has(id)) say(`${FEATURES}：編號重複：${id}`);
      const module = (row["模組"] ?? "").replace(/`/g, "");
      if (!PHASES.includes(row["分期"])) say(`${FEATURES}：${id} 的分期「${row["分期"]}」不是 ${PHASES.join("、")}`);
      const reuse = (row["沿用"] ?? "").split(/[、,]/).map((s) => s.trim()).filter(Boolean);
      features.set(id, { id, area: m[1], name: row["功能"], sub: row["子功能"], module, phase: row["分期"], reuse, note: row["備註"] ?? "" });
    }
  }
  for (const a of AREAS) if (!areaNames.has(a)) say(`${FEATURES}：少了功能領域 ${a}`);
  return { features, areaNames, intro: sectionsAt(blocks, 2).get("") };
}

function readModules() {
  const blocks = parseBlocks(read(MODULES), MODULES);
  const sections = sectionsAt(blocks, 2);
  const table = tableOf(sections, "模組", MODULES, ["模組", "負責", "功能領域", "現況", "需要", "備註"]);
  const modules = new Map();
  for (const row of table.rows) {
    const name = row["模組"].replace(/`/g, "");
    if (!/^[a-z]+$/.test(name)) say(`${MODULES}：模組名稱「${name}」要是一個小寫英文單字`);
    if (modules.has(name)) say(`${MODULES}：模組重複：${name}`);
    if (!["有骨架", "契約先用", "只定名"].includes(row["現況"])) say(`${MODULES}：${name} 的現況「${row["現況"]}」不是「有骨架」、「契約先用」或「只定名」`);
    const needs = (row["需要"] ?? "").split(/[、,]/).map((s) => s.trim()).filter(Boolean).map((s) => {
      const m = /^([a-z]+|全部)(（已定）)?$/.exec(s);
      if (!m) say(`${MODULES}：${name} 的「需要」看不懂：${s}`);
      return { name: m ? m[1] : s, decided: Boolean(m && m[2]) };
    });
    const areas = (row["功能領域"] ?? "").split(/[、,]/).map((s) => s.trim()).filter(Boolean);
    modules.set(name, { name, duty: row["負責"], areas, state: row["現況"], needs, note: row["備註"] ?? "" });
  }
  return { modules, intro: sections.get(""), usage: sections.get("這張表怎麼用") ?? [] };
}

function readRoadmap() {
  const blocks = parseBlocks(read(ROADMAP), ROADMAP);
  const sections = sectionsAt(blocks, 2);
  const stages = tableOf(sections, "階段", ROADMAP, ["階段", "內容", "模組", "功能數", "出場條件", "依據"]).rows.map((r) => ({
    id: r["階段"], name: r["內容"], modules: r["模組"].split(/[、,]/).map((s) => s.trim()).filter(Boolean),
    count: Number(r["功能數"]), exit: r["出場條件"], basis: r["依據"],
  }));
  const milestones = tableOf(sections, "里程碑", ROADMAP, ["編號", "名稱", "階段", "做完看得到什麼", "出場條件", "功能", "依據"]).rows.map((r) => ({
    id: r["編號"], name: r["名稱"], stage: r["階段"], outcome: r["做完看得到什麼"], exit: r["出場條件"], features: featureIdsIn(r["功能"]), basis: r["依據"],
  }));
  const components = tableOf(sections, "元件", ROADMAP, ["元件", "代碼", "模組", "里程碑", "功能", "元件頁"]).rows.map((r) => ({
    name: r["元件"], code: r["代碼"], module: r["模組"], milestone: r["里程碑"], featuresText: r["功能"], features: featureIdsIn(r["功能"]),
    page: (r["元件頁"] ?? "").replace(/`/g, ""),
  }));
  const bases = tableOf(sections, "地基", ROADMAP, ["編號", "項目", "誰在等", "現況", "還沒定的"]).rows.map((r) => ({
    id: r["編號"], name: r["項目"], waiting: r["誰在等"], state: r["現況"], open: r["還沒定的"],
  }));
  const prereqs = tableOf(sections, "功能的前置", ROADMAP, ["功能", "要先有", "理由", "依據"]).rows.map((r) => ({
    feature: r["功能"], needs: [...featureIdsIn(r["要先有"]), ...idsIn(r["要先有"], /\bBASE-\d{2}\b/g)], needsText: r["要先有"], why: r["理由"], basis: r["依據"],
  }));
  const issues = tableOf(sections, "排順序時發現的問題", ROADMAP, ["編號", "問題", "涉及", "可以怎麼辦", "建議", "狀態"]).rows.map((r) => ({
    id: r["編號"], title: r["問題"], about: r["涉及"], options: r["可以怎麼辦"], advice: r["建議"], state: r["狀態"],
  }));
  return { sections, stages, milestones, components, bases, prereqs, issues };
}

function readArchitecture() {
  const blocks = parseBlocks(read(ARCHITECTURE), ARCHITECTURE);
  const sections = sectionsAt(blocks, 2);
  return {
    sections,
    layers: tableOf(sections, "分層", ARCHITECTURE, ["層", "元件", "做什麼", "用什麼做", "狀態", "依據"]).rows,
    boundaries: tableOf(sections, "邊界", ARCHITECTURE, ["邊界", "通過的東西", "擋下什麼", "依據"]).rows,
    flow: tableOf(sections, "一筆外部資料走的路", ARCHITECTURE, ["步驟", "發生什麼", "留下什麼", "依據"]).rows,
    security: tableOf(sections, "安全的幾層", ARCHITECTURE, ["層", "做什麼", "現況", "依據"]).rows,
    selection: tableOf(sections, "選型", ARCHITECTURE, ["題目", "選了什麼", "沒選的", "為什麼", "驗證到哪裡", "什麼時候重新看", "狀態", "依據"]).rows,
  };
}

function readAdrs() {
  return readdirSync(ADR_DIR).filter((f) => /^\d{4}-.*\.md$/.test(f)).sort().map((f) => {
    const blocks = parseBlocks(read(join(ADR_DIR, f)));
    const title = blocks.find((b) => b.type === "heading" && b.level === 1)?.text ?? f;
    return { number: f.slice(0, 4), file: join(ADR_DIR, f), title, blocks: blocks.filter((b) => !(b.type === "heading" && b.level === 1)) };
  });
}

function readRules() {
  const rules = new Map();
  for (const [prefix, file] of Object.entries(RULE_HOMES)) {
    if (!existsSync(file)) continue;
    for (const line of read(file).split("\n")) {
      const m = new RegExp(`^\\| (${prefix}-\\d{1,3}) \\| (.*)$`).exec(line);
      if (m) rules.set(m[1], { id: m[1], file, text: splitRow("|" + m[2])[0] });
      const prose = new RegExp(`^(${prefix}-\\d{1,3})：(.+)$`).exec(line); // a rule written as a sentence above its table
      if (prose) rules.set(prose[1], { id: prose[1], file, text: prose[2] });
    }
  }
  return rules;
}

function readPages() {
  const pages = [];
  for (const dir of readdirSync("domains")) {
    const path = join("domains", dir);
    if (!statSync(path).isDirectory()) continue;
    // events.md is the list of a module's events (domains/README.md), not the page of a component
    for (const f of readdirSync(path).filter((n) => n.endsWith(".md") && n !== "events.md").sort()) pages.push(readPage(join(path, f)));
  }
  return pages;
}

function readPage(file) {
  const blocks = parseBlocks(read(file), file);
  const title = blocks.find((b) => b.type === "heading" && b.level === 1)?.text ?? file;
  const sections = sectionsAt(blocks, 2);
  const head = Object.fromEntries((firstTable(sections.get("")) ?? { rows: [] }).rows.map((r) => [r["項目"], r["內容"]]));
  for (const key of ["代碼", "模組", "里程碑", "涵蓋的功能", "狀態", "規格"]) if (!(key in head)) say(`${file}：開頭的表少了「${key}」`);
  const titles = [...sections.keys()].filter(Boolean);
  if (titles.join("|") !== PAGE_SECTIONS.join("|")) say(`${file}：章節要照 ${PAGE_RULES} 的順序，一個都不能少：${PAGE_SECTIONS.join("、")}`);
  const code = head["代碼"] ?? "";
  const capabilities = (firstTable(sections.get("看得到和做得到的事")) ?? { rows: [] }).rows.map((r) => ({
    id: r["編號"], text: r["事情"], who: r["誰"], features: featureIdsIn(r["功能"]), milestone: r["里程碑"],
  }));
  const questions = [];
  for (const [heading, body] of sectionsAt(sections.get("要決定的事") ?? [], 3)) {
    if (!heading) continue;
    const m = /^([A-Z]{3,8}-Q\d{2}) (.+)$/.exec(heading);
    if (!m) {
      say(`${file}：〈要決定的事〉的小節「${heading}」要寫成「${code}-Q01 題目」`);
      continue;
    }
    const fields = {};
    const list = body.find((b) => b.type === "list");
    for (const item of list?.items ?? []) {
      const f = /^(找誰|擋住|來源|選項|建議|決定)：(.*)$/.exec(item.text);
      if (!f) {
        say(`${file}：${m[1]} 有一行不是「找誰／擋住／來源／選項／建議／決定」開頭：${item.text.slice(0, 20)}`);
        continue;
      }
      fields[f[1]] = { text: f[2].trim(), children: item.children };
    }
    for (const key of ["找誰", "擋住", "來源", "選項", "建議", "決定"]) if (!(key in fields)) say(`${file}：${m[1]} 少了「${key}」`);
    const blocksWhat = fields["擋住"]?.text ?? "";
    if (!BLOCKS.some((b) => blocksWhat.startsWith(b))) say(`${file}：${m[1]} 的「擋住」要是 ${BLOCKS.join("、")} 其中一種`);
    questions.push({
      id: m[1], title: m[2], page: code,
      audience: (fields["找誰"]?.text ?? "").split(/[、,]/).map((s) => s.trim()).filter(Boolean),
      blocks: blocksWhat, source: fields["來源"]?.text ?? "",
      options: (fields["選項"]?.children ?? []).map((c) => c.text),
      advice: fields["建議"]?.text ?? "", decision: fields["決定"]?.text ?? "",
    });
  }
  const decisions = (firstTable(sections.get("決定紀錄")) ?? { rows: [] }).rows.map((r) => ({
    id: r["編號"], date: r["日期"], question: r["題目"], decision: r["決定"], by: r["誰決定"], rejected: r["沒選的"],
  }));
  const sourceTable = firstTable(sections.get("資料來源")) ?? { headers: [], rows: [] };
  const sources = sourceTable.rows.map((r) => ({ id: r["編號"] ?? "", what: r["資料"] ?? "", row: r }));
  const entities = [...sectionsAt(sections.get("資料模型") ?? [], 3).keys()].map((t) => (/`([^`]+)`/.exec(t) ?? [])[1]).filter(Boolean);
  return {
    file, title, head, code, sections, capabilities, questions, decisions, sources, sourceHeaders: sourceTable.headers, entities,
    lead: (sections.get("") ?? []).filter((b) => b.type !== "table"),
  };
}

// The records of the project that live outside this repo. They are quoted, not checked: a line this script cannot
// read is shown as it is
function readRecords() {
  const none = { dir: "", decisions: null, questions: [], progress: null, tuning: null, others: [] };
  if (!RECORDS) return none;
  if (!existsSync(RECORDS) || !statSync(RECORDS).isDirectory()) {
    say(`--records：找不到資料夾 ${RECORDS}`);
    return none;
  }
  const doc = (rel) => (existsSync(join(RECORDS, rel)) ? { file: rel, blocks: parseBlocks(read(join(RECORDS, rel))) } : null);
  const tables = (d) => (d ? d.blocks.filter((b) => b.type === "table") : []);
  const open = doc("context/open-questions.md");
  const questions = tables(open).flatMap((t) => t.rows).filter((r) => /^O-\d+$/.test(r["ID"] ?? "")).map((r) => ({ id: r["ID"], title: r["問題"] ?? "", when: r["何時要答"] ?? "", blocks: r["擋住什麼"] ?? "", advice: r["已有的建議"] ?? "" }));
  const context = join(RECORDS, "context");
  const others = (existsSync(context) ? readdirSync(context) : []).filter((n) => n.endsWith(".md") && !["decisions.md", "open-questions.md"].includes(n)).sort().map((n) => doc(join("context", n)));
  return { dir: RECORDS, decisions: doc("context/decisions.md"), open, questions, progress: doc("PROGRESS.md"), tuning: doc("TUNING-LOG.md"), others };
}

// Every Markdown file of this repo that no section of the page shows whole yet
function libraryFiles() {
  const shown = new Set([FEATURES, ROADMAP, MODULES, ARCHITECTURE, ...pages.map((p) => p.file), ...discussions.map((d) => d.file)]);
  const files = [];
  const walk = (path) => {
    if (!existsSync(path)) return;
    if (statSync(path).isDirectory()) {
      if (path === ADR_DIR) return;
      for (const n of readdirSync(path).sort()) walk(join(path, n));
    } else if (path.endsWith(".md") && !shown.has(path) && !/(^|\/)CLAUDE\.md$/.test(path)) {
      files.push(path);
    }
  };
  LIBRARY.forEach(walk);
  return files;
}

// The records of discussions: what was concluded about which item, with whom and when, and where it went afterwards
function readDiscussions() {
  if (!existsSync(DISCUSSIONS)) return [];
  const cell = (text) => String(text ?? "").replace(/<br\s*\/?>/g, "\n").trim();
  return readdirSync(DISCUSSIONS).filter((n) => n.endsWith(".md") && n !== "README.md").sort().map((name) => {
    const file = join(DISCUSSIONS, name);
    const blocks = parseBlocks(read(file), file);
    const sections = sectionsAt(blocks, 2);
    const row = (r, n, first) => ({ n: n + 1, ...first, text: cell(r["內容"]), who: (r["和誰談"] ?? "").trim(), date: (r["日期"] ?? "").trim(), done: cell(r["處理"]) });
    const notes = (firstTable(sections.get("結論")) ?? { rows: [] }).rows.map((r, n) => row(r, n, { target: (r["項目"] ?? "").replace(/`/g, "").trim(), verdict: (r["結論"] ?? "").trim() }));
    const added = (firstTable(sections.get("新增的項目")) ?? { rows: [] }).rows.map((r, n) => row(r, n, { owner: (r["元件"] ?? "").replace(/`/g, "").trim(), kind: (r["種類"] ?? "").trim() }));
    return { file, name: name.replace(/\.md$/, ""), title: blocks.find((b) => b.type === "heading" && b.level === 1)?.text ?? name, notes, added };
  });
}

function readTokens() {
  const tokens = JSON.parse(read(TOKENS));
  const themed = { light: {}, dark: {} };
  const plain = {};
  const byName = new Map(tokens.color.tokens.map((t) => [t.name, t.value]));
  const resolve = (value, theme) => {
    if (typeof value === "string") {
      const ref = /^\{(.+)\}$/.exec(value);
      return ref ? resolve(byName.get(ref[1]), theme) : value;
    }
    return value?.[theme];
  };
  for (const t of tokens.color.tokens) for (const theme of ["light", "dark"]) themed[theme][t.name] = resolve(t.value, theme);
  for (const t of tokens.shadow.tokens) for (const theme of ["light", "dark"]) themed[theme][t.name] = typeof t.value === "string" ? t.value : t.value[theme];
  for (const group of ["spacing", "radius"]) for (const t of tokens[group].tokens) plain[t.name] = t.value;
  return { themed, plain, sans: tokens.type.families.sans, mono: tokens.type.families.mono };
}

// The six groups under 〈總覽〉 of the ASVS matrix: | 分類 | 包含的現況 | 條數 |
function readAsvsSummary() {
  if (!existsSync(ASVS)) return [];
  const lines = read(ASVS).split("\n");
  const start = lines.findIndex((l) => /^\| 分類 \| 包含的現況 \| 條數 \|/.test(l));
  const rows = [];
  for (let i = start + 2; start >= 0 && i < lines.length && lines[i].startsWith("|"); i++) {
    const [name, states, count] = splitRow(lines[i]);
    rows.push({ name, states, count: Number(count) });
  }
  return rows;
}

function git(...args) {
  try {
    return execFileSync("git", args, { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }).trim();
  } catch {
    return "";
  }
}

// ---------------------------------------------------------------------------------------------------------------
// The checks
// ---------------------------------------------------------------------------------------------------------------

const { features, areaNames, intro: featuresIntro } = readFeatures();
const { modules, intro: modulesIntro, usage: modulesUsage } = readModules();
const roadmap = readRoadmap();
const architecture = readArchitecture();
const adrs = readAdrs();
const rules = readRules();
const pages = readPages();
const discussions = readDiscussions();
const records = readRecords();
const recordQuestions = new Map(records.questions.map((q) => [q.id, q])); // the open questions of the project records
const library = libraryFiles();

const stageOf = new Map(roadmap.stages.map((s) => [s.id, s]));
const milestoneOf = new Map(roadmap.milestones.map((m) => [m.id, m]));
const milestoneOrder = new Map(roadmap.milestones.map((m, i) => [m.id, i]));
const baseOf = new Map(roadmap.bases.map((b) => [b.id, b]));
const issueOf = new Map(roadmap.issues.map((x) => [x.id, x]));
const componentOf = new Map(roadmap.components.map((c) => [c.code, c]));
const pageOf = new Map(pages.map((p) => [p.code, p]));
const featureMilestone = new Map();
const phaseOfStage = (stage) => (stage.startsWith("MVP") ? "MVP" : stage);

function checkFeaturesAndModules() {
  for (const f of features.values()) {
    if (!modules.has(f.module)) say(`${FEATURES}：${f.id} 的模組「${f.module}」不在 ${MODULES}`);
    for (const r of f.reuse) {
      if (AREAS.includes(r)) {
        const earliest = Math.min(...[...features.values()].filter((g) => g.area === r).map((g) => PHASES.indexOf(g.phase)));
        if (earliest > PHASES.indexOf(f.phase)) say(`${FEATURES}：${f.id}（${f.phase}）沿用 ${r}，可是 ${r} 最早的功能排在更後面`);
      } else if (!features.has(r)) {
        say(`${FEATURES}：${f.id} 沿用的「${r}」不是功能編號，也不是功能領域`);
      } else if (PHASES.indexOf(features.get(r).phase) > PHASES.indexOf(f.phase)) {
        say(`${FEATURES}：${f.id}（${f.phase}）沿用 ${r}，可是 ${r} 排在 ${features.get(r).phase}`);
      }
    }
  }
  for (const m of modules.values()) {
    for (const n of m.needs) if (n.name !== "全部" && !modules.has(n.name)) say(`${MODULES}：${m.name} 需要的「${n.name}」不是模組`);
    const used = [...new Set([...features.values()].filter((f) => f.module === m.name).map((f) => f.area))].sort();
    if (used.join("、") !== [...m.areas].sort().join("、")) say(`${MODULES}：${m.name} 的功能領域寫「${m.areas.join("、")}」，功能清單裡它的功能來自「${used.join("、")}」`);
  }
  // A module comes after the modules it needs: a circle has no first one
  const state = new Map();
  const visit = (name, trail) => {
    if (state.get(name) === "done") return;
    if (state.get(name) === "open") {
      say(`${MODULES}：模組的相依繞了一圈：${[...trail.slice(trail.indexOf(name)), name].join(" → ")}`);
      return;
    }
    state.set(name, "open");
    for (const n of modules.get(name)?.needs ?? []) if (n.name !== "全部" && modules.has(n.name)) visit(n.name, [...trail, name]);
    state.set(name, "done");
  };
  for (const name of modules.keys()) visit(name, []);
  // The modules a contract may use as a tag: the ones that have a skeleton, and the ones a contract uses ahead of it
  const listed = [...read(MODULES_README).matchAll(/^\| `([a-z-]+)`/gm)].map((m) => m[1]).sort();
  const built = [...modules.values()].filter((m) => m.state === "有骨架" || m.state === "契約先用").map((m) => m.name).sort();
  if (listed.join(" ") !== built.join(" ")) say(`${MODULES} 寫「有骨架」或「契約先用」的模組 [${built.join(" ")}] 和 ${MODULES_README} 的表 [${listed.join(" ")}] 不一樣`);
}

function checkRoadmap() {
  const seen = new Set();
  for (const m of roadmap.milestones) {
    if (seen.has(m.id)) say(`${ROADMAP}：里程碑編號重複：${m.id}`);
    seen.add(m.id);
    if (!/^(MVP|P2|P3)-\d{1,2}$/.test(m.id)) say(`${ROADMAP}：里程碑編號「${m.id}」要寫成 MVP-1、P2-1、P3-1`);
    const stage = stageOf.get(m.stage);
    if (!stage) {
      say(`${ROADMAP}：${m.id} 的階段「${m.stage}」不在〈階段〉的表`);
      continue;
    }
    for (const id of m.features) {
      const f = features.get(id);
      if (!f) {
        say(`${ROADMAP}：${m.id} 列的 ${id} 不在功能清單`);
        continue;
      }
      if (featureMilestone.has(id)) say(`${ROADMAP}：${id} 同時排在 ${featureMilestone.get(id)} 和 ${m.id}`);
      featureMilestone.set(id, m.id);
      if (f.phase !== phaseOfStage(m.stage)) say(`${ROADMAP}：${id} 的分期是 ${f.phase}，卻排在 ${m.id}（${m.stage}）`);
      if (stage.modules.length && !stage.modules.includes(f.module)) say(`${ROADMAP}：${id} 屬於 ${f.module}，${m.stage} 只有 ${stage.modules.join("、")}`);
    }
  }
  for (const f of features.values()) if (!featureMilestone.has(f.id)) say(`${ROADMAP}：${f.id} ${f.name} 沒有排進任何里程碑`);
  for (const s of roadmap.stages) {
    const count = [...featureMilestone].filter(([, ms]) => milestoneOf.get(ms)?.stage === s.id).length;
    if (count !== s.count) say(`${ROADMAP}：〈階段〉寫 ${s.id} 有 ${s.count} 個功能，里程碑裡排了 ${count} 個`);
  }
  const covered = new Map();
  const codes = new Set();
  for (const c of roadmap.components) {
    if (!/^[A-Z]{3,8}$/.test(c.code)) say(`${ROADMAP}：元件的代碼「${c.code}」要是 3 到 8 個大寫英文字母`);
    if (codes.has(c.code)) say(`${ROADMAP}：元件的代碼重複：${c.code}`);
    codes.add(c.code);
    if (!modules.has(c.module)) say(`${ROADMAP}：元件「${c.name}」的模組「${c.module}」不在 ${MODULES}`);
    if (!milestoneOf.has(c.milestone)) say(`${ROADMAP}：元件「${c.name}」的里程碑「${c.milestone}」不存在`);
    for (const id of c.features) {
      const f = features.get(id);
      if (!f) {
        say(`${ROADMAP}：元件「${c.name}」列的 ${id} 不在功能清單`);
        continue;
      }
      if (f.module !== c.module) say(`${ROADMAP}：元件「${c.name}」在 ${c.module}，${id} 卻屬於 ${f.module}`);
      if (featureMilestone.get(id) !== c.milestone) say(`${ROADMAP}：元件「${c.name}」排在 ${c.milestone}，${id} 卻排在 ${featureMilestone.get(id)}`);
      covered.set(id, [...(covered.get(id) ?? []), c]);
    }
    if (c.page && !existsSync(c.page)) say(`${ROADMAP}：元件「${c.name}」的元件頁 ${c.page} 不存在`);
  }
  for (const f of features.values()) {
    if (f.phase !== "MVP") continue;
    const owners = covered.get(f.id) ?? [];
    if (!owners.length) say(`${ROADMAP}：MVP 的 ${f.id} ${f.name} 不屬於任何元件`);
    if (owners.length > 1) for (const c of owners) if (!c.featuresText.includes(`${f.id}（`)) say(`${ROADMAP}：${f.id} 分屬 ${owners.length} 個元件，「${c.name}」要在括號裡寫它拿哪一半`);
  }
  const ids = new Set();
  for (const b of roadmap.bases) {
    if (!/^BASE-\d{2}$/.test(b.id) || ids.has(b.id)) say(`${ROADMAP}：地基的編號「${b.id}」重複或寫法不對`);
    ids.add(b.id);
  }
  for (const x of roadmap.issues) {
    if (!/^X-\d{2}$/.test(x.id) || ids.has(x.id)) say(`${ROADMAP}：問題的編號「${x.id}」重複或寫法不對`);
    ids.add(x.id);
  }
  // Every MVP feature says what it waits for; a feature that waits for a later milestone is a problem somebody has
  // to decide about, so it has a row under 〈排順序時發現的問題〉
  const rows = new Map();
  for (const p of roadmap.prereqs) {
    if (rows.has(p.feature)) say(`${ROADMAP}：〈功能的前置〉裡 ${p.feature} 出現兩次`);
    rows.set(p.feature, p);
    if (!features.has(p.feature)) say(`${ROADMAP}：〈功能的前置〉的 ${p.feature} 不在功能清單`);
    for (const n of p.needs) {
      if (n === p.feature) say(`${ROADMAP}：${p.feature} 的前置寫了自己`);
      if (n.startsWith("BASE-") ? !baseOf.has(n) : !features.has(n)) say(`${ROADMAP}：${p.feature} 的前置 ${n} 不存在`);
    }
  }
  for (const f of features.values()) if (f.phase === "MVP" && !rows.has(f.id)) say(`${ROADMAP}：〈功能的前置〉少了 MVP 的 ${f.id}`);
  for (const p of roadmap.prereqs) {
    for (const n of p.needs) {
      if (!isLate(p.feature, n)) continue;
      const row = roadmap.issues.find((x) => x.about.includes(p.feature) && x.about.includes(n));
      if (!row) say(`${ROADMAP}：${p.feature}（${featureMilestone.get(p.feature)}）要等 ${n}（${featureMilestone.get(n)}），〈排順序時發現的問題〉要有一列同時寫到這兩個`);
    }
  }
  const state = new Map();
  const visit = (id, trail) => {
    if (state.get(id) === "done") return;
    if (state.get(id) === "open") {
      say(`${ROADMAP}：功能的前置繞了一圈：${[...trail.slice(trail.indexOf(id)), id].join(" → ")}`);
      return;
    }
    state.set(id, "open");
    for (const n of rows.get(id)?.needs ?? []) if (features.has(n) && !isLate(id, n)) visit(n, [...trail, id]);
    state.set(id, "done");
  };
  for (const id of rows.keys()) visit(id, []);
}

// True when a feature waits for one that is planned in a later milestone
function isLate(feature, need) {
  const a = milestoneOrder.get(featureMilestone.get(feature));
  const b = milestoneOrder.get(featureMilestone.get(need));
  return a !== undefined && b !== undefined && b > a;
}

function checkPages() {
  for (const p of pages) {
    const c = componentOf.get(p.code);
    if (!c) {
      say(`${p.file}：代碼「${p.code}」不在 ${ROADMAP}〈元件〉的表`);
      continue;
    }
    if (c.page !== p.file) say(`${ROADMAP}：元件「${c.name}」的元件頁要寫 ${p.file}`);
    if ((p.head["模組"] ?? "").replace(/`/g, "") !== c.module) say(`${p.file}：模組和路線圖寫的 ${c.module} 不一樣`);
    if (p.head["里程碑"] !== c.milestone) say(`${p.file}：里程碑和路線圖寫的 ${c.milestone} 不一樣`);
    if (featureIdsIn(p.head["涵蓋的功能"]).sort().join() !== [...c.features].sort().join()) say(`${p.file}：涵蓋的功能和路線圖寫的 ${c.features.join("、")} 不一樣`);
    if (!PAGE_STATES.includes(p.head["狀態"])) say(`${p.file}：狀態「${p.head["狀態"]}」不是 ${PAGE_STATES.join("、")}`);
    const ids = new Set();
    const own = (id, kind) => {
      if (!new RegExp(`^${p.code}-${kind}\\d{2}$`).test(id)) say(`${p.file}：編號「${id}」要寫成 ${p.code}-${kind}01`);
      if (ids.has(id)) say(`${p.file}：編號重複：${id}`);
      ids.add(id);
    };
    for (const k of p.capabilities) {
      own(k.id, "C");
      if (!k.features.length) say(`${p.file}：${k.id} 沒有寫它來自哪個功能`);
      for (const f of k.features) if (!c.features.includes(f)) say(`${p.file}：${k.id} 寫的 ${f} 不是這個元件涵蓋的功能`);
      if (!milestoneOf.has(k.milestone)) say(`${p.file}：${k.id} 的里程碑「${k.milestone}」不存在`);
    }
    for (const f of c.features) if (!p.capabilities.some((k) => k.features.includes(f))) say(`${p.file}：涵蓋的 ${f} 沒有任何一件〈看得到和做得到的事〉`);
    if (p.sources.length && !p.sourceHeaders.includes("編號")) say(`${p.file}：〈資料來源〉的表第一欄要是「編號」，${p.code}-S01 起`);
    else for (const src of p.sources) own(src.id, "S");
    for (const q of p.questions) {
      own(q.id, "Q");
      if (!q.audience.length) say(`${p.file}：${q.id} 沒有寫找誰`);
      if (!q.advice) say(`${p.file}：${q.id} 沒有寫建議（沒有建議就寫「沒有」和原因）`);
      if (q.decision && !p.decisions.some((d) => d.question.includes(q.id))) say(`${p.file}：${q.id} 寫了決定，〈決定紀錄〉卻沒有它`);
    }
    for (const d of p.decisions) {
      own(d.id, "D");
      if (!/^\d{4}-\d{2}-\d{2}$/.test(d.date)) say(`${p.file}：${d.id} 的日期要寫成 2026-11-22`);
      const q = p.questions.find((x) => d.question.includes(x.id));
      if (q && !q.decision) say(`${p.file}：〈決定紀錄〉有 ${q.id}，那一題的「決定」卻是空的`);
    }
    const open = p.questions.filter((q) => q.blocks.startsWith("規格") && !q.decision);
    if (["可以轉規格", "已轉規格"].includes(p.head["狀態"]) && open.length) say(`${p.file}：狀態是「${p.head["狀態"]}」，卻還有擋住規格的題目沒定：${open.map((q) => q.id).join("、")}`);
    if (p.head["狀態"] === "已轉規格" && !/FEAT-\d{4}/.test(p.head["規格"] ?? "")) say(`${p.file}：狀態是「已轉規格」，要寫是哪一份規格`);
  }
}

// What the new files point at has to be there: a rule, an ADR, a file of this repo, a number of the roadmap
function checkReferences() {
  const files = [ROADMAP, MODULES, ARCHITECTURE, PAGE_RULES, ...pages.map((p) => p.file)];
  const known = new Set([...baseOf.keys(), ...issueOf.keys(), ...milestoneOf.keys()]);
  for (const p of pages) for (const x of [...p.capabilities, ...p.questions, ...p.decisions, ...p.sources]) known.add(x.id);
  for (const file of files) {
    const text = read(file).replace(/```[\s\S]*?```/g, "");
    for (const id of new Set(idsIn(text, /\b(?:AUTHZ|DC|SEC|API|LOG)-\d{1,3}\b/g))) if (!rules.has(id)) say(`${file}：引用了 ${id}，${RULE_HOMES[id.split("-")[0]]} 沒有這一條`);
    for (const m of new Set(idsIn(text, /ADR \d{4}/g))) {
      if (!/smc-backend 的 $/.test(text.slice(0, text.indexOf(m)).slice(-14)) && !adrs.some((a) => a.number === m.slice(4))) say(`${file}：引用了 ${m}，${ADR_DIR} 沒有這一份`);
    }
    for (const id of new Set(featureIdsIn(text))) if (!features.has(id)) say(`${file}：引用了 ${id}，功能清單沒有`);
    for (const id of new Set(idsIn(text, /\b(?:BASE-\d{2}|X-\d{2}|(?:MVP|P2|P3)-\d{1,2}|[A-Z]{3,8}-[CQDS]\d{2})\b/g))) if (!known.has(id)) say(`${file}：引用了 ${id}，找不到它`);
    for (const m of text.matchAll(/`((?:docs|security|domains|product|design|contracts|scripts|specs|discussions)\/[A-Za-z0-9_./<>-]+)`/g)) {
      if (!/[<>]/.test(m[1]) && !existsSync(m[1])) say(`${file}：寫到 ${m[1]}，這個 repo 沒有這個檔案`);
    }
  }
}

// What a conclusion of a discussion can be about
function talkTargets() {
  const set = new Set([...milestoneOf.keys(), ...issueOf.keys(), ...baseOf.keys(), ...features.keys(), ...componentOf.keys()]);
  for (const c of roadmap.components) for (const title of PAGE_SECTIONS) set.add(`${c.code}#${title}`);
  for (const p of pages) {
    for (const x of [...p.capabilities, ...p.questions, ...p.sources]) set.add(x.id);
    for (const e of p.entities) set.add(e);
  }
  for (const r of architecture.selection) set.add(`選型#${r["題目"]}`);
  return set;
}

function checkDiscussions() {
  const valid = talkTargets();
  const optionsOf = new Map();
  for (const p of pages) for (const q of p.questions) optionsOf.set(q.id, q.options.length);
  for (const x of roadmap.issues) optionsOf.set(x.id, Math.max(1, String(x.options).split(/(?=[①②③④⑤⑥⑦⑧⑨])/).filter((t) => t.trim()).length));
  const decided = new Set(pages.flatMap((p) => p.decisions.map((d) => d.id)));
  const seen = new Set();
  const common = (where, r) => {
    if (!r.who) say(`${where}：沒有寫和誰談`);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(r.date)) say(`${where}：日期要寫成 2026-11-22`);
    for (const id of idsIn(r.done, /\b[A-Z]{3,8}-D\d{2}\b/g)) if (!decided.has(id)) say(`${where}：「處理」寫的 ${id} 不在任何元件頁的〈決定紀錄〉`);
    const key = JSON.stringify([r.target ?? r.owner, r.verdict ?? r.kind, r.text, r.who, r.date]);
    if (seen.has(key)) say(`${where}：和另一列一模一樣，是不是同一場討論匯出了兩次`);
    seen.add(key);
  };
  for (const d of discussions) {
    if (!/^[a-z0-9][a-z0-9-]*$/.test(d.name)) say(`${d.file}：檔名只用小寫英文、數字和連字號，例如 2026-11-25-network.md`);
    if (!d.notes.length && !d.added.length) say(`${d.file}：沒有任何結論，也沒有新增的項目`);
    for (const r of d.notes) {
      const where = `${d.file}〈結論〉第 ${r.n} 列`;
      if (!valid.has(r.target) && !recordQuestions.has(r.target)) say(`${where}：找不到「${r.target}」。可以寫里程碑、功能、地基和問題的編號，元件的代碼，元件頁裡的編號和資料表，「代碼#章節」和「選型#題目」`);
      const pick = /^選 (\d+)$/.exec(r.verdict);
      if (pick && !optionsOf.has(r.target)) say(`${where}：「${r.verdict}」只能用在有選項的題目`);
      else if (pick && (Number(pick[1]) < 1 || Number(pick[1]) > optionsOf.get(r.target))) say(`${where}：${r.target} 沒有第 ${pick[1]} 個選項`);
      else if (!pick && !VERDICTS.includes(r.verdict)) say(`${where}：結論「${r.verdict}」要是 ${VERDICTS.join("、")}，或「選 1」這種寫法`);
      if (r.verdict === "記下" && !r.text) say(`${where}：寫「記下」卻沒有內容`);
      common(where, r);
    }
    for (const a of d.added) {
      const where = `${d.file}〈新增的項目〉第 ${a.n} 列`;
      if (!componentOf.has(a.owner) && a.owner !== ADD_ANYWHERE) say(`${where}：元件「${a.owner}」不在路線圖的〈元件〉表（不屬於哪個元件就寫「${ADD_ANYWHERE}」）`);
      if (!ADD_KINDS.includes(a.kind)) say(`${where}：種類「${a.kind}」要是 ${ADD_KINDS.join("、")}`);
      if (!a.text) say(`${where}：沒有內容`);
      common(where, a);
    }
  }
}

checkFeaturesAndModules();
checkRoadmap();
checkPages();
checkReferences();
checkDiscussions();

if (problems.length) {
  for (const p of [...new Set(problems)]) console.log(`✗ ${p}`);
  console.log(`路線圖和元件頁有 ${new Set(problems).size} 處對不起來。功能的編號和分期以 ${FEATURES} 為準，順序以 ${ROADMAP} 為準。`);
  process.exit(1);
}
const openQuestions = pages.flatMap((p) => p.questions).filter((q) => !q.decision);
const talked = discussions.reduce((n, d) => n + d.notes.length + d.added.length, 0);
console.log(`✓ ${features.size} 個功能、${modules.size} 個模組、${roadmap.milestones.length} 個里程碑、${roadmap.components.length} 個元件（${pages.length} 頁寫了）、${openQuestions.length} 題還沒定${discussions.length ? `、${discussions.length} 份討論紀錄（${talked} 筆）` : ""}`);
if (process.argv.includes("--check")) process.exit(0);

// ---------------------------------------------------------------------------------------------------------------
// The page
// ---------------------------------------------------------------------------------------------------------------

// U+FFFD can stand in a quoted error message; written as a reference, no reader takes the page for a broken file
const esc = (s) => String(s ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/\uFFFD/g, "&#xFFFD;");
const slug = (id) => id.toLowerCase().replace(/[^a-z0-9]+/g, "-");
const mentions = new Map(); // what is mentioned -> who mentions it
const mention = (target, owner) => {
  if (!owner || owner === target) return;
  if (!mentions.has(target)) mentions.set(target, new Set());
  mentions.get(target).add(owner);
};

const REF = new RegExp(
  `\\b(?:(?:${AREAS.join("|")})-\\d{2}|(?:MVP|P2|P3)-\\d{1,2}|BASE-\\d{2}|X-\\d{2}|[A-Z]{3,8}-[CQDS]\\d{2}|(?:AUTHZ|DC|SEC|API|LOG)-\\d{1,3}|ADR \\d{4}|[DO]-\\d{1,3}|T-\\d{3})\\b`,
  "g",
);

// The rows of the project records that carry a number, and the place of every file the page shows
const recordIds = new Map();
const noteRows = (doc, anchor) => {
  for (const t of (doc?.blocks ?? []).filter((b) => b.type === "table")) {
    for (const r of t.rows) {
      const id = r[t.headers[0]] ?? "";
      if (/^[DOT]-\d+$/.test(id)) recordIds.set(id, { href: `#${anchor}-${slug(id)}`, tip: `${id} ${String(r[t.headers[1]] ?? "").replace(/`/g, "").slice(0, 90)}` });
    }
  }
};
noteRows(records.decisions, "dec");
noteRows(records.tuning, "tun");
for (const q of records.questions) recordIds.set(q.id, { href: `#o-${slug(q.id)}`, tip: `${q.id} ${q.title.replace(/`/g, "").slice(0, 90)}` });
const fileSlug = (path) => path.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
const filePlace = new Map([[FEATURES, "#features"], [ROADMAP, "#roadmap"], [MODULES, "#modules"], [ARCHITECTURE, "#architecture"]]);
for (const path of library) filePlace.set(path, `#doc-${fileSlug(path)}`);
for (const p of pages) filePlace.set(p.file, `#c-${slug(p.code)}`);

// Where a number leads and what to show when the pointer rests on it
function target(id) {
  if (recordIds.has(id)) return recordIds.get(id);
  if (features.has(id)) return { href: `#f-${slug(id)}`, tip: `${id} ${features.get(id).name}` };
  if (milestoneOf.has(id)) return { href: `#m-${slug(id)}`, tip: `${id} ${milestoneOf.get(id).name}` };
  if (baseOf.has(id)) return { href: `#b-${slug(id)}`, tip: `${id} ${baseOf.get(id).name}` };
  if (issueOf.has(id)) return { href: `#x-${slug(id)}`, tip: `${id} ${bare(issueOf.get(id).title)}` };
  if (rules.has(id)) return { href: `#r-${slug(id)}`, tip: `${id}：${bare(rules.get(id).text).slice(0, 110)}` };
  if (/^ADR \d{4}$/.test(id)) {
    const adr = adrs.find((a) => a.number === id.slice(4));
    return adr ? { href: `#adr-${adr.number}`, tip: `${id} ${adr.title}` } : null;
  }
  for (const p of pages) {
    const q = p.questions.find((x) => x.id === id);
    if (q) return { href: `#q-${slug(id)}`, tip: `${id} ${bare(q.title)}` };
    const k = p.capabilities.find((x) => x.id === id);
    if (k) return { href: `#k-${slug(id)}`, tip: `${id} ${bare(k.text).slice(0, 60)}` };
    const d = p.decisions.find((x) => x.id === id);
    if (d) return { href: `#d-${slug(id)}`, tip: `${id} ${bare(d.decision).slice(0, 60)}` };
    const src = p.sources.find((x) => x.id === id);
    if (src) return { href: `#s-${slug(id)}`, tip: `${id} ${bare(src.what).slice(0, 60)}` };
  }
  return null;
}

function refs(html, owner) {
  return html.replace(REF, (id, offset, whole) => {
    if (id.startsWith("ADR") && /smc-backend 的 $/.test(whole.slice(Math.max(0, offset - 14), offset))) return id;
    const t = target(id);
    if (!t) return id;
    mention(id, owner);
    return `<a class="ref" href="${t.href}" title="${esc(bare(t.tip))}">${id}</a>`;
  });
}

// a title or a name: code spans are set as code, nothing becomes a link
// A title: code is drawn as code, the marks of bold are dropped (a title is not set in bold a second time)
function codeOnly(text) {
  return String(text ?? "").split(/(`[^`]*`)/).map((part) => (part.length >= 2 && part.startsWith("`") && part.endsWith("`") ? `<code>${esc(part.slice(1, -1))}</code>` : esc(part.replace(/\*\*/g, "")))).join("");
}

// the same text for a tooltip, where markup cannot be shown
const bare = (text) => String(text ?? "").replace(/`|\*\*/g, "");

// A bold span may hold code: **`core.zone`** is one span. So bold is found first, in the whole text, and what is
// inside and around it is drawn by plain(). A pair of ** that stands inside a code span is left alone
function inline(text, owner) {
  const source = String(text ?? "");
  let html = "";
  let last = 0;
  for (const found of source.matchAll(/\*\*((?:`[^`]*`|[^*`])+)\*\*/g)) {
    const before = source.slice(last, found.index);
    if ((source.slice(0, found.index).split("`").length - 1) % 2 === 1) continue; // inside a code span
    html += `${plain(before, owner)}<strong>${plain(found[1], owner)}</strong>`;
    last = found.index + found[0].length;
  }
  return html + plain(source.slice(last), owner);
}

function plain(text, owner) {
  return text.split(/(`[^`]*`)/).map((part) => {
    if (part.length >= 2 && part.startsWith("`") && part.endsWith("`")) {
      const code = `<code>${esc(part.slice(1, -1))}</code>`;
      return filePlace.has(part.slice(1, -1)) ? `<a href="${filePlace.get(part.slice(1, -1))}">${code}</a>` : code;
    }
    let html = esc(part);
    html = html.replace(/\[([^\]]+)\]\((https?:[^)\s]+)\)/g, '<a href="$2">$1</a>');
    // a link from the root of the repo to a file this page shows: [0002/01](/specs/FEAT-0002-zone-tree/issues/01-….md)
    html = html.replace(/\[([^\]]+)\]\(\/([^)\s]+)\)/g, (all, label, path) => (filePlace.has(path) ? `<a href="${filePlace.get(path)}">${label}</a>` : all));
    html = html.replace(/(^|[\s（(：])(https:\/\/[A-Za-z0-9._~:/?#@!$&'*+,;=%-]+)/g, '$1<a href="$2">$2</a>');
    return refs(html, owner);
  }).join("");
}

function listHtml(items, owner) {
  if (!items.length) return "";
  const tag = items[0].ordered ? "ol" : "ul";
  return `<${tag}>${items.map((it) => `<li>${inline(it.text, owner)}${listHtml(it.children, owner)}</li>`).join("")}</${tag}>`;
}

function tableHtml(table, owner, { cls = "", key } = {}) {
  const head = table.headers.map((h) => `<th>${esc(h)}</th>`).join("");
  const body = table.rows.map((r) => {
    const rowOwner = key && r[key] ? r[key].replace(/`/g, "") : owner;
    // a short first cell is a name or a number: it stays on one line
    return `<tr>${table.headers.map((h, k) => `<td${k === 0 && r[h].length <= 12 ? ' class="nw"' : ""}>${inline(r[h], rowOwner)}</td>`).join("")}</tr>`;
  }).join("");
  return `<div class="scroll"><table class="${cls}"><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table></div>`;
}

// An indented list of names drawn as a tree: "name * | tag | note", where * marks a zone in the example scope
function treeHtml(text) {
  const rows = text.split("\n").filter((l) => l.trim()).map((l) => {
    const [name, tag = "", note = ""] = l.trim().split("|").map((s) => s.trim());
    return { depth: (l.length - l.trimStart().length) / 2, name: name.replace(/\s*\*$/, ""), marked: /\*$/.test(name), tag, note, children: [] };
  });
  const top = [];
  const stack = [];
  for (const r of rows) {
    while (stack.length > r.depth) stack.pop();
    (stack.length ? stack[stack.length - 1].children : top).push(r);
    stack.push(r);
  }
  const draw = (nodes) => `<ul>${nodes.map((n) => `<li><span class="node${n.marked ? " marked" : ""}"><b>${esc(n.name)}</b>${n.tag ? `<i>${esc(n.tag)}</i>` : ""}${n.note ? `<code>${esc(n.note)}</code>` : ""}${n.marked ? '<em>在範圍內</em>' : ""}</span>${n.children.length ? draw(n.children) : ""}</li>`).join("")}</ul>`;
  return `<div class="tree scroll">${draw(top)}</div>`;
}

function blocksHtml(blocks, owner, { shift = 0 } = {}) {
  return (blocks ?? []).map((b) => {
    if (b.type === "para") return `<p>${inline(b.text, owner)}</p>`;
    if (b.type === "list") return listHtml(b.items, owner);
    if (b.type === "table") return tableHtml(b, owner);
    if (b.type === "heading") return `<h${Math.min(6, b.level + shift)}>${inline(b.text, owner)}</h${Math.min(6, b.level + shift)}>`;
    if (b.type === "code") return b.info === "tree" ? treeHtml(b.text) : `<pre><code>${esc(b.text)}</code></pre>`;
    return "";
  }).join("\n");
}

const chip = (text, cls = "") => `<span class="chip ${cls}">${esc(text)}</span>`;
// Green for what is decided and has nothing open, grey for what has not started, amber for everything in between
const stateDot = (text) => {
  const settled = /^(已定|可以轉規格|已轉規格)/.test(text) && !/還沒|缺/.test(text);
  const cls = settled ? "ok" : /^(還沒|沒有|提醒)/.test(text) ? "paused" : "warn";
  return `<span class="state ${cls}"><i></i>${esc(text)}</span>`;
};
const phaseClass = (id) => (id.startsWith("MVP-A") ? "s1" : id.startsWith("MVP-B") ? "s2" : id.startsWith("MVP-C") ? "s3" : id.startsWith("P2") ? "s4" : "s5");
const stageClassOfMilestone = (id) => phaseClass(milestoneOf.get(id)?.stage ?? id);
const featureChip = (id, owner) => {
  const f = features.get(id);
  mention(id, owner);
  return `<a class="fchip" href="#f-${slug(id)}" title="${esc(f.sub)}"><b>${id}</b>${esc(f.name)}</a>`;
};
const splitMarks = (text) => {
  const parts = String(text ?? "").split(/(?=[①②③④⑤⑥⑦⑧⑨])/).map((s) => s.trim()).filter(Boolean);
  return parts.length > 1 || /^[①-⑨]/.test(parts[0] ?? "") ? parts : null;
};
const marksHtml = (text, owner) => {
  const parts = splitMarks(text);
  return parts ? `<ol class="marks">${parts.map((p) => `<li>${inline(p.replace(/^[①-⑨]\s*/, ""), owner)}</li>`).join("")}</ol>` : `<p>${inline(text, owner)}</p>`;
};

// ---- discussions ---------------------------------------------------------------------------------------------

const talkOf = new Map(); // what was discussed -> the conclusions already in the repo
const addedOf = new Map(); // a component -> what discussions added to it
for (const d of discussions) {
  for (const r of d.notes) talkOf.set(r.target, [...(talkOf.get(r.target) ?? []), { ...r, name: d.name }]);
  for (const a of d.added) addedOf.set(a.owner, [...(addedOf.get(a.owner) ?? []), { ...a, name: d.name }]);
}
const textHtml = (text, owner) => inline(text, owner).replace(/\n/g, "<br>");
const doneHtml = (r) => `<a class="talk-done" href="#rec-${slug(r.name)}">${r.done ? `寫回了：${esc(r.done.replace(/\n/g, " "))}` : "還沒寫回"}</a>`;
const talkPlaces = new Map(); // an item -> the number of its editor on the page
const sectionHint = new Map((firstTable(sectionsAt(parseBlocks(read(PAGE_RULES)), 2).get("章節")) ?? { rows: [] }).rows.map((r) => [r["章節"], r["寫什麼"]]));

function priorHtml(id) {
  const list = talkOf.get(id) ?? [];
  if (!list.length) return "";
  return `<ul class="talk-prior">${list.map((r) => `<li class="${r.done ? "done" : "open"}"><span class="talk-when">${esc(r.date)} · ${esc(r.who)}</span><b>${esc(r.verdict)}</b>${r.text ? `<span>${textHtml(r.text, id)}</span>` : ""}${doneHtml(r)}</li>`).join("")}</ul>`;
}

// Where the conclusion about one item is typed; what earlier discussions concluded stands above it
function talk(id, label, { kind = "item" } = {}) {
  const prior = priorHtml(id);
  if (talkPlaces.has(id)) return `${prior}<p class="talk-else muted">這一項的結論填在<a href="#talk-${talkPlaces.get(id)}">前面那一處</a>。</p>`;
  const n = talkPlaces.size + 1;
  const name = esc(bare(label));
  talkPlaces.set(id, n);
  return `<div class="talk ${kind}${prior ? " has-prior" : ""}" id="talk-${n}" data-talk="${esc(id)}" data-label="${name}">${prior}<div class="talk-edit"><span class="talk-tag">結論</span><select class="talk-verdict" aria-label="${name}：結論">${["", ...VERDICTS].map((v) => `<option value="${v}">${v || "還沒談"}</option>`).join("")}</select><textarea class="talk-text" rows="1" placeholder="討論的結論" aria-label="${name}：內容"></textarea></div></div>`;
}
const talkRow = (id, label, span) => `<tr class="talk-row${talkOf.has(id) ? " has-prior" : ""}"><td colspan="${span}">${talk(id, label)}</td></tr>`;

// What a discussion adds to a component: a data source, a thing it should do, a question, anything else
function talkAdd(code) {
  const list = addedOf.get(code) ?? [];
  return `<div class="talk-add${list.length ? " has-prior" : ""}" data-owner="${esc(code)}"><h4>討論時新增的</h4>
${list.length ? `<ul class="talk-prior">${list.map((a) => `<li class="${a.done ? "done" : "open"}"><span class="talk-when">${esc(a.date)} · ${esc(a.who)}</span><b>${esc(a.kind)}</b><span>${textHtml(a.text, code)}</span>${doneHtml(a)}</li>`).join("")}</ul>` : ""}
<ul class="added-list plain"></ul>
<div class="talk-edit"><select class="add-kind" aria-label="新增的種類">${ADD_KINDS.map((k) => `<option>${k}</option>`).join("")}</select><textarea class="add-text" rows="1" aria-label="新增的內容"></textarea><button type="button" class="add-go">加進這次的紀錄</button></div></div>`;
}

// ---- what the files add up to --------------------------------------------------------------------------------

const mvp = roadmap.milestones.filter((m) => m.stage.startsWith("MVP"));
const later = roadmap.milestones.filter((m) => !m.stage.startsWith("MVP"));
const needsOf = new Map(roadmap.prereqs.map((p) => [p.feature, p]));
const waiters = new Map(); // a feature or a foundation item -> the MVP features that wait for it
for (const p of roadmap.prereqs) for (const n of p.needs) waiters.set(n, [...(waiters.get(n) ?? []), p.feature]);
const lateEdges = roadmap.prereqs.flatMap((p) => p.needs.filter((n) => features.has(n) && isLate(p.feature, n)).map((n) => ({ from: p.feature, to: n })));

// The longest chain of MVP features in which each one waits for the one before it
const chainOf = new Map();
function chain(id) {
  if (chainOf.has(id)) return chainOf.get(id);
  let best = [];
  for (const n of needsOf.get(id)?.needs ?? []) {
    if (!features.has(n) || isLate(id, n)) continue;
    const c = chain(n);
    if (c.length > best.length || (c.length === best.length && c.join() < best.join())) best = c;
  }
  const result = [...best, id];
  chainOf.set(id, result);
  return result;
}
const longest = [...needsOf.keys()].map(chain).sort((a, b) => b.length - a.length || a.join().localeCompare(b.join()))[0] ?? [];

const reused = new Map(); // what the later phases build on -> who builds on it
for (const f of features.values()) for (const r of f.reuse) reused.set(r, [...(reused.get(r) ?? []), f.id]);

const moduleNames = [...modules.keys()];
const neededBy = new Map(moduleNames.map((n) => [n, []]));
for (const m of modules.values()) for (const n of m.needs) if (n.name !== "全部") neededBy.get(n.name)?.push(m.name);
// Modules in an order in which each comes after the ones it needs
const ordered = [];
{
  const done = new Set();
  const place = (name) => {
    if (done.has(name)) return;
    done.add(name);
    for (const n of modules.get(name).needs) if (n.name !== "全部") place(n.name);
    ordered.push(name);
  };
  const analysed = moduleNames.filter((n) => modules.get(n).needs.length || neededBy.get(n).length || n === "core");
  for (const n of analysed.filter((x) => !modules.get(x).needs.some((y) => y.name === "全部"))) place(n);
  for (const n of analysed) place(n);
  for (const n of moduleNames) place(n);
}
const countBy = (module, phase) => [...features.values()].filter((f) => f.module === module && f.phase === phase).length;
const allQuestions = pages.flatMap((p) => p.questions);
const audiences = [...new Set(allQuestions.flatMap((q) => q.audience))];
const asvs = readAsvsSummary();
const commit = git("rev-parse", "--short", "HEAD");
const version = {
  commit: commit || "（不在 git 裡）",
  branch: git("rev-parse", "--abbrev-ref", "HEAD"),
  date: git("log", "-1", "--format=%cs"),
  dirty: Boolean(git("status", "--porcelain", "--", "product", "domains", "docs", "security", "design", "contracts", "scripts/book.mjs")),
};

// ---- drawings ------------------------------------------------------------------------------------------------

// The seven milestones of the MVP from left to right, the two later phases after them, and under them one dashed line
// for every feature that waits for a later milestone
function milestoneMap() {
  const boxes = [...mvp.map((m) => ({ id: m.id, label: m.id, name: m.name, count: `${m.features.length} 個功能`, stage: m.stage })),
    ...["P2", "P3"].map((p) => ({ id: p, label: `${later.filter((m) => m.stage === p).length} 批`, name: stageOf.get(p)?.name.split("，")[0] ?? "", count: `${stageOf.get(p)?.count} 個功能`, stage: p }))];
  const bw = 112, gap = 18, left = 16, top = 46, bh = 92;
  const x = (i) => left + i * (bw + gap);
  const width = x(boxes.length - 1) + bw + left;
  const index = new Map(boxes.map((b, i) => [b.id, i]));
  const at = (featureId) => {
    const ms = featureMilestone.get(featureId);
    return index.has(ms) ? index.get(ms) : index.get(milestoneOf.get(ms)?.stage);
  };
  const arcs = lateEdges.map((e) => ({ ...e, a: at(e.from), b: at(e.to), issue: roadmap.issues.find((x2) => x2.about.includes(e.from) && x2.about.includes(e.to))?.id ?? "" }))
    .sort((p, q) => (p.b - p.a) - (q.b - q.a) || p.a - q.a);
  const base = top + bh;
  // Lines that leave one box or arrive at one box fan out, the longer one outside, so that no two of them cross
  const span = (arc) => arc.b - arc.a;
  for (const arc of arcs) {
    arc.x1 = x(arc.a) + bw / 2 + 8 + 12 * arcs.filter((o) => o.a === arc.a && (span(o) > span(arc) || (span(o) === span(arc) && o.from < arc.from))).length;
    arc.x2 = x(arc.b) + bw / 2 - 20 + 12 * arcs.filter((o) => o.b === arc.b && (span(o) < span(arc) || (span(o) === span(arc) && o.from < arc.from))).length;
  }
  const depth = (arc) => 26 + 20 * (span(arc) - 1);
  const height = base + Math.max(40, ...arcs.map((arc) => depth(arc) * 0.75 + 30));
  const wrap = (name) => {
    const n = name.replace(/、/g, "、");
    if (n.length <= 7) return [n];
    const cut = Math.ceil(n.length / 2);
    return [n.slice(0, cut), n.slice(cut)];
  };
  let svg = `<svg viewBox="0 0 ${width} ${height}" role="img" aria-label="MVP 的七個里程碑由左到右，接著是 P2 和 P3；虛線標出 ${arcs.length} 個要等後面里程碑的功能">`;
  svg += `<defs><marker id="mm-arrow" viewBox="0 0 8 8" refX="7" refY="4" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L8,4 L0,8 z" class="mm-head"/></marker><marker id="mm-wait" viewBox="0 0 8 8" refX="7" refY="4" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L8,4 L0,8 z" class="mm-waithead"/></marker></defs>`;
  const groups = [];
  boxes.forEach((b, i) => {
    const g = groups[groups.length - 1];
    if (g && g.stage === b.stage) g.to = i;
    else groups.push({ stage: b.stage, from: i, to: i });
  });
  for (const g of groups) {
    const s = stageOf.get(g.stage);
    svg += `<rect class="mm-band ${phaseClass(g.stage)}" x="${x(g.from) - 8}" y="${top - 28}" width="${x(g.to) + bw + 16 - x(g.from)}" height="${bh + 36}" rx="10"/>`;
    svg += `<text class="mm-stage" x="${x(g.from)}" y="${top - 10}">${esc(g.stage.startsWith("MVP") ? `${g.stage} ${s?.name ?? ""}` : g.stage)}</text>`;
  }
  boxes.forEach((b, i) => {
    const lines = wrap(b.name);
    svg += `<a href="#${milestoneOf.has(b.id) ? `m-${slug(b.id)}` : `later-${slug(b.id)}`}"><rect class="mm-box" x="${x(i)}" y="${top}" width="${bw}" height="${bh}" rx="8"/>`;
    svg += `<text class="mm-id" x="${x(i) + bw / 2}" y="${top + 22}" text-anchor="middle">${esc(b.label)}</text>`;
    lines.forEach((l, k) => { svg += `<text class="mm-name" x="${x(i) + bw / 2}" y="${top + 42 + k * 16}" text-anchor="middle">${esc(l)}</text>`; });
    svg += `<text class="mm-count" x="${x(i) + bw / 2}" y="${top + bh - 10}" text-anchor="middle">${esc(b.count)}</text></a>`;
    if (i < boxes.length - 1) svg += `<line class="mm-next" x1="${x(i) + bw + 2}" y1="${top + bh / 2}" x2="${x(i + 1) - 3}" y2="${top + bh / 2}" marker-end="url(#mm-arrow)"/>`;
  });
  for (const arc of arcs) {
    const d = depth(arc);
    svg += `<path class="mm-waitline" d="M${arc.x1},${base + 2} C${arc.x1},${base + d} ${arc.x2},${base + d} ${arc.x2},${base + 4}" marker-end="url(#mm-wait)"/>`;
  }
  // the labels go on last, each on the lowest point of its line, with a halo that keeps the lines behind it apart
  for (const arc of arcs) {
    svg += `<a href="#x-${slug(arc.issue)}"><text class="mm-wait" x="${(arc.x1 + arc.x2) / 2}" y="${base + depth(arc) * 0.75 + 5}" text-anchor="middle">${esc(`${arc.issue}　${arc.from} 等 ${arc.to}`)}</text></a>`;
  }
  return `<figure><div class="scroll">${svg}</svg></div><figcaption>MVP 的七個里程碑照決定的順序由左到右，之後是 P2 和 P3。虛線是要等後面的功能：從等的那個里程碑出發，指向它要等的里程碑，旁邊是問題的編號。共 ${arcs.length} 條。</figcaption></figure>`;
}

// One row per module: what it needs. One column per module: who needs it
function moduleMatrix() {
  const cols = ordered;
  let html = `<div class="scroll"><table class="dsm"><thead><tr><th class="corner">這一列需要 ↓ 這一欄</th>${cols.map((c) => `<th class="col"><a href="#mod-${c}"><span>${c}</span></a></th>`).join("")}</tr></thead><tbody>`;
  for (const r of ordered) {
    const m = modules.get(r);
    const all = m.needs.some((n) => n.name === "全部");
    html += `<tr><th><a href="#mod-${r}">${r}</a></th>`;
    for (const c of cols) {
      const n = m.needs.find((x) => x.name === c);
      let cell = "";
      if (r === c) cell = '<td class="self"></td>';
      else if (n) cell = `<td class="${n.decided ? "decided" : "need"}" title="${r} 需要 ${c}${n.decided ? "（已定）" : "（功能拆解時整理的）"}">${n.decided ? "●" : "○"}</td>`;
      else if (all && modules.get(c).areas.length) cell = `<td class="read" title="${r} 讀 ${c} 的快照與事件">·</td>`;
      else cell = "<td></td>";
      html += cell;
    }
    html += "</tr>";
  }
  html += `<tr class="sum"><th>被幾個模組需要（不算 report）</th>${cols.map((c) => `<td>${neededBy.get(c).length || ""}</td>`).join("")}</tr></tbody></table></div>`;
  return `<figure>${html}<figcaption>一列看這個模組需要誰，一欄看誰需要它。● 是寫進建置的相依，只有一個；○ 是功能拆解時整理的資料流向，還沒確認；· 是 report 只讀的來源。模組排成「需要的在左邊」，所以記號都落在對角線的左下：沒有繞圈的相依。</figcaption></figure>`;
}

function layerDiagram() {
  const layers = [];
  for (const row of architecture.layers) {
    let layer = layers.find((l) => l.name === row["層"]);
    if (!layer) layers.push((layer = { name: row["層"], items: [] }));
    layer.items.push(row);
  }
  let html = '<div class="layers">';
  for (const layer of layers) {
    html += `<div class="layer"><div class="layer-name">${esc(layer.name)}</div><div class="layer-items">`;
    for (const it of layer.items) {
      html += `<div class="unit"><b>${inline(it["元件"], "architecture")}</b><p>${inline(it["做什麼"], "architecture")}</p>${it["用什麼做"] ? `<p class="tech">${inline(it["用什麼做"], "architecture")}</p>` : ""}${stateDot(it["狀態"])}</div>`;
    }
    html += "</div></div>";
    for (const b of architecture.boundaries.filter((x) => x["邊界"].startsWith(layer.name))) {
      html += `<div class="boundary"><span class="boundary-name">${esc(b["邊界"])}</span><span>${inline(b["通過的東西"], "architecture")}</span></div>`;
    }
  }
  return `<figure class="tall">${html}</div><figcaption>由上到下是一個請求走的路。夾在兩層之間的橫條是那個邊界唯一通過的東西。</figcaption></figure>`;
}

// ---- sections ------------------------------------------------------------------------------------------------

function overviewSection() {
  const blocking = openQuestions.filter((q) => q.blocks.startsWith("規格")).length;
  const openIssues = roadmap.issues.filter((x) => x.state === "待定").length;
  const written = pages.length;
  const facts = [
    [features.size, "個功能", "#features"], [modules.size, "個模組", "#modules"], [mvp.length, "個 MVP 里程碑", "#roadmap"],
    [roadmap.components.length, `個 MVP 元件，${written} 頁寫了`, "#components"], [openQuestions.length + openIssues, `題要決定，${blocking} 題擋住規格`, "#questions"],
  ];
  const decided = [...recordIds.keys()].filter((id) => id.startsWith("D")).length;
  if (decided) facts.push([decided, `個決定，${records.questions.length} 題待決`, "#decisions"]);
  return `<section id="overview"><p class="eyebrow">Security Management Console</p><h1>SMC 路線圖與設計</h1>
<p class="lead">${features.size} 個功能排成里程碑，每個元件在寫規格之前的設計，架構和每一項選型的理由，${decided ? "專案到現在的決定、待決的題目和進度，" : ""}加上 smc-docs 所有的規則和文件。討論時開這一份，結論直接填在上面；內容全部由檔案產生。</p>
<dl class="version"><div><dt>內容的版本</dt><dd><code>${esc(version.commit)}</code>${version.branch ? `（${esc(version.branch)}）` : ""}${version.dirty ? "，另有還沒 commit 的修改" : ""}</dd></div><div><dt>最後修改</dt><dd>${esc(version.date || "—")}</dd></div><div><dt>怎麼產生</dt><dd><code>node scripts/book.mjs</code></dd></div></dl>
<div class="facts">${facts.map(([n, label, href]) => `<a href="${href}"><b>${n}</b><span>${esc(label)}</span></a>`).join("")}</div>
<h2>怎麼用這一份</h2>
<ol class="steps">
<li><b>看順序。</b><a href="#roadmap">路線圖</a>寫先做什麼；<a href="#dependencies">相依</a>寫誰等誰，以及順序撞在一起的地方。</li>
<li><b>帶著這一頁去討論。</b>最上面那一列選日期、和誰談、只看哪個元件。<a href="#components">元件</a>的每一件事、每一種資料來源、每一張資料表，和<a href="#questions">要決定的事</a>的每一題，底下都有結論欄，談到哪裡填到哪裡；當場冒出來的資料來源、功能和題目也可以直接加。題目的建議開頭點名了某個選項時，結論欄有「照建議」可以直接選它；最上面那一列的「沒答的照建議」把看得到、還沒答的這種題目一次填好，按第二次才會填，填完每一題都還能改。</li>
<li><b>把結論留下來。</b>談完到<a href="#records">討論紀錄</a>把這一場存成一個檔案，放進 repo 的 <code>${DISCUSSIONS}/</code>。重新產生之後，結論出現在原本那一項底下，標著寫回設計了沒有。</li>
<li><b>把結論寫回設計。</b>照結論改元件頁、路線圖和規則，再回紀錄填它去了哪裡。擋住規格的題目都定了，元件頁就轉成規格。</li>
<li><b>要查為什麼。</b><a href="#architecture">架構</a>和<a href="#selection">選型</a>寫每一層選了什麼、沒選什麼、驗證到哪裡${decided ? '；<a href="#decisions">決定</a>是每一個決定和它的狀態，<a href="#progress">進度與紀錄</a>是做到哪裡、怎麼驗證的' : ""}。規則和其他文件的原文在<a href="#library">文件庫</a>，任何編號都可以從<a href="#index">編號索引</a>查到誰提到它。</li>
</ol>
<h2>一條需求怎麼追到底</h2>
<div class="trace"><span><b>功能</b>AST-04</span><i>→</i><span><b>元件頁的一件事</b>ZONE-C04</span><i>→</i><span class="todo"><b>規格</b>FEAT-xxxx</span><i>→</i><span class="todo"><b>驗收條件</b>AC-xxxx-NN</span><i>→</i><span class="todo"><b>測試</b>名稱帶 AC 編號</span></div>
<p class="note">前兩段在這一份裡，點任何一個編號都會跳到它的定義，最後的<a href="#index">編號索引</a>列出誰提到它。後三段等第一個元件轉成規格才有；驗收條件對到測試由 <code>scripts/trace.sh</code> 列出。</p>
</section>`;
}

function milestoneCard(m) {
  const stage = stageOf.get(m.stage);
  const bases = [...new Set(m.features.flatMap((f) => (needsOf.get(f)?.needs ?? []).filter((n) => n.startsWith("BASE-"))))].sort();
  const issues = roadmap.issues.filter((x) => m.features.some((f) => x.about.includes(f)));
  const comps = roadmap.components.filter((c) => c.milestone === m.id);
  const openQ = comps.flatMap((c) => pageOf.get(c.code)?.questions ?? []).filter((q) => !q.decision);
  return `<article class="card ms ${phaseClass(m.stage)}" id="m-${slug(m.id)}">
<header><span class="msid">${m.id}</span><h3>${esc(m.name)}</h3>${chip(`${m.stage} ${stage?.name ?? ""}`, phaseClass(m.stage))}${chip(`${m.features.length} 個功能`)}</header>
<p class="outcome">${inline(m.outcome, m.id)}</p>
<div class="cols"><div><h4>出場條件</h4>${marksHtml(m.exit, m.id)}</div>
<div><h4>功能</h4><div class="fchips">${m.features.map((f) => featureChip(f, m.id)).join("")}</div>
<h4>元件</h4><ul class="plain">${comps.map((c) => `<li><a href="#c-${slug(c.code)}">${esc(c.name)}</a> <span class="muted">${c.features.join("、")}</span>${pageOf.has(c.code) ? chip(pageOf.get(c.code).head["狀態"], "state-chip") : chip("還沒寫", "none")}</li>`).join("")}</ul></div></div>
${talk(m.id, `${m.id} ${m.name}`)}
<footer>${bases.length ? `<span>要先備好的地基：${bases.map((b) => inline(b, m.id)).join("、")}</span>` : ""}${issues.length ? `<span>要先決定：${issues.map((x) => inline(x.id, m.id)).join("、")}</span>` : ""}${openQ.length ? `<span>元件頁還有 <a href="#questions">${openQ.length} 題</a>沒定</span>` : ""}</footer>
</article>`;
}

function roadmapSection() {
  const s = roadmap.sections;
  const intro = (s.get("") ?? []).filter((b) => b.type !== "heading");
  const laterRows = (phase) => later.filter((m) => m.stage === phase).map((m) => `<tr id="m-${slug(m.id)}"><td><b>${m.id}</b></td><td>${esc(m.name)}</td><td>${inline(m.outcome, m.id)}</td><td><div class="fchips">${m.features.map((f) => featureChip(f, m.id)).join("")}</div></td></tr>`).join("");
  return `<section id="roadmap"><h1>路線圖</h1>
${blocksHtml(intro, "roadmap")}
<h2>階段</h2>${blocksHtml((s.get("階段") ?? []), "roadmap")}
<h2 id="milestone-map">MVP 的七個里程碑</h2>
${milestoneMap()}
${mvp.map(milestoneCard).join("\n")}
<h2 id="later-p2">P2 的批次</h2>
<p>${inline(stageOf.get("P2")?.exit ? `出場條件：${stageOf.get("P2").exit}。` : "", "roadmap")}批次不排先後，做到的時候再拆成里程碑。先做哪一批，看<a href="#reuse">誰被最多功能沿用</a>。</p>
<div class="scroll"><table><thead><tr><th>編號</th><th>名稱</th><th>做完看得到什麼</th><th>功能</th></tr></thead><tbody>${laterRows("P2")}</tbody></table></div>
<h2 id="later-p3">P3 的批次</h2>
<div class="scroll"><table><thead><tr><th>編號</th><th>名稱</th><th>做完看得到什麼</th><th>功能</th></tr></thead><tbody>${laterRows("P3")}</tbody></table></div>
<h2 id="bases">地基</h2>${blocksHtml((s.get("地基") ?? []).filter((b) => b.type !== "table"), "roadmap")}
<div class="scroll"><table><thead><tr><th>編號</th><th>項目</th><th>誰在等</th><th>現況</th><th>還沒定的</th></tr></thead><tbody>${roadmap.bases.map((b) => `<tr id="b-${slug(b.id)}"><td><b>${b.id}</b></td><td>${esc(b.name)}</td><td>${inline(b.waiting, b.id)}</td><td>${inline(b.state, b.id)}</td><td>${inline(b.open, b.id)}</td></tr>${talkRow(b.id, `${b.id} ${b.name}`, 5)}`).join("")}</tbody></table></div>
<h2 id="issues">排順序時發現的問題</h2>${blocksHtml((s.get("排順序時發現的問題") ?? []).filter((b) => b.type !== "table"), "roadmap")}
${roadmap.issues.map((x) => `<article class="card issue" id="x-${slug(x.id)}"><header><span class="msid">${x.id}</span><h3>${inline(x.title, x.id)}</h3>${stateDot(x.state)}</header>
<div class="cols"><div><h4>可以怎麼辦</h4>${marksHtml(x.options, x.id)}</div><div><h4>建議</h4><p>${inline(x.advice, x.id)}</p><h4>涉及</h4><p>${inline(x.about, x.id)}</p></div></div>${x.state === "待定" ? `${priorHtml(x.id)}<p class="talk-else muted">這一題的結論填在<a href="#x-ask-${slug(x.id)}">要決定的事</a>。</p>` : talk(x.id, `${x.id} ${x.title}`)}</article>`).join("\n")}
<h2 id="before-mvp-1">開始 MVP-1 之前</h2>${blocksHtml(s.get("開始 MVP-1 之前"), "roadmap")}
</section>`;
}

function barList(rows, unit) {
  const max = Math.max(1, ...rows.map((r) => r.count));
  return `<div class="bars">${rows.map((r) => `<div class="bar"><span class="bar-name">${r.label}</span><span class="bar-track"><i style="width:${Math.round((r.count / max) * 100)}%"></i></span><span class="bar-count">${r.count} ${unit}</span><span class="bar-who">${r.who}</span></div>`).join("")}</div>`;
}

function dependenciesSection() {
  const top = [...waiters].map(([id, list]) => ({ id, list: [...new Set(list)] })).sort((a, b) => b.list.length - a.list.length || a.id.localeCompare(b.id));
  const first = top[0];
  const firstName = first ? (features.get(first.id)?.name ?? baseOf.get(first.id)?.name ?? "") : "";
  const reuseTop = [...reused].map(([id, list]) => ({ id, list })).sort((a, b) => b.list.length - a.list.length || a.id.localeCompare(b.id));
  const label = (id) => (features.has(id) ? `${inline(id, "dependencies")} ${esc(features.get(id).name)}` : baseOf.has(id) ? `${inline(id, "dependencies")} ${esc(baseOf.get(id).name)}` : `${esc(id)} ${esc(areaNames.get(id) ?? "")}（整個領域）`);
  const rows = [...roadmap.prereqs].sort((a, b) => milestoneOrder.get(featureMilestone.get(a.feature)) - milestoneOrder.get(featureMilestone.get(b.feature)));
  return `<section id="dependencies"><h1>相依</h1>
<p class="lead">${first ? `MVP 裡被最多功能直接等著的是 ${esc(first.id)} ${esc(firstName)}：${first.list.length} 個功能。` : ""}最長的一串有 ${longest.length} 個功能要一個接一個做，從 ${esc(longest[0] ?? "")} 到 ${esc(longest[longest.length - 1] ?? "")}。有 ${new Set(lateEdges.map((e) => e.from)).size} 個功能要等排在它後面的功能。</p>
<p class="note">功能之間的前置是整理時從子功能的文字推出來的，不是定案；模組之間除了一項，也都是功能拆解時整理的資料流向。每一條在寫元件頁時確認。</p>
<h2>模組之間</h2>
${moduleMatrix()}
<h2 id="waiters">MVP：誰被最多功能等</h2>
<p>排在上面的晚了，等它的功能都跟著晚。每個功能都要的三件事（登入、權限與資料範圍、稽核）沒有算進來。</p>
${barList(top.slice(0, 10).map((t) => ({ label: label(t.id), count: t.list.length, who: t.list.map((f) => inline(f, t.id)).join("、") })), "個")}
<h2 id="chain">MVP：最長的一串</h2>
<p>這一串沒辦法同時做。沒有工期，只算個數；有了每個元件的大小之後，這裡會換成真正的關鍵路徑。</p>
<div class="chain">${longest.map((id) => `<a href="#f-${slug(id)}" class="${stageClassOfMilestone(featureMilestone.get(id))}"><b>${id}</b>${esc(features.get(id).name)}<small>${featureMilestone.get(id)}</small></a>`).join("<i>→</i>")}</div>
<h2 id="prereqs">MVP：每個功能要先有什麼</h2>
${blocksHtml((roadmap.sections.get("功能的前置") ?? []).filter((b) => b.type !== "table"), "dependencies")}
<div class="scroll"><table class="prereq"><thead><tr><th>里程碑</th><th>功能</th><th>要先有</th><th>理由</th><th>依據</th></tr></thead><tbody>${rows.map((p) => {
    const late = p.needs.filter((n) => features.has(n) && isLate(p.feature, n));
    return `<tr class="${late.length ? "late" : ""}"><td>${chip(featureMilestone.get(p.feature), stageClassOfMilestone(featureMilestone.get(p.feature)))}</td><td>${inline(p.feature, "dependencies")} ${esc(features.get(p.feature).name)}</td><td>${p.needs.length ? p.needs.map((n) => `${inline(n, p.feature)}${late.includes(n) ? '<span class="latemark">排在後面</span>' : ""}`).join("、") : '<span class="muted">不等別人</span>'}</td><td>${inline(p.why, p.feature)}</td><td>${inline(p.basis, p.feature)}</td></tr>`;
  }).join("")}</tbody></table></div>
<h2 id="reuse">P2、P3：誰被最多功能沿用</h2>
<p>擴充領域的功能在拆解時就寫明要重用哪些既有的功能。被沿用最多的排在 P2 的前面做，後面的才接得上。</p>
${barList(reuseTop.slice(0, 10).map((t) => ({ label: label(t.id), count: t.list.length, who: t.list.map((f) => inline(f, t.id)).join("、") })), "個")}
</section>`;
}

function architectureSection() {
  const s = architecture.sections;
  const intro = (s.get("") ?? []).filter((b) => b.type !== "heading");
  const total = asvs.reduce((n, r) => n + r.count, 0);
  return `<section id="architecture"><h1>架構</h1>
${blocksHtml(intro, "architecture")}
<h2>分層</h2>
${layerDiagram()}
<h2>邊界</h2>${blocksHtml((s.get("邊界") ?? []).filter((b) => b.type !== "table"), "architecture")}
${tableHtml({ headers: ["邊界", "通過的東西", "擋下什麼", "依據"], rows: architecture.boundaries }, "architecture")}
<h2 id="data-path">一筆外部資料走的路</h2>${blocksHtml((s.get("一筆外部資料走的路") ?? []).filter((b) => b.type !== "table").slice(0, 1), "architecture")}
<figure><div class="flow">${architecture.flow.map((r, i) => `<div class="step"><span class="msid">${i + 1}</span><b>${esc(r["步驟"])}</b><p>${inline(r["發生什麼"], "architecture")}</p><h4>留下什麼</h4><p>${inline(r["留下什麼"], "architecture")}</p><p class="note">${inline(r["依據"], "architecture")}</p></div>`).join('<i aria-hidden="true">→</i>')}</div>
<figcaption>由左到右是一筆資料從來源到畫面的六步。每一步下半寫它留下的紀錄：靠這些，一個值可以一路查回來源。</figcaption></figure>
${blocksHtml((s.get("一筆外部資料走的路") ?? []).filter((b) => b.type !== "table").slice(1), "architecture")}
<h2 id="security-layers">安全的幾層</h2>${blocksHtml((s.get("安全的幾層") ?? []).filter((b) => b.type !== "table"), "architecture")}
<div class="scroll"><table><thead><tr><th>層</th><th>做什麼</th><th>現況</th><th>依據</th></tr></thead><tbody>${architecture.security.map((r) => `<tr><td><b>${esc(r["層"])}</b></td><td>${inline(r["做什麼"], "architecture")}</td><td>${inline(r["現況"], "architecture")}</td><td>${inline(r["依據"], "architecture")}</td></tr>`).join("")}</tbody></table></div>
${asvs.length ? `<h3>ASVS 5.0 的 ${total} 條現在做到哪裡</h3><div class="stack" role="img" aria-label="ASVS 的現況">${asvs.map((r, i) => `<span class="seg g${i}" style="flex:${r.count}" title="${esc(r.name)}：${r.count} 條"><b>${r.count}</b></span>`).join("")}</div><ul class="legend">${asvs.map((r, i) => `<li><i class="g${i}"></i>${esc(r.name)} <b>${r.count}</b></li>`).join("")}</ul><p class="note">數字取自 <code>${ASVS}</code>〈總覽〉。這是照文件和程式做的自評，不是稽核。</p>` : ""}
</section>`;
}

function selectionSection() {
  const s = architecture.sections;
  const card = (r) => `<article class="card choice"><header><h3>${esc(r["題目"])}</h3>${stateDot(r["狀態"])}</header>
<p class="chosen">${inline(r["選了什麼"], "selection")}</p>
<dl><div><dt>沒選的</dt><dd>${r["沒選的"] ? inline(r["沒選的"], "selection") : '<span class="muted">沒有比較過別的</span>'}</dd></div>
<div><dt>為什麼</dt><dd>${inline(r["為什麼"], "selection")}</dd></div>
<div><dt>驗證到哪裡</dt><dd>${r["驗證到哪裡"] ? inline(r["驗證到哪裡"], "selection") : '<span class="muted">沒有紀錄</span>'}</dd></div>
${r["什麼時候重新看"] ? `<div><dt>什麼時候重新看</dt><dd>${inline(r["什麼時候重新看"], "selection")}</dd></div>` : ""}
<div><dt>依據</dt><dd>${inline(r["依據"], "selection")}</dd></div></dl>${talk(`選型#${r["題目"]}`, `選型：${r["題目"]}`)}</article>`;
  return `<section id="selection"><h1>選型</h1>
${blocksHtml((s.get("選型") ?? []).filter((b) => b.type !== "table"), "selection")}
<div class="scroll"><table class="compact"><thead><tr><th>題目</th><th>選了什麼</th><th>沒選的</th><th>狀態</th></tr></thead><tbody>${architecture.selection.map((r) => `<tr><td><b>${esc(r["題目"])}</b></td><td>${inline(r["選了什麼"], "selection")}</td><td>${inline(r["沒選的"], "selection")}</td><td>${stateDot(r["狀態"])}</td></tr>`).join("")}</tbody></table></div>
<h2>每一項的理由</h2>
<div class="grid2">${architecture.selection.map(card).join("\n")}</div>
<h2>還沒有 ADR 的</h2>${blocksHtml(s.get("還沒有 ADR 的"), "selection")}
<h2 id="adrs">決策紀錄全文</h2>
<p>smc-docs 的 ${adrs.length} 份 ADR，原文照登。smc-backend 自己的 ADR 在那個 repo。</p>
${adrs.map((a) => `<details class="adr" id="adr-${a.number}"><summary><span class="msid">ADR ${a.number}</span>${esc(a.title)}</summary><div class="adr-body">${blocksHtml(a.blocks, `ADR ${a.number}`, { shift: 2 })}</div></details>`).join("\n")}
</section>`;
}

function featuresSection() {
  const compOf = (id) => roadmap.components.filter((c) => c.features.includes(id));
  const options = (values, all) => `<option value="">${all}</option>${values.map((v) => `<option value="${esc(v)}">${esc(v)}</option>`).join("")}`;
  return `<section id="features"><h1>功能</h1>
${blocksHtml((featuresIntro ?? []).filter((b) => b.type !== "heading").slice(0, 2), "features")}
<div class="filters" id="feature-filters">
<label for="ff-text">找</label><input id="ff-text" type="search" placeholder="編號、名稱或子功能">
<label for="ff-phase">分期</label><select id="ff-phase">${options(PHASES, "全部")}</select>
<label for="ff-ms">里程碑</label><select id="ff-ms">${options(roadmap.milestones.map((m) => m.id), "全部")}</select>
<label for="ff-module">模組</label><select id="ff-module">${options(ordered.filter((n) => modules.get(n).areas.length), "全部")}</select>
<label for="ff-area">領域</label><select id="ff-area">${options(AREAS, "全部")}</select>
<span class="count" id="ff-count"></span></div>
<div class="scroll"><table class="features" id="feature-table"><thead><tr><th>編號</th><th>功能</th><th>子功能</th><th>模組</th><th>里程碑</th><th>元件</th><th>沿用</th><th>備註</th></tr></thead><tbody>
${[...features.values()].map((f) => {
    const ms = featureMilestone.get(f.id);
    const comps = compOf(f.id);
    return `<tr id="f-${slug(f.id)}" data-phase="${f.phase}" data-ms="${ms}" data-module="${f.module}" data-area="${f.area}"><td><b>${f.id}</b></td><td>${esc(f.name)}</td><td>${inline(f.sub, null)}</td><td><a href="#mod-${f.module}"><code>${f.module}</code></a></td><td><a class="chip ${stageClassOfMilestone(ms)}" href="#m-${slug(ms)}">${ms}</a></td><td>${comps.map((c) => `<a href="#c-${slug(c.code)}">${esc(c.name)}</a>`).join("、")}</td><td>${f.reuse.map((r) => (features.has(r) ? inline(r, f.id) : esc(r))).join("、")}</td><td>${inline(f.note, null)}</td></tr>`;
  }).join("\n")}
</tbody></table></div></section>`;
}

function modulesSection() {
  return `<section id="modules"><h1>模組</h1>
${blocksHtml((modulesIntro ?? []).filter((b) => b.type !== "heading"), "modules")}
<div class="grid3">${ordered.map((name) => {
    const m = modules.get(name);
    const counts = PHASES.map((p) => countBy(name, p));
    const comps = roadmap.components.filter((c) => c.module === name);
    return `<article class="card module" id="mod-${name}"><header><h3><code>${name}</code></h3>${chip(m.state, m.state === "有骨架" ? "ok" : "none")}</header>
<p>${inline(m.duty, name)}</p>
<p class="counts">${m.areas.length ? PHASES.map((p, i) => `<span><b>${counts[i]}</b> ${p}</span>`).join("") : '<span class="muted">功能還沒拆</span>'}</p>
<dl><div><dt>需要</dt><dd>${m.needs.length ? m.needs.map((n) => (n.name === "全部" ? "全部（只讀）" : `<a href="#mod-${n.name}"><code>${n.name}</code></a>${n.decided ? "（已定）" : ""}`)).join("、") : '<span class="muted">—</span>'}</dd></div>
<div><dt>被誰需要</dt><dd>${neededBy.get(name).length ? neededBy.get(name).map((n) => `<a href="#mod-${n}"><code>${n}</code></a>`).join("、") : '<span class="muted">—</span>'}</dd></div>
${comps.length ? `<div><dt>MVP 的元件</dt><dd>${comps.map((c) => `<a href="#c-${slug(c.code)}">${esc(c.name)}</a>`).join("、")}</dd></div>` : ""}</dl>
${m.note ? `<p class="note">${inline(m.note, name)}</p>` : ""}</article>`;
  }).join("\n")}</div>
${modulesUsage.length ? `<h2>這張表怎麼用</h2>${blocksHtml(modulesUsage, "modules")}` : ""}
</section>`;
}

function pageArticle(p) {
  const c = componentOf.get(p.code);
  const open = p.questions.filter((q) => !q.decision);
  const blocking = open.filter((q) => q.blocks.startsWith("規格"));
  const section = (title) => p.sections.get(title) ?? [];
  const entities = [...sectionsAt(section("資料模型"), 3)];
  const word = (p.head["關鍵字"] ?? "").trim();
  const mentioned = word ? [...features.values()].filter((f) => !c.features.includes(f.id) && (f.sub.includes(word) || f.name.includes(word))) : [];
  const about = (title) => talk(`${p.code}#${title}`, `${p.title}：${title}`, { kind: "section" });
  const plain = (title) => `<h3>${title}</h3>${blocksHtml(section(title), p.code)}${about(title)}`;
  return `<article class="page" id="c-${slug(p.code)}" data-code="${esc(p.code)}">
<header class="page-head"><p class="eyebrow">元件頁 · <code>${esc(p.file)}</code></p><h2>${esc(p.title)}</h2>
<dl class="version"><div><dt>代碼</dt><dd><code>${esc(p.code)}</code></dd></div><div><dt>模組</dt><dd><a href="#mod-${c.module}"><code>${c.module}</code></a></dd></div><div><dt>里程碑</dt><dd>${inline(p.head["里程碑"], p.code)}</dd></div><div><dt>涵蓋的功能</dt><dd>${inline(p.head["涵蓋的功能"], p.code)}</dd></div><div><dt>狀態</dt><dd>${stateDot(p.head["狀態"])}</dd></div><div><dt>規格</dt><dd>${p.head["規格"] ? inline(p.head["規格"], p.code) : '<span class="muted">還沒有</span>'}</dd></div></dl>
<p class="gate ${blocking.length ? "warn" : "ok"}">${blocking.length ? `還有 ${blocking.length} 題擋住規格：${blocking.map((q) => inline(q.id, p.code)).join("、")}` : "擋住規格的題目都定了，可以轉成規格"}</p></header>
${blocksHtml(p.lead, p.code)}
${plain("誰用、用它決定什麼")}
<h3>看得到和做得到的事</h3>
<div class="scroll"><table><thead><tr><th>編號</th><th>事情</th><th>誰</th><th>功能</th><th>里程碑</th></tr></thead><tbody>${p.capabilities.map((k) => `<tr id="k-${slug(k.id)}"><td><b>${k.id}</b></td><td>${inline(k.text, k.id)}</td><td>${esc(k.who)}</td><td>${k.features.map((f) => inline(f, k.id)).join("、")}</td><td>${inline(k.milestone, k.id)}</td></tr>${talkRow(k.id, `${k.id} ${k.text}`, 5)}`).join("")}</tbody></table></div>${about("看得到和做得到的事")}
<h3>資料模型</h3>${blocksHtml(entities[0]?.[1] ?? [], p.code)}
<div class="grid2">${entities.slice(1).map(([title, body]) => {
    const name = (/`([^`]+)`/.exec(title) ?? [])[1];
    return `<div class="entity"><h4>${inline(title, p.code)}</h4>${blocksHtml(body, p.code)}${name ? talk(name, title) : ""}</div>`;
  }).join("")}</div>${about("資料模型")}
<h3>資料來源</h3>${blocksHtml(section("資料來源").filter((b) => b.type !== "table"), p.code)}
<div class="scroll"><table><thead><tr>${p.sourceHeaders.map((h) => `<th>${esc(h)}</th>`).join("")}</tr></thead><tbody>${p.sources.map((src) => `<tr id="s-${slug(src.id)}">${p.sourceHeaders.map((h, k) => (k === 0 ? `<td class="nw"><b>${esc(src.row[h])}</b></td>` : `<td>${inline(src.row[h], src.id)}</td>`)).join("")}</tr>${talkRow(src.id, `${src.id} ${src.what}`, p.sourceHeaders.length)}`).join("")}</tbody></table></div>${about("資料來源")}
<h3>需要與提供</h3>${blocksHtml(section("需要與提供"), p.code)}${about("需要與提供")}
${mentioned.length ? `<p class="note">功能清單裡寫到「${esc(word)}」的其他功能有 ${mentioned.length} 個，它們都會用到這個元件：</p><div class="fchips">${mentioned.map((f) => featureChip(f.id, p.code)).join("")}</div>` : ""}
${plain("權限與資料範圍")}
${plain("用詞")}
${plain("已經定的事")}
<h3>要決定的事</h3>
<p>${open.length} 題還沒定。每一題的選項和結論欄在<a href="#questions">要決定的事</a>那一節。</p>
<div class="scroll"><table><thead><tr><th>編號</th><th>題目</th><th>找誰</th><th>擋住</th><th>建議</th><th>決定</th></tr></thead><tbody>${p.questions.map((q) => `<tr><td><a href="#q-${slug(q.id)}"><b>${q.id}</b></a></td><td>${codeOnly(q.title)}</td><td>${esc(q.audience.join("、"))}</td><td>${chip(q.blocks, q.blocks.startsWith("規格") ? "warn" : "none")}</td><td>${inline(q.advice.split("。")[0], q.id)}</td><td>${q.decision ? inline(q.decision, q.id) : '<span class="muted">還沒</span>'}</td></tr>`).join("")}</tbody></table></div>
${plain("不做的事")}
<h3>決定紀錄</h3>
${p.decisions.length ? `<div class="scroll"><table><thead><tr><th>編號</th><th>日期</th><th>題目</th><th>決定</th><th>誰決定</th><th>沒選的</th></tr></thead><tbody>${p.decisions.map((d) => `<tr id="d-${slug(d.id)}"><td><b>${d.id}</b></td><td>${esc(d.date)}</td><td>${inline(d.question, d.id)}</td><td>${inline(d.decision, d.id)}</td><td>${esc(d.by)}</td><td>${inline(d.rejected, d.id)}</td></tr>`).join("")}</tbody></table></div>` : `<p class="muted">還沒有。討論的結論先存成 <code>${DISCUSSIONS}/</code> 的紀錄；寫回這一頁時，在這裡加一列。</p>`}
${talkAdd(p.code)}
</article>`;
}

// A component whose page is not written yet: what the feature list and the roadmap already say about it
function stubArticle(c) {
  const own = new Set(c.features);
  const waiting = [...new Set(c.features.flatMap((f) => waiters.get(f) ?? []))].filter((f) => !own.has(f)).sort();
  const bases = [...new Set(c.features.flatMap((f) => (needsOf.get(f)?.needs ?? []).filter((n) => n.startsWith("BASE-"))))].sort();
  const issues = roadmap.issues.filter((x) => c.features.some((f) => x.about.includes(f)));
  const sheet = PAGE_SECTIONS.filter((t) => !["要決定的事", "決定紀錄", "用詞", "已經定的事"].includes(t));
  return `<article class="page stub" id="c-${slug(c.code)}" data-code="${esc(c.code)}">
<header class="page-head"><p class="eyebrow">元件 · 元件頁還沒寫</p><h2>${esc(c.name)}</h2>
<dl class="version"><div><dt>代碼</dt><dd><code>${esc(c.code)}</code></dd></div><div><dt>模組</dt><dd><a href="#mod-${c.module}"><code>${c.module}</code></a></dd></div><div><dt>里程碑</dt><dd>${inline(c.milestone, c.code)}</dd></div><div><dt>涵蓋的功能</dt><dd>${inline(c.featuresText, c.code)}</dd></div></dl>
<p class="gate none">這一頁還沒寫。下面是功能清單和路線圖已經知道的事，寫的時候從這裡開始，章節照 <code>${PAGE_RULES}</code>。</p></header>
<div class="scroll"><table><thead><tr><th>功能</th><th>子功能</th><th>要先有</th><th>理由</th></tr></thead><tbody>${c.features.map((f) => {
    const p = needsOf.get(f);
    return `<tr><td>${inline(f, c.code)} ${esc(features.get(f).name)}</td><td>${inline(features.get(f).sub, null)}</td><td>${p?.needs.length ? p.needs.map((n) => inline(n, c.code)).join("、") : '<span class="muted">不等別人</span>'}</td><td>${inline(p?.why ?? "", c.code)}</td></tr>${talkRow(f, `${f} ${features.get(f).name}`, 4)}`;
  }).join("")}</tbody></table></div>
<dl class="stubfacts"><div><dt>誰在等它</dt><dd>${waiting.length ? waiting.map((f) => featureChip(f, c.code)).join("") : '<span class="muted">MVP 裡沒有功能直接等它</span>'}</dd></div>
${bases.length ? `<div><dt>要先備好的地基</dt><dd>${bases.map((b) => `${inline(b, c.code)} ${esc(baseOf.get(b).name)}`).join("、")}</dd></div>` : ""}
${issues.length ? `<div><dt>要先決定</dt><dd class="lines">${issues.map((x) => `<div>${inline(x.id, c.code)} <span>${codeOnly(x.title)}</span></div>`).join("")}</dd></div>` : ""}</dl>
<div class="sheets"><h3>討論用的表</h3>
<p class="note">這一頁還沒寫，所以討論時照元件頁的章節記：每一節寫談出來的結論，沒談到的留空。匯出之後就是寫這一頁的材料。</p>
${sheet.map((t) => `<div class="sheet"><h4>${t}</h4><p class="muted">${inline(sectionHint.get(t) ?? "", null)}</p>${talk(`${c.code}#${t}`, `${c.name}：${t}`, { kind: "section" })}</div>`).join("\n")}</div>
${talkAdd(c.code)}
</article>`;
}

function componentsSection() {
  return `<section id="components"><h1>元件</h1>
${blocksHtml((roadmap.sections.get("元件") ?? []).filter((b) => b.type !== "table"), "components")}
<div class="scroll"><table><thead><tr><th>元件</th><th>代碼</th><th>模組</th><th>里程碑</th><th>功能</th><th>元件頁</th></tr></thead><tbody>${roadmap.components.map((c) => {
    const p = pageOf.get(c.code);
    return `<tr><td><a href="#c-${slug(c.code)}"><b>${esc(c.name)}</b></a></td><td><code>${c.code}</code></td><td><a href="#mod-${c.module}"><code>${c.module}</code></a></td><td>${inline(c.milestone, c.code)}</td><td>${inline(c.featuresText, c.code)}</td><td>${p ? `${stateDot(p.head["狀態"])}，${p.questions.filter((q) => !q.decision).length} 題沒定` : '<span class="muted">還沒寫</span>'}</td></tr>`;
  }).join("")}</tbody></table></div>
<p class="note">每一頁的章節固定，寫法在 <code>${PAGE_RULES}</code>。</p>
${roadmap.components.map((c) => (pageOf.has(c.code) ? pageArticle(pageOf.get(c.code)) : stubArticle(c))).join("\n")}
</section>`;
}

function questionsSection() {
  const items = [
    ...allQuestions.map((q) => ({ id: q.id, kind: "q", page: q.page, title: q.title, audience: q.audience, blocks: q.blocks, source: q.source, options: q.options, advice: q.advice, decision: q.decision })),
    ...roadmap.issues.filter((x) => x.state === "待定").map((x) => ({ id: x.id, kind: "x", page: "", title: x.title, audience: ["排路線圖的人"], blocks: "路線圖", source: `涉及 ${x.about}`, options: (splitMarks(x.options) ?? [x.options]).map((o) => o.replace(/^[①-⑨]\s*/, "")), advice: x.advice, decision: "" })),
  ];
  for (const o of records.questions) items.push({ id: o.id, kind: "o", page: "", title: o.title, audience: ["專案的待決清單"], blocks: "", source: "", options: [], advice: o.advice, decision: "", when: o.when, stops: o.blocks });
  const groups = [...new Set(items.flatMap((i) => i.audience))];
  const count = (a) => items.filter((i) => i.audience.includes(a) && !i.decision).length;
  return `<section id="questions"><h1>要決定的事</h1>
<p class="lead">${items.filter((i) => !i.decision).length} 題還沒定：元件頁的 ${openQuestions.length} 題，路線圖的 ${roadmap.issues.filter((x) => x.state === "待定").length} 題${records.questions.length ? `，專案待決清單的 ${records.questions.length} 題` : ""}。和一群人討論時，只留他們的題目；點選項、寫下結論，再到<a href="#records">討論紀錄</a>匯出。</p>
<div class="filters" id="question-filters"><span class="filter-label">找誰</span>
<button type="button" class="pill on" data-audience="">全部 <b>${items.filter((i) => !i.decision).length}</b></button>
${groups.map((g) => `<button type="button" class="pill" data-audience="${esc(g)}">${esc(g)} <b>${count(g)}</b></button>`).join("")}
<label class="check"><input type="checkbox" id="qf-blocking"> 只看擋住規格的</label></div>
<div id="question-list">
${items.map((q) => {
    const name = esc(bare(`${q.id} ${q.title}`));
    // a recommendation that opens with the number of one of the options can be taken with one click
    const named = q.kind === "q" && !q.decision ? Number((/^\s*(\d+)(?=[，。、：；,.\s]|$)/.exec(q.advice ?? "") ?? [])[1]) : 0;
    const advised = named >= 1 && named <= q.options.length ? String(named) : "";
    return `<article class="card question" id="${q.kind}-${q.kind === "x" ? `ask-${slug(q.id)}` : slug(q.id)}" data-talk="${q.id}" data-label="${name}" data-id="${q.id}" data-page="${q.page}"${advised ? ` data-advised="${advised}"` : ""} data-audience="${esc(q.audience.join("|"))}" data-blocking="${q.blocks.startsWith("規格") ? "1" : ""}">
<header><span class="msid">${q.kind === "x" ? `<a href="#x-${slug(q.id)}">${q.id}</a>` : q.id}</span><h3${q.kind === "o" ? ' class="long"' : ""}>${q.kind === "o" ? inline(q.title, q.id) : codeOnly(q.title)}</h3>${q.blocks ? chip(`擋住：${q.blocks}`, q.blocks.startsWith("規格") ? "warn" : "none") : ""}</header>
<p class="meta">${q.kind === "o" ? `什麼時候要答：${inline(q.when, q.id)}　·　擋住：${inline(q.stops, q.id)}` : `找誰：${esc(q.audience.join("、"))}${q.source ? `　·　來源：${inline(q.source, q.id)}` : ""}`}</p>
${q.decision ? `<p class="decided">已經定了：${inline(q.decision, q.id)}</p>` : ""}${priorHtml(q.id)}
<fieldset><legend>選項</legend>
${q.options.length ? q.options.map((o, i) => `<label class="option"><input type="radio" class="talk-option" name="opt-${q.id}" value="${i + 1}" id="opt-${slug(q.id)}-${i + 1}"><span><b>${i + 1}</b>${inline(o, q.id)}</span></label>`).join("") : `<p class="muted">${q.kind === "o" ? "這一題沒有列選項：同意就是照下面的建議做。" : "這一題要的是數字或事實，寫在下面。"}</p>`}
</fieldset>
<p class="advice"><b>建議</b>${q.advice && q.advice !== "—" ? inline(q.advice, q.id) : "沒有"}</p>
<div class="talk-edit"><span class="talk-tag">結論</span>${advised ? `<button type="button" class="talk-advise" aria-label="${name}：照建議，選 ${advised}">照建議</button>` : ""}<select class="talk-verdict" aria-label="${name}：沒有選的時候"><option value="">${q.options.length ? "照上面點的" : "還沒談"}</option>${(q.kind === "o" ? VERDICTS : ["延後", "還要再問", "記下"]).map((v) => `<option>${v}</option>`).join("")}</select><textarea class="talk-text" id="note-${slug(q.id)}" rows="2" placeholder="備註或另外的答案" aria-label="${name}：備註"></textarea></div>
</article>`;
  }).join("\n")}
</div>
</section>`;
}

// A table of the records: a row that starts with a number can be linked to
function recordTableHtml(table, owner, anchor) {
  const body = table.rows.map((r) => {
    const first = r[table.headers[0]] ?? "";
    const id = /^[DOT]-\d+$/.test(first) ? first : "";
    return `<tr${id && anchor ? ` id="${anchor}-${slug(id)}"` : ""}>${table.headers.map((h, k) => `<td${k === 0 ? ' class="nw"' : ""}>${k === 0 && id ? `<b>${id}</b>` : inline(r[h], id || owner)}</td>`).join("")}</tr>`;
  }).join("");
  return `<div class="scroll"><table class="records"><thead><tr>${table.headers.map((h) => `<th>${esc(h)}</th>`).join("")}</tr></thead><tbody>${body}</tbody></table></div>`;
}
const recordDocHtml = (doc, owner, anchor, shift = 1) => doc.blocks.filter((b) => !(b.type === "heading" && b.level === 1)).map((b) => (b.type === "table" ? recordTableHtml(b, owner, anchor) : blocksHtml([b], owner, { shift }))).join("\n");
const rowFilter = (id, scope, hint) => `<div class="filters"><label for="${id}">找</label><input id="${id}" type="search" data-rows="${scope}" placeholder="${hint}"><span class="count"></span></div>`;

function decisionsSection() {
  if (!records.decisions) return "";
  const rows = records.decisions.blocks.filter((b) => b.type === "table").flatMap((t) => t.rows).filter((r) => /^D-\d+$/.test(r["ID"] ?? ""));
  const by = (word) => rows.filter((r) => (r["狀態"] ?? "").startsWith(word)).length;
  return `<section id="decisions"><h1>決定</h1>
<p class="lead">這個專案到現在記下的 ${rows.length} 個決定，照主題排。狀態開頭是「已定」的 ${by("已定")} 個，「方向」${by("方向")} 個，「建議」${by("建議")} 個；「建議」是提出來、還沒有明確確認的，核定的方式是合併對應的 PR 或在這一頁寫下結論。</p>
${rowFilter("dx-text", "#decision-doc", "編號或內容，例如 D-52、PostgreSQL")}
<div id="decision-doc">${recordDocHtml(records.decisions, "decisions", "dec")}</div>
</section>`;
}

function progressSection() {
  if (!records.progress && !records.tuning) return "";
  return `<section id="progress"><h1>進度與紀錄</h1>
<p class="lead">做到哪裡、每一步驗證了什麼。這一節來自專案的建置紀錄，不在 smc-docs 裡。</p>
${records.progress ? `<h2 id="progress-doc">進度</h2>${recordDocHtml(records.progress, "progress", "", 1)}` : ""}
${records.tuning ? `<h2 id="tuning">調教紀錄</h2>
<p>每一次修改做了什麼、為什麼、怎麼驗證的，共 ${records.tuning.blocks.filter((b) => b.type === "table").flatMap((t) => t.rows).length} 筆。很長，所以先收起來；用搜尋找編號或關鍵字。</p>
${rowFilter("tx-text", "#tuning-doc", "編號或內容，例如 T-107、Testcontainers")}
<details class="adr" id="tuning-box"><summary>打開全部</summary><div class="adr-body" id="tuning-doc">${recordDocHtml(records.tuning, "tuning", "tun", 2)}</div></details>` : ""}
</section>`;
}

// Every other document: the files of this repo that have no section of their own, and the other files of the records
function librarySection() {
  const group = (path) => (path.includes("/") ? path.split("/")[0] : "根目錄");
  const names = { 根目錄: "共用的規則", product: "產品", docs: "架構、資料與流程", domains: "模組與元件", contracts: "API 契約", security: "安全", design: "設計系統", specs: "規格", discussions: "討論紀錄", scripts: "建置說明" };
  const entry = (path, blocks, id, where) => {
    const title = blocks.find((b) => b.type === "heading" && b.level === 1)?.text ?? "";
    return `<details class="adr doc" id="${id}"><summary><span class="msid">${esc(where)}</span>${inline(title, null)}</summary><div class="adr-body">${blocksHtml(blocks.filter((b) => !(b.type === "heading" && b.level === 1)), path, { shift: 2 })}</div></details>`;
  };
  const groups = new Map();
  for (const path of library) groups.set(group(path), [...(groups.get(group(path)) ?? []), path]);
  return `<section id="library"><h1>文件庫</h1>
<p class="lead">smc-docs 裡其餘的 ${library.length} 份文件，原文照登：規則、慣例、安全設計、設計系統的元件、流程說明。前面各節引用到的檔名都連到這裡。</p>
${[...groups].map(([g, paths]) => `<h2>${names[g] ?? g}</h2>
${paths.map((path) => entry(path, parseBlocks(read(path)), `doc-${fileSlug(path)}`, path)).join("\n")}`).join("\n")}
${records.others.length ? `<h2>專案的其他紀錄</h2>
<p>來自建置紀錄的資料夾，不在 smc-docs 裡。</p>
${records.others.map((d) => entry(`紀錄 ${d.file}`, d.blocks, `rec-doc-${fileSlug(d.file)}`, d.file)).join("\n")}` : ""}
</section>`;
}

// What discussions concluded: the draft of this browser, and the records already in the repo
function recordsSection() {
  const place = (id) => (talkPlaces.has(id) ? `#talk-${talkPlaces.get(id)}` : allQuestions.some((q) => q.id === id) ? `#q-${slug(id)}` : issueOf.has(id) ? `#x-ask-${slug(id)}` : recordQuestions.has(id) ? `#o-${slug(id)}` : "");
  const item = (id) => (place(id) ? `<a href="${place(id)}"><code>${esc(id)}</code></a>` : `<code>${esc(id)}</code>`);
  const notes = discussions.flatMap((d) => d.notes.map((r) => ({ ...r, name: d.name })));
  const added = discussions.flatMap((d) => d.added.map((a) => ({ ...a, name: d.name })));
  const open = [...notes, ...added].filter((r) => !r.done);
  const row = (r) => `<tr><td class="nw">${r.target ? item(r.target) : `<code>${esc(r.owner)}</code> ${esc(r.kind)}`}</td><td class="nw"><b>${esc(r.verdict ?? "新增")}</b></td><td>${textHtml(r.text, null)}</td><td>${esc(r.who)}</td><td class="nw">${esc(r.date)}</td><td>${r.done ? textHtml(r.done, null) : '<span class="state warn"><i></i>還沒寫回</span>'}</td></tr>`;
  const table = (rows) => `<div class="scroll"><table><thead><tr><th>項目</th><th>結論</th><th>內容</th><th>和誰談</th><th>日期</th><th>處理</th></tr></thead><tbody>${rows.map(row).join("")}</tbody></table></div>`;
  return `<section id="records"><h1>討論紀錄</h1>
<p class="lead">每一項底下的結論欄，討論時直接填。填的內容先留在這個瀏覽器；談完把它存成一份討論紀錄放進 repo，下次產生這一頁時，結論就出現在原本那一項底下。</p>
<h2 id="draft">這次的討論</h2>
<div class="filters" id="rec-tools"><label for="rec-tag">檔名代稱</label><input id="rec-tag" type="text" size="12" placeholder="network" aria-describedby="rec-where">
<button type="button" class="primary" id="rec-copy">複製</button><button type="button" id="rec-save" hidden>存成檔案</button>
<label class="filebtn">匯入檔案<input type="file" id="rec-file" accept=".md,.txt,text/markdown,text/plain"></label><button type="button" id="rec-paste">貼上匯入</button>
<button type="button" id="rec-clear">清掉這次填的</button><span class="count" id="rec-status" role="status"></span></div>
<p class="note" id="rec-where"></p>
<ol id="rec-list" class="rec-list"></ol>
<textarea id="rec-out" rows="12" readonly aria-label="這次討論的紀錄"></textarea>
<textarea id="rec-in" rows="6" hidden aria-label="要匯入的討論紀錄" placeholder="把一份討論紀錄的內容貼在這裡，再按一次「貼上匯入」"></textarea>
<ul class="rec-notes">
<li>一場討論存成一個檔案：<code>${DISCUSSIONS}/日期-代稱.md</code>。格式在 <code>${DISCUSSIONS}/README.md</code>，這裡產生的就是那個格式。</li>
<li>存好、放進 repo 之後按「清掉這次填的」，下一場從空的開始，同一筆結論才不會匯出兩次。</li>
<li>${ARTIFACT ? "這一份放在 Claude 的頁面上：草稿另外存在這個頁面自己的資料庫，只有擁有者讀得到，換一台裝置打開還在，Claude 也讀得到。" : "草稿只存在這個瀏覽器，不會送到任何地方；換一台電腦或清掉瀏覽器的資料就沒有了，所以談完就存檔。"}</li>
<li>公司的實際資料（系統名稱、主機、位址、人名）只填在公司電腦上產生的那一份。</li>
</ul>
<h2 id="rec-repo">已經進 repo 的紀錄</h2>
${discussions.length ? `<p>${discussions.length} 份紀錄，${notes.length} 筆結論、${added.length} 筆新增的項目；其中 ${open.length} 筆還沒寫回設計。</p>
<div class="scroll"><table><thead><tr><th>檔案</th><th>標題</th><th>結論</th><th>新增</th><th>還沒寫回</th></tr></thead><tbody>${discussions.map((d) => `<tr id="rec-${slug(d.name)}"><td class="nw"><code>${esc(d.file)}</code></td><td>${esc(d.title)}</td><td>${d.notes.length}</td><td>${d.added.length}</td><td>${[...d.notes, ...d.added].filter((r) => !r.done).length}</td></tr>`).join("")}</tbody></table></div>
<h3>還沒寫回設計的</h3>${open.length ? table(open) : '<p class="muted">都寫回了。</p>'}
<details class="adr"><summary>全部的結論</summary><div class="adr-body">${table([...notes, ...added])}</div></details>` : `<p class="muted">還沒有。第一場討論存進 <code>${DISCUSSIONS}/</code> 之後，這裡會列出每一場，以及哪些結論還沒寫回元件頁、路線圖或規則。</p>`}
</section>`;
}

function indexSection() {
  const rows = [];
  const add = (id, kind, name, href) => rows.push({ id, kind, name, href });
  for (const m of roadmap.milestones) add(m.id, "里程碑", m.name, `#m-${slug(m.id)}`);
  for (const b of roadmap.bases) add(b.id, "地基", b.name, `#b-${slug(b.id)}`);
  for (const x of roadmap.issues) add(x.id, "排序的問題", x.title, `#x-${slug(x.id)}`);
  for (const p of pages) {
    for (const k of p.capabilities) add(k.id, "元件頁的一件事", k.text, `#k-${slug(k.id)}`);
    for (const q of p.questions) add(q.id, "要決定的事", q.title, `#q-${slug(q.id)}`);
    for (const d of p.decisions) add(d.id, "決定", d.decision, `#d-${slug(d.id)}`);
  }
  for (const f of features.values()) add(f.id, "功能", f.name, `#f-${slug(f.id)}`);
  for (const p of pages) for (const src of p.sources) add(src.id, "資料來源", src.what, `#s-${slug(src.id)}`);
  for (const [id, r] of recordIds) add(id, id.startsWith("D") ? "專案的決定" : id.startsWith("O") ? "專案的待決" : "調教紀錄", r.tip.slice(id.length + 1), r.href);
  // the rules this page cites, and the rules those cite in turn: a number in the table below always has a row to go to
  const used = new Set([...mentions.keys()].filter((id) => rules.has(id)));
  for (let grew = true; grew; ) {
    grew = false;
    for (const id of [...used]) {
      for (const cited of idsIn(rules.get(id).text, /\b(?:AUTHZ|DC|SEC|API|LOG)-\d{1,3}\b/g)) {
        if (!rules.has(cited) || cited === id) continue;
        mention(cited, id);
        if (!used.has(cited)) grew = used.add(cited) && true;
      }
    }
  }
  const allRules = [...rules.keys()].sort((a, b) => a.localeCompare(b, "en", { numeric: true }));
  const places = { roadmap: "路線圖", dependencies: "相依", architecture: "架構", selection: "選型", components: "元件", modules: "模組", decisions: "決定", progress: "進度", tuning: "調教紀錄" };
  const link = (o) => {
    const t = target(o);
    if (t) return `<a class="ref" href="${t.href}" title="${esc(bare(t.tip))}">${o}</a>`;
    if (places[o]) return `<a href="#${o}">${places[o]}</a>`;
    if (filePlace.has(o)) return `<a href="${filePlace.get(o)}"><code>${esc(o)}</code></a>`;
    if (modules.has(o)) return `<a href="#mod-${o}"><code>${o}</code></a>`;
    const page = pageOf.get(o);
    return page ? `<a href="#c-${slug(o)}">${esc(page.title)}</a>` : "";
  };
  const who = (id) => [...(mentions.get(id) ?? [])].sort().map(link).filter(Boolean).join("、");
  return `<section id="index"><h1>編號索引</h1>
<p class="lead">這一份裡每一個編號、它是什麼、誰提到它。要知道改一個東西會動到誰，從這裡查。</p>
<div class="filters"><label for="ix-text">找</label><input id="ix-text" type="search" placeholder="編號或名稱"><span class="count" id="ix-count"></span></div>
<div class="scroll"><table id="index-table"><thead><tr><th>編號</th><th>種類</th><th>名稱</th><th>誰提到它</th></tr></thead><tbody>
${rows.map((r) => `<tr><td><a href="${r.href}"><b>${r.id}</b></a></td><td>${r.kind}</td><td>${codeOnly(r.name)}</td><td>${who(r.id)}</td></tr>`).join("\n")}
</tbody></table></div>
<h2 id="rules">規則</h2>
<p>smc-docs 寫下的 ${allRules.length} 條規則，照登；其中 ${used.size} 條在這一份的其他地方被引用到。原文和前後文在各自的檔案（<a href="#library">文件庫</a>）。</p>
${rowFilter("rx-text", "#rule-table", "編號或內容，例如 DC-33、稽核")}
<div class="scroll"><table id="rule-table"><thead><tr><th>編號</th><th>規則</th><th>在哪裡</th><th>誰提到它</th></tr></thead><tbody>
${allRules.map((id) => `<tr id="r-${slug(id)}"><td><b>${id}</b></td><td>${inline(rules.get(id).text, null)}</td><td>${inline(`\`${rules.get(id).file}\``, null)}</td><td>${who(id)}</td></tr>`).join("\n")}
</tbody></table></div></section>`;
}

// ---- the page ------------------------------------------------------------------------------------------------

function css() {
  const t = readTokens();
  const vars = (o) => Object.entries(o).map(([k, v]) => `--${k}:${v};`).join("");
  return `
/* The theme comes from design/tokens.json: surfaces and lines by layer, one accent for what can be clicked, status
   colors for states, chart colors for the five stages. Layout: a fixed list of sections on the left, one column of
   reading on the right. */
:root{${vars(t.themed.light)}${vars(t.plain)}--sans:${t.sans};--mono:${t.mono};color-scheme:light}
@media (prefers-color-scheme:dark){:root:not([data-theme="light"]){${vars(t.themed.dark)}color-scheme:dark}}
:root[data-theme="dark"]{${vars(t.themed.dark)}color-scheme:dark}
*{box-sizing:border-box}
html{scroll-behavior:smooth;scroll-padding-top:16px}
@media (prefers-reduced-motion:reduce){html{scroll-behavior:auto}}
body{margin:0;background:var(--surface-page);color:var(--text-primary);font:400 14px/22px var(--sans);-webkit-text-size-adjust:100%}
a{color:var(--accent);text-decoration:none}a:hover{text-decoration:underline}
a:focus-visible,button:focus-visible,input:focus-visible,select:focus-visible,textarea:focus-visible,summary:focus-visible{outline:2px solid var(--accent);outline-offset:2px;border-radius:var(--radius-xs)}
code,pre{font-family:var(--mono);font-size:13px}
code{background:var(--surface-raised);border-radius:var(--radius-xs);padding:1px 4px}
pre{background:var(--surface-raised);border-radius:var(--radius-md);padding:12px;overflow-x:auto}pre code{background:none;padding:0}
h1,h2,h3,h4{text-wrap:balance;margin:0}
h1{font:600 22px/30px var(--sans);margin-bottom:8px}
h2{font:600 18px/26px var(--sans);margin:32px 0 10px}
h3{font:600 15px/22px var(--sans);margin:24px 0 8px}
h4{font:600 12px/16px var(--sans);color:var(--text-muted);margin:14px 0 6px}
p{margin:0 0 10px;max-width:74ch}ul,ol{margin:0 0 10px;padding-left:22px;max-width:74ch}li{margin:2px 0}
.app{display:grid;grid-template-columns:232px minmax(0,1fr);min-height:100%}
nav.side{background:var(--surface-sidebar);border-right:1px solid var(--line);padding:20px 12px;position:sticky;top:0;height:100vh;overflow-y:auto}
nav.side .brand{font:600 15px/22px var(--sans);padding:0 10px 4px}nav.side .sub{color:var(--text-muted);font-size:12px;line-height:18px;padding:0 10px 14px}
nav.side a{display:flex;justify-content:space-between;gap:8px;color:var(--text-secondary);padding:6px 10px;border-radius:var(--radius-md)}
nav.side a:hover{background:var(--surface-raised);text-decoration:none}
nav.side a.here{background:var(--surface-selected);color:var(--text-primary);font-weight:600}
nav.side a b{font:600 12px/22px var(--sans);color:var(--text-muted);font-variant-numeric:tabular-nums}
nav.side .group{font:400 11px/16px var(--sans);color:var(--text-muted);padding:14px 10px 4px}
main{padding:28px 32px 80px;max-width:1220px;min-width:0}
section{padding-bottom:36px;margin-bottom:36px;border-bottom:1px solid var(--line)}section:last-of-type{border-bottom:0}
.eyebrow{font:400 12px/18px var(--sans);color:var(--text-muted);margin:0 0 2px}
.lead{font-size:15px;line-height:24px;color:var(--text-secondary);max-width:78ch}
.note{color:var(--text-muted);font-size:13px;line-height:20px}.muted{color:var(--text-muted)}
.scroll{overflow-x:auto;margin:0 0 14px}
table{border-collapse:collapse;width:100%;background:var(--surface-panel);border:1px solid var(--line);border-radius:var(--radius-lg);font-size:13px;line-height:20px}
th,td{text-align:left;vertical-align:top;padding:8px 10px;border-bottom:1px solid var(--line)}tbody tr:last-child td,tbody tr:last-child th{border-bottom:0}
thead th{font:600 12px/16px var(--sans);color:var(--text-muted);white-space:nowrap;background:var(--surface-panel)}
td b{font-weight:600;white-space:nowrap}td.nw{white-space:nowrap}
table.features td:nth-child(3){min-width:260px}table.features td:nth-child(2){min-width:120px}
.ref{font-family:var(--mono);font-size:12.5px;white-space:nowrap}
.chip{display:inline-flex;align-items:center;font:600 12px/16px var(--sans);padding:2px 8px;border-radius:var(--radius-full);border:1px solid var(--line-strong);color:var(--text-secondary);white-space:nowrap;vertical-align:1px}
.chip.s1,.chip.s2,.chip.s3,.chip.s4,.chip.s5{border-color:transparent;color:var(--text-primary)}
.s1{--stage:var(--chart-1)}.s2{--stage:var(--chart-2)}.s3{--stage:var(--chart-3)}.s4{--stage:var(--chart-4)}.s5{--stage:var(--chart-5)}
.chip.s1,.chip.s2,.chip.s3,.chip.s4,.chip.s5{background:color-mix(in srgb,var(--stage) 18%,transparent)}
.chip.ok{border-color:transparent;background:var(--status-ok-soft)}.chip.warn{border-color:transparent;background:var(--severity-medium-soft);color:var(--severity-medium)}.chip.none{color:var(--text-muted)}
.state{display:inline-flex;align-items:center;gap:6px;font-size:13px;color:var(--text-secondary)}.state i{width:8px;height:8px;border-radius:50%;background:var(--status-ok);flex:none}
.state.warn{color:var(--status-warn)}.state.warn i{background:var(--status-warn)}.state.paused i{background:var(--status-paused)}
.version{display:flex;flex-wrap:wrap;gap:6px 28px;margin:12px 0 16px}.version div{display:flex;gap:8px}.version dt{color:var(--text-muted)}.version dd{margin:0}
.facts{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:12px;margin:8px 0 8px}
.facts a{background:var(--surface-panel);border:1px solid var(--line);border-radius:var(--radius-lg);padding:12px 14px;color:var(--text-secondary);display:flex;flex-direction:column;gap:2px}
.facts a:hover{border-color:var(--line-control);text-decoration:none}.facts b{font:600 30px/36px var(--sans);color:var(--text-primary);font-variant-numeric:tabular-nums}
.steps li{margin-bottom:6px}
.trace{display:flex;flex-wrap:wrap;align-items:center;gap:8px;margin:8px 0}.trace span{background:var(--surface-panel);border:1px solid var(--line);border-radius:var(--radius-md);padding:6px 10px;font-family:var(--mono);font-size:12.5px;display:flex;flex-direction:column}
.trace span b{font:600 12px/16px var(--sans);color:var(--text-muted)}.trace i{font-style:normal;color:var(--text-muted)}.trace .todo{border-style:dashed;color:var(--text-muted)}
.card{background:var(--surface-panel);border:1px solid var(--line);border-radius:var(--radius-lg);padding:14px 16px;margin:0 0 14px}
.card header{display:flex;flex-wrap:wrap;align-items:center;gap:8px;margin-bottom:6px}.card header h3{margin:0;flex:1 1 220px}
.card footer{display:flex;flex-wrap:wrap;gap:4px 20px;border-top:1px solid var(--line);margin-top:8px;padding-top:8px;font-size:13px;color:var(--text-secondary)}
.card dl{margin:0;display:grid;gap:6px}.card dl div{display:grid;grid-template-columns:104px minmax(0,1fr);gap:8px}.card dt{color:var(--text-muted);font-size:13px}.card dd{margin:0}
.msid{font:600 13px/20px var(--mono);background:var(--surface-raised);border-radius:var(--radius-xs);padding:1px 6px;white-space:nowrap}
.ms{border-left:4px solid var(--stage)}.outcome{font-size:15px;line-height:24px}
.cols{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:4px 28px}
.marks{padding-left:20px}.plain{list-style:none;padding:0}.plain li{display:flex;flex-wrap:wrap;gap:6px;align-items:center}
.fchips{display:flex;flex-wrap:wrap;gap:6px;margin-bottom:6px}
.fchip{display:inline-flex;gap:6px;align-items:baseline;border:1px solid var(--line-strong);border-radius:var(--radius-sm);padding:1px 7px;color:var(--text-secondary);font-size:12.5px;line-height:20px;white-space:nowrap}
.fchip b{font:600 12px/20px var(--mono);color:var(--accent)}.fchip:hover{border-color:var(--accent);text-decoration:none}
figure{margin:8px 0 18px}figcaption{color:var(--text-muted);font-size:13px;line-height:20px;max-width:86ch;margin-top:6px}
svg{display:block;max-width:100%;height:auto;min-width:860px}
.mm-band{fill:color-mix(in srgb,var(--stage) 12%,transparent);stroke:none}.mm-box{fill:var(--surface-panel);stroke:var(--line-strong)}
a:hover .mm-box{stroke:var(--accent)}.mm-stage{font:600 12px var(--sans);fill:var(--text-secondary)}
.mm-id{font:600 13px var(--mono);fill:var(--text-primary)}.mm-name{font:400 12.5px var(--sans);fill:var(--text-primary)}.mm-count{font:400 11.5px var(--sans);fill:var(--text-muted)}
.mm-next{stroke:var(--text-muted);stroke-width:1.2}.mm-head{fill:var(--text-muted)}
.mm-waitline{fill:none;stroke:var(--status-warn);stroke-width:1.4;stroke-dasharray:5 4}.mm-waithead{fill:var(--status-warn)}.mm-wait{font:600 11.5px var(--mono);fill:var(--status-warn);stroke:var(--surface-page);stroke-width:7px;stroke-linejoin:round;paint-order:stroke}
table.dsm{width:auto;font-size:12px}table.dsm th,table.dsm td{padding:0;border:1px solid var(--line);text-align:center;width:26px;height:26px;min-width:26px}
table.dsm tbody th{padding:0 8px;text-align:right;font:400 12px/26px var(--mono);white-space:nowrap}table.dsm th.corner{font:400 11px/14px var(--sans);color:var(--text-muted);vertical-align:bottom;text-align:right;padding:6px 8px;white-space:nowrap}
table.dsm th.col{height:96px;vertical-align:bottom;padding-bottom:6px}table.dsm th.col span{writing-mode:vertical-rl;font:400 12px var(--mono);color:var(--text-secondary)}
table.dsm td.self{background:var(--surface-raised)}table.dsm td.need{color:var(--text-primary)}table.dsm td.decided{color:var(--accent);font-size:15px}table.dsm td.read{color:var(--text-muted)}
table.dsm tr.sum th,table.dsm tr.sum td{font:600 12px/26px var(--sans);color:var(--text-secondary);background:var(--surface-raised)}
.bars{display:grid;gap:6px;margin:6px 0 16px}.bar{display:grid;grid-template-columns:minmax(180px,250px) minmax(60px,180px) 52px minmax(0,1fr);gap:10px;align-items:center;font-size:13px}
.bar-track{background:var(--surface-raised);border-radius:var(--radius-full);height:8px;overflow:hidden}.bar-track i{display:block;height:100%;background:var(--chart-1);border-radius:var(--radius-full)}
.bar-count{font-variant-numeric:tabular-nums;color:var(--text-secondary)}.bar-who{color:var(--text-muted);font-size:12.5px}
.chain{display:flex;flex-wrap:wrap;align-items:stretch;gap:6px;margin:6px 0 16px}.chain>i{font-style:normal;color:var(--text-muted);align-self:center}
.chain a{display:flex;flex-direction:column;background:var(--surface-panel);border:1px solid var(--line);border-top:3px solid var(--stage);border-radius:var(--radius-md);padding:6px 10px;color:var(--text-primary);font-size:12.5px;line-height:18px}
.chain a b{font:600 12px/18px var(--mono);color:var(--accent)}.chain a small{color:var(--text-muted)}
tr.late td{background:color-mix(in srgb,var(--status-warn) 7%,transparent)}.latemark{font:600 11px/16px var(--sans);color:var(--status-warn);margin-left:4px;white-space:nowrap}
.layers{display:grid;gap:8px}.layer{display:grid;grid-template-columns:84px minmax(0,1fr);gap:10px;align-items:stretch}
.layer-name{font:600 12px/16px var(--sans);color:var(--text-muted);padding-top:10px;text-align:right}
.layer-items{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:8px}
.unit{background:var(--surface-panel);border:1px solid var(--line);border-radius:var(--radius-md);padding:8px 10px;font-size:13px;line-height:20px}.unit p{margin:2px 0}.unit .tech{font-family:var(--mono);font-size:12px;color:var(--text-secondary)}
.boundary{margin-left:94px;border-left:2px solid var(--accent);background:var(--accent-soft);border-radius:0 var(--radius-sm) var(--radius-sm) 0;padding:5px 10px;font-size:13px;line-height:20px;display:flex;flex-wrap:wrap;gap:4px 12px}
.boundary-name{font-weight:600;white-space:nowrap}
.flow{display:flex;flex-wrap:wrap;align-items:stretch;gap:6px}.flow>i{font-style:normal;color:var(--text-muted);align-self:center}
.step{flex:1 1 168px;max-width:260px;background:var(--surface-panel);border:1px solid var(--line);border-radius:var(--radius-md);padding:8px 10px;font-size:13px;line-height:20px;display:flex;flex-direction:column;gap:2px}.step b{font-weight:600}.step p{margin:0}.step h4{margin:6px 0 0}.step .note{margin-top:auto;padding-top:6px}
.stack{display:flex;height:26px;border-radius:var(--radius-sm);overflow:hidden;margin:6px 0;max-width:820px}.seg{display:flex;align-items:center;justify-content:center;min-width:22px}.seg b{font:600 12px var(--sans);color:var(--text-primary)}
.g0{background:var(--status-ok-soft)}.g1{background:color-mix(in srgb,var(--chart-1) 30%,transparent)}.g2{background:var(--severity-medium-soft)}.g3{background:color-mix(in srgb,var(--chart-4) 28%,transparent)}.g4{background:var(--surface-skeleton)}.g5{background:var(--surface-raised)}
.legend{list-style:none;padding:0;display:flex;flex-wrap:wrap;gap:4px 18px;font-size:13px;max-width:none}.legend i{display:inline-block;width:10px;height:10px;border-radius:2px;margin-right:6px}
.grid2{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(380px,100%),1fr));gap:14px;align-items:start}.grid2 .card{margin:0}
.grid3{display:grid;grid-template-columns:repeat(auto-fit,minmax(290px,1fr));gap:14px;align-items:start}.grid3 .card{margin:0}
.chosen{font-weight:600}.counts{display:flex;gap:14px;color:var(--text-secondary);font-size:13px}.counts b{color:var(--text-primary);font-variant-numeric:tabular-nums}
details.adr{background:var(--surface-panel);border:1px solid var(--line);border-radius:var(--radius-lg);margin-bottom:8px}details.adr summary{cursor:pointer;padding:10px 14px;display:flex;gap:10px;align-items:baseline}
.adr-body{padding:0 16px 12px;border-top:1px solid var(--line);padding-top:12px}
.filters{display:flex;flex-wrap:wrap;align-items:center;gap:8px 10px;margin:8px 0 12px}.filters label,.filter-label{font-size:13px;color:var(--text-muted)}
input,select,textarea,button{font:inherit;color:var(--text-primary)}
input[type=search],input[type=text],input[type=date],select,textarea{background:var(--surface-panel);border:1px solid var(--line-control);border-radius:var(--radius-md);padding:6px 10px;min-height:34px}
textarea{width:100%;resize:vertical;font-size:13px;line-height:20px}
button{background:var(--surface-panel);border:1px solid var(--line-control);border-radius:var(--radius-md);padding:6px 12px;min-height:34px;cursor:pointer}button:hover{background:var(--surface-raised)}
button.primary{background:var(--accent-fill);border-color:var(--accent-fill);color:var(--on-accent)}button.primary:hover{background:var(--accent-fill-hover)}
.pill{border-radius:var(--radius-full);font-size:13px}.pill b{color:var(--text-muted);font-weight:600;margin-left:2px}.pill.on{background:var(--surface-selected);border-color:var(--accent);font-weight:600}
.check{display:inline-flex;gap:6px;align-items:center;color:var(--text-secondary)!important}.count{color:var(--text-muted);font-size:13px}
.page{border-top:2px solid var(--line-strong);margin-top:28px;padding-top:20px}.page-head h2{margin-top:0}
.gate{border-radius:var(--radius-md);padding:8px 12px;max-width:none}.gate.warn{background:var(--severity-medium-soft)}.gate.ok{background:var(--status-ok-soft)}.gate.none{background:var(--surface-raised);color:var(--text-secondary)}
.stubfacts{display:grid;gap:8px;margin:0}.stubfacts div{display:grid;grid-template-columns:120px minmax(0,1fr);gap:8px}.stubfacts dt{color:var(--text-muted);font-size:13px}.stubfacts dd{margin:0;display:flex;flex-wrap:wrap;gap:6px;align-items:center}.stubfacts dd.lines{display:block}
.entity{background:var(--surface-panel);border:1px solid var(--line);border-radius:var(--radius-lg);padding:10px 14px}.entity h4{font:600 14px/22px var(--sans);color:var(--text-primary);margin:0 0 6px}.entity table{border:0}.entity ul{font-size:13px;line-height:20px;margin-bottom:0}
.tree{background:var(--surface-panel);border:1px solid var(--line);border-radius:var(--radius-lg);padding:12px 16px}
.tree ul{list-style:none;margin:0;padding-left:22px;max-width:none}.tree>ul{padding-left:0}.tree li{position:relative;padding:3px 0}
.tree ul ul li::before{content:"";position:absolute;left:-14px;top:0;bottom:50%;width:10px;border-left:1px solid var(--line-strong);border-bottom:1px solid var(--line-strong)}
.tree ul ul li:not(:last-child)::after{content:"";position:absolute;left:-14px;top:50%;bottom:0;border-left:1px solid var(--line-strong)}
.node{display:inline-flex;flex-wrap:wrap;gap:8px;align-items:center;border:1px solid var(--line);border-radius:var(--radius-md);padding:3px 10px;background:var(--surface-page)}.node i{font-style:normal;color:var(--text-muted);font-size:12px}
.node.marked{border-color:var(--accent);background:var(--accent-soft)}.node em{font:600 11px/16px var(--sans);font-style:normal;color:var(--accent)}
.question fieldset{border:0;padding:0;margin:8px 0}.question legend{font:600 12px/16px var(--sans);color:var(--text-muted);padding:0;margin-bottom:4px}
.option{display:flex;gap:8px;align-items:flex-start;padding:6px 8px;border:1px solid var(--line);border-radius:var(--radius-md);margin-bottom:6px;cursor:pointer}.option:hover{border-color:var(--line-control)}
.option input{margin-top:5px;accent-color:var(--accent-fill)}.option span b{font:600 12px/20px var(--mono);margin-right:8px;color:var(--text-muted)}
.option:has(input:checked){border-color:var(--accent);background:var(--accent-soft)}
.advice{background:var(--surface-raised);border-radius:var(--radius-md);padding:8px 10px;max-width:none}.advice b{font:600 12px/16px var(--sans);color:var(--text-muted);margin-right:10px}
.meta{color:var(--text-muted);font-size:13px;max-width:none}.notes{display:block;font-size:13px;color:var(--text-muted);margin:8px 0 4px}.decided{color:var(--status-ok);font-weight:600}
.question.answered{border-color:var(--accent)}.export h2{margin-top:0}
[hidden]{display:none!important}
@media (max-width:900px){.app{grid-template-columns:minmax(0,1fr)}nav.side{position:static;height:auto;display:flex;flex-wrap:wrap;gap:2px 4px;padding:10px 12px;border-right:0;border-bottom:1px solid var(--line)}nav.side .group,nav.side .sub{display:none}nav.side .brand{width:100%}main{padding:20px 16px 60px}.layer{grid-template-columns:minmax(0,1fr)}.layer-name{text-align:left;padding-top:4px}.boundary{margin-left:0}.bar{grid-template-columns:minmax(0,1fr) 80px 52px}.bar-who{grid-column:1/-1}}
@page{margin:12mm}
@media print{nav.side,.filters,.export,#question-filters{display:none!important}.app{display:block}main{padding:0;max-width:none}body{background:#fff}section{break-before:page;border:0;padding-bottom:0;margin-bottom:0}section#overview{break-before:auto}.card,figure,.entity,tr,.bar,.layer,.boundary{break-inside:avoid}figure.tall{break-inside:auto}.boundary{break-before:avoid}thead{display:table-header-group}h2,h3,h4,h5{break-after:avoid}.scroll{overflow:visible}table.features{font-size:11.5px;line-height:17px}table.features th,table.features td{padding:5px 6px;min-width:0!important}a{color:inherit}svg{min-width:0}}
`;
}

function script() {
  return `
(function () {
  var $ = function (s, r) { return (r || document).querySelector(s); };
  var $$ = function (s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); };

  // the list of sections: mark the one being read
  var links = $$("nav.side a[href^='#']");
  var sections = links.map(function (a) { return $(a.getAttribute("href")); }).filter(Boolean);
  if ("IntersectionObserver" in window) {
    var seen = new IntersectionObserver(function (entries) {
      entries.forEach(function (e) {
        if (!e.isIntersecting) return;
        links.forEach(function (a) { a.classList.toggle("here", a.getAttribute("href") === "#" + e.target.id); });
      });
    }, { rootMargin: "-10% 0px -80% 0px" });
    sections.forEach(function (s) { seen.observe(s); });
  }

  // an ADR that is the target of a link opens
  function openTarget() {
    var el = location.hash && location.hash.length > 1 ? document.getElementById(location.hash.slice(1)) : null;
    if (el && el.tagName === "DETAILS") el.open = true;
  }
  window.addEventListener("hashchange", openTarget);
  openTarget();

  // features
  var rows = $$("#feature-table tbody tr");
  function filterFeatures() {
    var text = $("#ff-text").value.trim().toLowerCase();
    var want = { phase: $("#ff-phase").value, ms: $("#ff-ms").value, module: $("#ff-module").value, area: $("#ff-area").value };
    var shown = 0;
    rows.forEach(function (tr) {
      var ok = Object.keys(want).every(function (k) { return !want[k] || tr.dataset[k] === want[k]; }) && (!text || tr.textContent.toLowerCase().indexOf(text) >= 0);
      tr.hidden = !ok;
      if (ok) shown++;
    });
    $("#ff-count").textContent = shown + " / " + rows.length + " 個";
  }
  $$("#feature-filters input, #feature-filters select").forEach(function (el) { el.addEventListener("input", filterFeatures); });
  filterFeatures();
  // a link to a feature that the filter hides shows it again
  window.addEventListener("hashchange", function () {
    var el = location.hash.indexOf("#f-") === 0 ? document.getElementById(location.hash.slice(1)) : null;
    if (el && el.hidden) { $$("#feature-filters input, #feature-filters select").forEach(function (f) { f.value = ""; }); filterFeatures(); el.scrollIntoView(); }
  });

  // the index
  var irows = $$("#index-table tbody tr");
  function filterIndex() {
    var text = $("#ix-text").value.trim().toLowerCase();
    var shown = 0;
    irows.forEach(function (tr) { var ok = !text || tr.textContent.toLowerCase().indexOf(text) >= 0; tr.hidden = !ok; if (ok) shown++; });
    $("#ix-count").textContent = shown + " / " + irows.length + " 個";
  }
  $("#ix-text").addEventListener("input", filterIndex);
  filterIndex();

  // questions: whose they are
  var cards = $$("#question-list .question");
  var audience = "";
  function filterQuestions() {
    var blocking = $("#qf-blocking").checked;
    cards.forEach(function (c) {
      var mine = !audience || c.dataset.audience.split("|").indexOf(audience) >= 0;
      c.hidden = !(mine && (!blocking || c.dataset.blocking === "1"));
    });
  }
  $$("#question-filters .pill").forEach(function (b) {
    b.addEventListener("click", function () {
      audience = b.dataset.audience;
      $$("#question-filters .pill").forEach(function (o) { o.classList.toggle("on", o === b); });
      filterQuestions();
    });
  });
  $("#qf-blocking").addEventListener("change", filterQuestions);

})();
`;
}

function page() {
  // the sections are built first, in reading order, so that the index at the end knows every mention
  const parts = [overviewSection(), roadmapSection(), dependenciesSection(), architectureSection(), selectionSection(), featuresSection(), modulesSection(), componentsSection(), questionsSection()];
  parts.push(recordsSection(), decisionsSection(), progressSection(), librarySection());
  parts.push(indexSection());
  const who = [...new Set([...audiences, "排路線圖的人", "開發"])];
  const meta = { commit: version.commit, dir: DISCUSSIONS, artifact: ARTIFACT, anywhere: ADD_ANYWHERE, hints: { 資料來源: "哪一種資料／從哪裡來／誰負責／多久更新／缺了或過期了怎麼辦", 功能: "誰要看到什麼、做得到什麼", 題目: "要問誰、問什麼、有哪些選項", 其他: "其他要記下來的結論" } };
  const nav = [
    ["", [["overview", "總覽", ""]]],
    ["先做什麼", [["roadmap", "路線圖", `${mvp.length} 個里程碑`], ["dependencies", "相依", `${lateEdges.length} 條往回等`]]],
    ["怎麼做", [["architecture", "架構", ""], ["selection", "選型", `${architecture.selection.length} 項`]]],
    ["做什麼", [["features", "功能", String(features.size)], ["modules", "模組", String(modules.size)], ["components", "元件", `${pages.length} / ${roadmap.components.length}`]]],
    ["討論", [["questions", "要決定的事", String(openQuestions.length + roadmap.issues.filter((x) => x.state === "待定").length)], ["records", "討論紀錄", discussions.length ? `${discussions.length} 份` : ""]]],
    ["紀錄", [...(records.decisions ? [["decisions", "決定", String([...recordIds.keys()].filter((id) => id.startsWith("D")).length)]] : []), ...(records.progress || records.tuning ? [["progress", "進度與紀錄", ""]] : []), ["library", "文件庫", String(library.length + records.others.length)]]],
    ["查", [["index", "編號索引", ""]]],
  ];
  return `<!DOCTYPE html>
<html lang="zh-Hant">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>SMC 路線圖與設計</title>
<style>${css()}${read("scripts/book-talk.css")}</style>
</head>
<body class="talking">
<div class="app">
<nav class="side" aria-label="章節"><div class="brand">SMC 路線圖與設計</div><div class="sub">${esc(version.commit)}${version.dirty ? "＋" : ""} · ${esc(version.date)}</div>
${nav.map(([group, items]) => `${group ? `<div class="group">${group}</div>` : ""}${items.map(([id, label, n]) => `<a href="#${id}">${label}${n ? `<b>${esc(n)}</b>` : ""}</a>`).join("")}`).join("")}
</nav>
<main>
<div class="talkbar" id="talkbar" role="region" aria-label="這次的討論">
<label class="check"><input type="checkbox" id="talk-on" checked> 討論模式</label>
<label>日期<input type="date" id="talk-date"></label>
<label>和誰談<input type="text" id="talk-who" list="talk-who-list" size="14" placeholder="例如：網路管理團隊"></label><datalist id="talk-who-list">${who.map((w) => `<option value="${esc(w)}">`).join("")}</datalist>
<label>只看<select id="talk-focus"><option value="">全部元件</option>${roadmap.components.map((c) => `<option value="${esc(c.code)}">${esc(c.name)}</option>`).join("")}</select></label>
<button type="button" id="talk-advise-all" hidden></button>
<a class="talk-count" id="talk-count" href="#draft">這次還沒填</a><span class="count" id="talk-sync" role="status"></span>
</div>
${parts.join("\n")}
</main>
</div>
<script type="application/json" id="talk-meta">${JSON.stringify(meta).replace(/</g, "\\u003c")}</script>
<script>${script()}</script>
<script>${read("scripts/book-talk.js")}</script>${ARTIFACT ? `\n<script>${read("scripts/book-artifact.js")}</script>` : ""}
</body>
</html>
`;
}

const outIndex = process.argv.indexOf("--out");
const out = outIndex > 0 ? process.argv[outIndex + 1] : "build/smc-book.html";
mkdirSync(dirname(out), { recursive: true });
const html = page();
writeFileSync(out, html);
console.log(`寫好了 ${out}（${Math.round(Buffer.byteLength(html) / 1024)} KB）。用瀏覽器直接打開，不用連網。`);
