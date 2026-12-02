#!/usr/bin/env node
// Error codes: the contract, the specs and the tickets have to agree on them.
//
// A code is `<scope>.<reason>` (contracts/conventions.md, API-21). Where each one is written (API-28):
//   - the codes an operation answers with are named in the description of the operation in the contract, and
//     the operation lists their status;
//   - the codes of the entries of `errors` are only in the specs;
//   - every code is defined in a table of a spec that has a column `code` (the section "規則和錯誤碼"); the row
//     says which of the two it is: a status (the operation answers with the code) or a `pointer` (an entry of
//     `errors`);
//   - the platform's own codes are in the table of contracts/conventions.md and nowhere else.
// Fails when
//   - a row that defines a code has neither a status nor a `pointer`;
//   - a row gives a code a status and the contract does not name the code (a spec none of whose operations is in
//     the contract is not held to it: scripts/selftest.sh runs the checks on a contract of its own);
//   - an operation names a code and lists none of the statuses the specs give it;
//   - an operation lists 404, 409 or 422 and its description names no code with that status: these three are the
//     statuses a feature answers with a code of its own, so the contract says which;
//   - the contract names a code that no table of a spec defines;
//   - two tables give one code different statuses;
//   - a table of a spec defines a code that no ticket writes in backticks: no acceptance criterion says it by
//     name, so no test is tied to it;
//   - a spec or a ticket writes a name that looks like a code and that no table, the contract or the platform has:
//     a mistyped code, or a code that was never put in a table;
//   - contracts/CODES.md is not what --write would write now.
// With --write, writes contracts/CODES.md: every code with its status, the operations that answer with it, when,
// the specs that define it and the tickets that name it.
//
// What "looks like a code" in the text of a spec or a ticket: a name in backticks of the form a.b (small letters,
// digits and hyphens, one dot) whose second part has a hyphen and whose first part is not the name of a module.
// `core.finding` is a table, `workflow.finding-tasks` a subscriber, `scope.source` a path, `selftest.sh` a file.
import { readFileSync, writeFileSync, readdirSync, existsSync } from "node:fs";
import { join } from "node:path";

const SPECS = "specs";
const CONTRACTS = join("contracts", "openapi");
const CONVENTIONS = join("contracts", "conventions.md");
const MODULES = join("domains", "modules.md");
const CODES = join("contracts", "CODES.md");
const WRITE = process.argv.includes("--write");
const problems = [];
const say = (m) => problems.push(m);
const read = (f) => (existsSync(f) ? readFileSync(f, "utf8") : "");
const slash = (f) => f.split("\\").join("/");

const NAME = /`([a-z][a-z0-9-]*\.[a-z][a-z0-9-]*)`/g;
const namesIn = (text) => [...text.matchAll(NAME)].map((m) => m[1]);
// the cells of a row of a Markdown table; a "|" inside backticks or after a backslash is not the end of a cell
const cells = (line) => {
  const out = [];
  let cell = "", code = false;
  const row = line.trim().replace(/^\|/, "").replace(/\|$/, "");
  for (let i = 0; i < row.length; i++) {
    const ch = row[i];
    if (ch === "\\" && row[i + 1] === "|") { cell += "\\|"; i++; continue; }
    if (ch === "`") code = !code;
    if (ch === "|" && !code) { out.push(cell.trim()); cell = ""; continue; }
    cell += ch;
  }
  out.push(cell.trim());
  return out;
};
const isRule = (c) => c.every((x) => /^[\s:-]*$/.test(x));
// "422；404" beside "`a.b`（…）；`c.d`（…）": the first status is of the first code. Otherwise every status is of every code.
const pair = (statuses, codes) =>
  statuses.length === codes.length ? codes.map((c, i) => [c, [statuses[i]]]) : codes.map((c) => [c, statuses]);

// ---- the platform's own codes: the table under "平台回的 `code`：" in the conventions
const platform = new Map(); // code -> Set(status)
{
  const table = /^平台回的 `code`：\n\n((?:\|.*\n)+)/m.exec(read(CONVENTIONS))?.[1];
  if (!table) say(`${CONVENTIONS}：找不到「平台回的 \`code\`：」底下那張表`);
  for (const row of (table ?? "").split("\n").slice(2)) {
    const c = cells(row);
    if (c.length < 3) continue;
    for (const [code, statuses] of pair(c[1].match(/\d{3}|5xx/g) ?? [], namesIn(c[2]))) {
      if (!platform.has(code)) platform.set(code, new Set());
      for (const s of statuses) platform.get(code).add(s);
    }
  }
}

// ---- the names of the modules: what stands before the dot of a table or of a subscriber
const modules = new Set([...read(MODULES).matchAll(/^\| `([a-z-]+)` \|/gm)].map((m) => m[1]));
if (!modules.size) say(`${MODULES}：讀不到模組的清單`);

// ---- the contract: the codes each operation names in its description, and the statuses it lists
const operations = []; // { file, id, statuses: Set, codes: [] }
const shared = new Set(); // named by the shared responses, headers and parameters
// a.b standing alone in English text: not part of a path, a URL, an address or a file name
const BARE = /(?<![\w/.#@-])([a-z][a-z0-9-]+\.[a-z][a-z0-9-]*)(?![\w/-]|\.[a-z])/g;
const NOT_A_CODE = /\.(com|org|net|md|yaml|yml|json|html|sh|mjs|js|ts|sql|txt|csv|pdf)$/;
const bareIn = (text) => [...text.matchAll(BARE)].map((m) => m[1]).filter((n) => !NOT_A_CODE.test(n));
for (const f of existsSync(CONTRACTS) ? readdirSync(CONTRACTS).filter((n) => n.endsWith(".yaml")).sort() : []) {
  const file = join(CONTRACTS, f);
  let top = "", component = "", op = null, description = null, responses = false;
  const close = () => {
    if (op && description !== null) op.codes = [...new Set(bareIn(description))];
    description = null;
  };
  for (const line of read(file).split("\n")) {
    if (/^\S/.test(line)) { close(); op = null; top = line.replace(/:.*$/, ""); continue; }
    if (top === "paths") {
      if (/^ {2}\S/.test(line)) { close(); op = null; continue; }
      if (/^ {4}\S/.test(line)) {
        close();
        op = /^ {4}(get|put|post|patch|delete|head|options):\s*$/.test(line) ? { file, id: "", statuses: new Set(), codes: [] } : null;
        if (op) operations.push(op);
        responses = false;
        continue;
      }
      if (!op) continue;
      if (/^ {6}\S/.test(line)) {
        // a key of the operation itself
        if (description !== null) { op.codes = [...new Set(bareIn(description))]; description = null; }
        responses = /^ {6}responses:\s*$/.test(line);
        const id = /^ {6}operationId:\s*(\S+)\s*$/.exec(line);
        if (id) op.id = id[1];
        const d = /^ {6}description:(.*)$/.exec(line);
        if (d) description = d[1].replace(/^\s*[>|][+-]?\s*$/, "");
        continue;
      }
      if (description !== null) { description += " " + line.trim(); continue; }
      // "404":, then the response on the lines under it, or on the same line as { … }
      const status = responses && /^ {8}"?(\d{3})"?:/.exec(line);
      if (status) op.statuses.add(status[1]);
    } else if (top === "components") {
      const section = /^ {2}(\w+):\s*$/.exec(line);
      if (section) { component = section[1]; continue; }
      // the schemas are data: `thresholds.critical` in the description of a field is a path
      if (component !== "schemas") for (const n of bareIn(line)) shared.add(n);
    }
  }
  close();
}
const namedBy = new Map(); // code -> [operation]
for (const op of operations) for (const c of op.codes) namedBy.set(c, [...(namedBy.get(c) ?? []), op]);
const inContract = (c) => namedBy.has(c) || shared.has(c);

// ---- the specs: the tables with a column `code` define codes
const defined = new Map(); // code -> { rows: [{ spec, file, line, statuses, inner, when }] }
const written = []; // every name of the form a.b in a spec or a ticket: { file, line, name }
const specs = []; // { id, dir, file, hasOperation }
const operationIds = new Set(operations.map((o) => o.id));
const namesAnOperation = (text) => [...text.matchAll(/`([A-Za-z][A-Za-z0-9]*)`/g)].some((m) => operationIds.has(m[1]));
const tickets = []; // { name, file, text }
for (const dir of existsSync(SPECS) ? readdirSync(SPECS).filter((n) => /^FEAT-\d{4}-/.test(n)).sort() : []) {
  const id = dir.slice(5, 9);
  const file = join(SPECS, dir, "spec.md");
  const spec = { id, dir, file, hasOperation: namesAnOperation(read(file)) };
  specs.push(spec);
  let head = null;
  read(file).split("\n").forEach((line, i) => {
    for (const name of namesIn(line)) written.push({ file, line: i + 1, name });
    if (!/^\s*\|/.test(line)) { head = null; return; }
    const c = cells(line);
    if (!head) { head = c; return; }
    if (isRule(c)) return;
    const codeCol = head.findIndex((h) => h.includes("`code`"));
    if (codeCol < 0 || codeCol >= c.length) return;
    const statusCol = head.findIndex((h) => /^狀態碼?$/.test(h));
    const pointerCol = head.findIndex((h) => h.includes("`pointer`"));
    const whenCol = head.findIndex((h) => /^(狀況|情況|什麼時候|規則)$/.test(h));
    // a row with a pointer is about an entry of `errors`; a row with a status is what an operation answers with
    const inner = pointerCol >= 0 && (c[pointerCol] ?? "") !== "";
    const statuses = statusCol >= 0 ? (c[statusCol] ?? "").match(/(?<!\d)\d{3}(?!\d)/g) ?? [] : [];
    if (!inner && !statuses.length && namesIn(c[codeCol]).length)
      say(`${slash(file)}:${i + 1}：這一列定了 ${namesIn(c[codeCol]).join("、")}，卻沒有狀態碼也沒有 \`pointer\`。操作直接回的 code 寫在有「狀態碼」那一欄的表，\`errors\` 裡的寫在有 \`pointer\` 那一欄的表`);
    let when = whenCol >= 0 ? (c[whenCol] ?? "") : "";
    if (when && head[whenCol] === "規則") when = `不合這一條：${when}`;
    for (const [code, ofCode] of pair(statuses, namesIn(c[codeCol]))) {
      if (!defined.has(code)) defined.set(code, { rows: [] });
      defined.get(code).rows.push({ spec: id, file, line: i + 1, statuses: ofCode, inner, when });
    }
  });
  const issues = join(SPECS, dir, "issues");
  for (const n of existsSync(issues) ? readdirSync(issues).filter((x) => /^\d{2}-.*\.md$/.test(x)).sort() : []) {
    const t = { name: `FEAT-${id}/${n.slice(0, 2)}`, file: join(issues, n), text: read(join(issues, n)) };
    tickets.push(t);
    if (namesAnOperation(t.text)) spec.hasOperation = true;
    t.text.split("\n").forEach((line, i) => { for (const name of namesIn(line)) written.push({ file: t.file, line: i + 1, name }); });
  }
}
const specOf = new Map(specs.map((s) => [s.id, s]));
const known = (c) => defined.has(c) || inContract(c) || platform.has(c);
const statusesOf = (c) => new Set([...(defined.get(c)?.rows ?? []).flatMap((r) => r.statuses), ...(platform.get(c) ?? [])]);

// ---- 1. a code with a status of its own is named by the contract
for (const [code, d] of defined) {
  if (platform.has(code)) continue;
  for (const r of d.rows) {
    if (r.inner || !r.statuses.length || inContract(code) || !specOf.get(r.spec).hasOperation) continue;
    say(`${slash(r.file)}:${r.line}：${code}（${r.statuses.join("、")}）契約沒有寫到。回它的操作在 description 寫出這個 code，並列出這個狀態碼（API-28）；它是 \`errors\` 裡的一筆的話，寫在有 \`pointer\` 那一欄的表`);
    break;
  }
}
// ---- 2. an operation lists the status of the codes it names; 3. the contract names only codes that are defined
for (const op of operations) {
  for (const code of op.codes) {
    const statuses = statusesOf(code);
    if (!defined.has(code) && !platform.has(code)) {
      say(`${slash(op.file)}：${op.id} 的 description 寫到 ${code}，沒有一份規格的表定它。它是錯誤碼就寫進規格〈規則和錯誤碼〉的表；不是的話換個寫法（例如拆開寫），這裡只有錯誤碼寫成 a.b`);
      continue;
    }
    if (statuses.size && ![...statuses].some((s) => op.statuses.has(s) || s === "5xx"))
      say(`${slash(op.file)}：${op.id} 寫到 ${code}，規格說它是 ${[...statuses].sort().join("、")}，這個操作沒有列出這個狀態碼`);
  }
  // the statuses a feature answers with a code of its own; 401, 403, 412 and 428 are also the platform's
  for (const status of ["404", "409", "422"]) {
    if (op.statuses.has(status) && !op.codes.some((c) => statusesOf(c).has(status)))
      say(`${slash(op.file)}：${op.id} 列了 ${status}，description 卻沒有寫到是哪一個 code。寫出它回 ${status} 時的 code（API-28）；和另一個操作一樣時也把 code 寫出來`);
  }
}
for (const code of shared) if (!known(code)) say(`${slash(CONTRACTS)}：共用的回應寫到 ${code}，規格的表和 ${CONVENTIONS} 都沒有它`);
// ---- 4. one code, one status
for (const [code, d] of defined) {
  const statuses = new Set(d.rows.filter((r) => !r.inner).flatMap((r) => r.statuses));
  if (statuses.size > 1) {
    const where = d.rows.filter((r) => !r.inner && r.statuses.length).map((r) => `${slash(r.file)}:${r.line} 是 ${r.statuses.join("、")}`);
    say(`${code} 有兩種狀態碼：${where.join("；")}。一個 code 只有一種狀態碼，另一種狀況另外取一個 code`);
  }
}
// ---- 5. every code a spec defines is named by a ticket
const namedInTickets = new Map(); // code -> [ticket]
for (const code of new Set([...defined.keys(), ...namedBy.keys()])) {
  const by = tickets.filter((t) => t.text.includes("`" + code + "`"));
  if (by.length) namedInTickets.set(code, by);
}
for (const [code, d] of defined) {
  if (platform.has(code) || namedInTickets.has(code)) continue;
  const r = d.rows[0];
  say(`${slash(r.file)}:${r.line}：錯誤碼 ${code} 沒有一張票寫到。驗它的那一條 AC 用反引號寫出整個 code（不是只寫後半）`);
}
// ---- 6. a name that looks like a code is one
const looksLikeCode = (n) => n.split(".")[1].includes("-") && !modules.has(n.split(".")[0]);
const told = new Set();
for (const w of written) {
  if (!looksLikeCode(w.name) || known(w.name) || told.has(w.file + w.name)) continue;
  told.add(w.file + w.name);
  say(`${slash(w.file)}:${w.line}：\`${w.name}\` 看起來是錯誤碼，但規格的表（有 \`code\` 欄的）、契約和平台的表都沒有它。寫錯了就改；是新的 code 就寫進規格〈規則和錯誤碼〉的表；不是錯誤碼、或不是現在的做法，就不要用反引號寫成 a.b-c 這個樣子`);
}

// ---- contracts/CODES.md
const short = (name) => name.slice(5);
const all = [...new Set([...defined.keys(), ...namedBy.keys(), ...shared, ...platform.keys()])].sort();
const own = all.filter((c) => !platform.has(c));
const isDirect = (c) => (defined.get(c)?.rows ?? []).some((r) => !r.inner);
const top = own.filter(isDirect);
const inner = own.filter((c) => !isDirect(c));
const lines = [];
lines.push("# 錯誤碼");
lines.push("");
lines.push("**這一頁是 `scripts/check-codes.mjs` 從契約、規格和票算出來的，不要手改。** 契約、規格的表或票改了之後執行 `node scripts/check-codes.mjs --write`；`scripts/check.sh` 會比對。");
lines.push("");
lines.push("- `code` 怎麼取、寫在哪裡：`contracts/conventions.md` 的 API-21 到 API-28。前端依 `code` 顯示訊息（API-21），所以這一頁的每一個都要有對應的文字。");
lines.push("- **狀態碼**：操作直接回的 `code` 有自己的狀態碼。`errors` 裡的是一次回好幾個錯時每一筆的 `code`（API-26），外面那一層的 `code` 和狀態碼看它那一份規格。寫「也在 `errors` 裡」的兩種都有。");
lines.push("- **回它的操作**：契約裡 description 寫到這個 `code` 的操作。每個操作列的 404、409、422 都要寫出是哪一個 `code`（API-28），所以找不到時回的 `not-found` 這一欄是全的；一個操作同一個狀態碼有好幾個 `code` 時，至少寫到一個，其餘的以規格為準。`errors` 裡的 `code` 契約通常不列，哪些操作會回看規格。");
lines.push("- **什麼時候**：規格〈規則和錯誤碼〉那張表寫的。寫「不合這一條」的，表上寫的是要成立的規則。");
lines.push("- **票**：用反引號寫到這個 `code` 的票，寫法是規格的編號和票的編號（`0002/01`）。驗它的測試在那幾張票的 AC 底下，用 `scripts/trace.sh` 找。");
lines.push("");
lines.push(`一共 ${all.length} 個：操作直接回的 ${top.length} 個，只在 \`errors\` 裡的 ${inner.length} 個，平台回的 ${platform.size} 個。`);
const ticketLinks = (code) => (namedInTickets.get(code) ?? []).map((t) => `[${short(t.name)}](/${slash(t.file)})`).join("、");
const specLinks = (code) =>
  [...new Set((defined.get(code)?.rows ?? []).map((r) => r.spec))].map((s) => `[FEAT-${s}](/${slash(specOf.get(s).file)})`).join("、");
const whenOf = (code) => [...new Set((defined.get(code)?.rows ?? []).map((r) => r.when).filter(Boolean))].join("；");
const statusText = (code) => {
  const rows = defined.get(code)?.rows ?? [];
  const s = [...new Set(rows.filter((r) => !r.inner).flatMap((r) => r.statuses))].sort();
  return (s.length ? s.join("、") : "—") + (rows.some((r) => r.inner) ? "；也在 `errors` 裡" : "");
};
const scopes = (list) => {
  const m = new Map();
  for (const c of list) m.set(c.split(".")[0], [...(m.get(c.split(".")[0]) ?? []), c]);
  return m;
};
lines.push("");
lines.push("## 操作直接回的");
lines.push("");
lines.push("| `code` | 狀態碼 | 回它的操作 | 什麼時候 | 規格 | 票 |");
lines.push("|---|---|---|---|---|---|");
for (const c of top)
  lines.push(`| \`${c}\` | ${statusText(c)} | ${[...new Set((namedBy.get(c) ?? []).map((o) => `\`${o.id}\``))].join("、") || "—"} | ${whenOf(c) || "—"} | ${specLinks(c) || "—"} | ${ticketLinks(c) || "—"} |`);
lines.push("");
lines.push("## 只在 `errors` 裡的");
lines.push("");
lines.push("外面那一層是哪一個 `code`、`pointer` 指到哪裡，看它那一份規格的表。");
lines.push("");
lines.push("| `code` | 什麼時候 | 規格 | 票 |");
lines.push("|---|---|---|---|");
for (const c of inner) lines.push(`| \`${c}\` | ${whenOf(c) || "—"} | ${specLinks(c) || "—"} | ${ticketLinks(c) || "—"} |`);
lines.push("");
lines.push("## 平台回的");
lines.push("");
lines.push(`功能不重新定義，也不用自己產生（API-22）；每一個是什麼狀況，看 \`${slash(CONVENTIONS)}\` 的表。`);
lines.push("");
lines.push("| `code` | 狀態碼 |");
lines.push("|---|---|");
for (const c of [...platform.keys()].sort()) lines.push(`| \`${c}\` | ${[...platform.get(c)].sort().join("、")} |`);
lines.push("");
lines.push("## 每一種資源有幾個");
lines.push("");
lines.push("`code` 點號前面那一段。取新的 `code` 之前先看這裡有沒有同一種資源的，照它的寫法。");
lines.push("");
lines.push("| 前面那一段 | 幾個 | 後面那一段 |");
lines.push("|---|---|---|");
for (const [scope, list] of [...scopes(own)].sort((a, b) => a[0].localeCompare(b[0])))
  lines.push(`| \`${scope}\` | ${list.length} | ${list.map((c) => `\`${c.split(".")[1]}\``).join("、")} |`);
const page = lines.join("\n") + "\n";

if (WRITE) writeFileSync(CODES, page);
else if (read(CODES) !== page) say(`${slash(CODES)} 和契約、規格、票寫的不一樣；執行 node scripts/check-codes.mjs --write`);

if (problems.length) {
  for (const p of problems) console.error(`✗ ${p}`);
  process.exit(1);
}
console.log(`✓ 錯誤碼 ${all.length} 個（操作直接回的 ${top.length}、只在 errors 裡的 ${inner.length}、平台回的 ${platform.size}）：契約寫到的規格都有定、狀態碼對得上，規格定的每一個都有票寫到；${slash(CODES)} 是最新的`);
