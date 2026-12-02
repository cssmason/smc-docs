#!/usr/bin/env node
// Tickets and what they wait for.
//
// Reads the "Blocked by" line of every ticket under specs/FEAT-*/issues/ and
//   - fails when the line names a spec or a ticket that does not exist, when a ticket names itself, when a
//     ticket that only touches the backend waits for one that only touches the frontend, or when tickets wait
//     for each other in a circle;
//   - fails when the line names an item of a spec's section "平台要先做的事" that is not there;
//   - fails when an operation of the contract (contracts/openapi/*.yaml) is not named by any ticket: the ticket
//     that builds an operation writes its operationId in backticks, so that no operation is left without work;
//   - fails when an exit condition of a milestone (product/roadmap.md, the column "出場條件") is verified by no
//     acceptance criterion, once a spec of that milestone has tickets; a criterion that verifies one says so on
//     its line: "（MVP-1 的出場條件 ①）", or "①、③" for several. It fails too when such a mark names a
//     condition the roadmap does not have, or when a criterion mentions exit conditions in some other wording,
//     which would not be counted;
//   - with --write, writes specs/ORDER.md: the rounds the tickets can be done in, the longest chain of tickets that
//     wait for one another, the tickets most others wait for, the platform work that tickets wait for, the
//     milestone each ticket can be delivered in (the milestone of a spec is that of its component in
//     product/roadmap.md; a ticket that waits for a ticket of a later milestone counts in the later one), and
//     for each exit condition the criteria that verify it, with the milestone their tickets are delivered in;
//   - without it, fails when specs/ORDER.md is not what it would write now;
//   - with --explain [FEAT-0002/01 …], prints how the line of each ticket (or of the ones named) was read.
//
// The line is written for people. What is read from it:
//   "01、02" at the start of a clause, "票 03", "這一份的票 01 到 04"     tickets of the same spec
//   "FEAT-0002 的票 01 和票 04", "FEAT-0031 的票 01 到 07"                 tickets of another spec
//   "FEAT-0007", "FEAT-0010 的畫面", "FEAT-0022 到 FEAT-0024"             whole specs: their backend tickets for a
//                                                                         ticket that only touches the backend, their
//                                                                         frontend tickets when the clause goes on
//                                                                         to say screens
//   "平台的前置工作第 1、2 項", "FEAT-0011〈平台要先做的事〉第 1 項"        platform work: numbered items of the
//                                                                         section "平台要先做的事" of the same or
//                                                                         of the named spec. It is no ticket and
//                                                                         has no round; it is listed with the
//                                                                         tickets that wait for it
// A clause ends at "；" or "。". A clause that says the work goes on without the other ticket ("可以同時做",
// "不用等", "好了之後再對真的", "在票 05" …) is still read for names that do not exist, but adds nothing to wait
// for; neither does "票 03 的契約", because the contract is there once the spec is approved. A clause about one
// part of the ticket ("另外等", "那一條等", "只擋 AC-…") is kept as a wait and marked.
import { readFileSync, writeFileSync, readdirSync, existsSync } from "node:fs";
import { join } from "node:path";

const SPECS = "specs";
const ORDER = join(SPECS, "ORDER.md");
const WRITE = process.argv.includes("--write");
const problems = [];
const say = (m) => problems.push(m);

// ---- the tickets
// ---- the milestone of each component, from the roadmap: "domains/core/zones.md" -> 1 (MVP-1)
const ROADMAP = join("product", "roadmap.md");
const roadmap = existsSync(ROADMAP) ? readFileSync(ROADMAP, "utf8") : "";
const milestoneNames = new Map(); // 1 -> "登入、區域與資料範圍"
for (const m of roadmap.matchAll(/^\| MVP-(\d+) \| ([^|]+?) \|/gm)) milestoneNames.set(Number(m[1]), m[2]);
const componentMilestone = new Map();
for (const m of roadmap.matchAll(/^\|[^|]*\|[^|]*\|[^|]*\| MVP-(\d+) \|[^|]*\| `(domains\/[^`]+\.md)` \|$/gm)) componentMilestone.set(m[2], Number(m[1]));
// ---- the exit conditions of each milestone, from the column "出場條件" of the same table:
// 1 -> Map("①" -> "兩個範圍不同的帳號登入，…")
const exits = new Map();
{
  const rows = roadmap.split("\n");
  const head = rows.findIndex((l) => /^\|\s*編號\s*\|/.test(l) && l.split("|").some((c) => c.trim() === "出場條件"));
  const col = head === -1 ? -1 : rows[head].split("|").map((c) => c.trim()).indexOf("出場條件");
  for (let i = head + 2; head !== -1 && i < rows.length && rows[i].startsWith("|"); i++) {
    const cells = rows[i].split("|").map((c) => c.trim());
    const k = /^MVP-(\d+)$/.exec(cells[1])?.[1];
    const list = new Map();
    for (const m of (cells[col] ?? "").matchAll(/([①-⑩])\s*([^①-⑩]*)/g)) list.set(m[1], m[2].trim());
    if (k && list.size) exits.set(Number(k), list);
  }
}
// what a criterion writes when it verifies one: "MVP-1 的出場條件 ①", "MVP-6 的出場條件 ①、③"
const EXIT = /MVP-(\d+) 的出場條件\s*([①-⑩](?:\s*[、和]\s*[①-⑩])*)/g;
// the marks of one line: [{ k, c }]; a mark that names a condition the roadmap does not have is a problem
const exitMarks = (line, where) => {
  const found = [];
  for (const m of line.matchAll(EXIT)) {
    for (const c of m[2].match(/[①-⑩]/g)) {
      if (exits.get(Number(m[1]))?.has(c)) found.push({ k: Number(m[1]), c });
      else say(`${where}：寫到 MVP-${m[1]} 的出場條件 ${c}，${ROADMAP} 的 MVP-${m[1]} 沒有這一條`);
    }
  }
  return found;
};

const specs = new Map(); // "0002" -> { id, dir, title, tickets: Map("01" -> ticket) }
const tickets = []; // in the order of the files
for (const dir of readdirSync(SPECS).filter((n) => /^FEAT-\d{4}-/.test(n)).sort()) {
  const id = dir.slice(5, 9);
  const specFile = join(SPECS, dir, "spec.md");
  const specText = existsSync(specFile) ? readFileSync(specFile, "utf8") : "";
  const heading = /^# (.*)$/m.exec(specText)?.[1] ?? "";
  // the heading without the notes on which milestone it is: "資產清冊（第一份：…）" stays "資產清冊（第一份）"
  const title = heading.replace(/^FEAT-\d{4}\s*/, "").replace(/（(?:MVP-|區域樹的第)[^（）]*）\s*$/, "")
    .replace(/（(第[一二三四五六七八九十]+份)[：:][^（）]*）/, "（$1）").trim();
  // the numbered items of "平台要先做的事": what an item is called is its words in bold, or else its first clause
  const platform = new Map();
  const section = /^### 平台要先做的事[^\n]*\n([\s\S]*?)(?=^#{1,3} |(?![\s\S]))/m.exec(specText)?.[1] ?? "";
  for (const m of section.matchAll(/^(\d+)\. (.*)$/gm)) {
    if (platform.has(m[1])) break; // a second list in the same section
    const words = /^\*\*(.+?)\*\*/.exec(m[2])?.[1] ?? m[2].split(/[。；：]/)[0];
    platform.set(m[1], words.replace(/[。：]$/, "").trim());
  }
  // the spec says at its top which component page it was written from; that component has a milestone
  const component = [...specText.slice(0, 3000).matchAll(/`(domains\/[^`]+\.md)`/g)].map((m) => m[1]).find((c) => componentMilestone.has(c));
  const spec = { id, dir, file: specFile, title, tickets: new Map(), platform, milestone: componentMilestone.get(component) ?? 0 };
  specs.set(id, spec);
  for (const line of specText.split("\n")) exitMarks(line, `FEAT-${id} 的規格`);
  const issues = join(SPECS, dir, "issues");
  if (!existsSync(issues)) continue;
  for (const f of readdirSync(issues).filter((n) => /^\d{2}-.*\.md$/.test(n)).sort()) {
    const text = readFileSync(join(issues, f), "utf8");
    const num = f.slice(0, 2);
    const name = `FEAT-${id}/${num}`;
    const title = /^# \d{2}[:：]\s*(.*)$/m.exec(text)?.[1]?.trim() ?? "";
    const blocked = /^(?:\*\*)?Blocked by:(?:\*\*)?\s*(.*)$/m.exec(text)?.[1];
    if (!title) say(`${name}：第一行不是「# ${num}: 標題」`);
    if (blocked === undefined) say(`${name}：沒有「Blocked by:」那一行`);
    // which repo it touches is told by its headings; a ticket with neither may touch both
    let backend = /^## Backend\s*$/m.test(text);
    let frontend = /^## Frontend\s*$/m.test(text);
    if (!backend && !frontend) backend = frontend = true;
    const t = { spec: id, num, name, file: join(issues, f), title, blocked: blocked ?? "", backend, frontend, waits: [], platform: [], verifies: [] };
    // the exit conditions its criteria verify: [{ k, c, ac, backend, frontend }]. Which repo a criterion is
    // verified in is told by the heading it stands under; under any other heading it is the ticket's
    let part = null;
    for (const line of text.split("\n")) {
      const heading = /^## (.*?)\s*$/.exec(line)?.[1];
      if (heading !== undefined) part = heading === "Backend" || heading === "Frontend" ? heading : null;
      const ac = /^- \[[ xX]\] (AC-\d{4}-\d{2,3})(?!\d)/.exec(line)?.[1];
      const marks = exitMarks(line, ac ? `${name} 的 ${ac}` : name);
      if (!ac) continue;
      for (const v of marks) t.verifies.push({ ...v, ac, backend: part ? part === "Backend" : backend, frontend: part ? part === "Frontend" : frontend });
      // counted by the mark only: any other wording on the line of a criterion would be left out without a word
      if (line.split("出場條件").length - 1 > [...line.matchAll(EXIT)].length) {
        say(`${name}：${ac} 寫到出場條件，寫法卻不是「（MVP-1 的出場條件 ①）」（幾條一起寫「①、③」），算不進去`);
      }
    }
    spec.tickets.set(num, t);
    tickets.push(t);
  }
}
const byName = new Map(tickets.map((t) => [t.name, t]));

// ---- every operation of the contract is somebody's work: a ticket names it
const CONTRACTS = join("contracts", "openapi");
const ticketText = tickets.map((t) => readFileSync(t.file, "utf8")).join("\n");
let operations = 0;
for (const f of existsSync(CONTRACTS) ? readdirSync(CONTRACTS).filter((n) => n.endsWith(".yaml")).sort() : []) {
  for (const m of readFileSync(join(CONTRACTS, f), "utf8").matchAll(/^\s*operationId:\s*([A-Za-z0-9_]+)\s*$/gm)) {
    operations++;
    if (!ticketText.includes("`" + m[1] + "`")) say(`${join(CONTRACTS, f)}：契約的操作 ${m[1]} 沒有一張票寫到它（做它的那張票用反引號寫出它的名稱）`);
  }
}

// ---- every exit condition is somebody's proof: a criterion says it verifies it. A milestone none of whose
// specs has tickets yet is not held to this
const verifiedBy = new Map(); // "1 ①" -> [{ t, ac }]
for (const t of tickets) {
  for (const v of t.verifies) {
    const key = `${v.k} ${v.c}`;
    if (!verifiedBy.has(key)) verifiedBy.set(key, []);
    verifiedBy.get(key).push({ t, ac: v.ac, backend: v.backend, frontend: v.frontend });
  }
}
const started = new Set([...specs.values()].filter((s) => s.tickets.size).map((s) => s.milestone));
let conditions = 0;
for (const [k, list] of exits) {
  if (!started.has(k)) continue;
  for (const [c, words] of list) {
    conditions++;
    if (!verifiedBy.has(`${k} ${c}`)) say(`${ROADMAP}：MVP-${k} 的出場條件 ${c}（${words}）沒有一條驗收條件寫到它。驗它的那一條 AC 寫上「（MVP-${k} 的出場條件 ${c}）」`);
  }
}

// ---- what a line names
const FREE = /可以同時做|可以一起做|不用等|還沒做也可以|好了之後再對真的|對著真的後端看|還沒做時由這一張建|在票\s*\d{2}/;
const PART = /另外|只擋|那一條|那幾條|的部分|畫面等|事件等|讀取紀錄等|讀取紀錄的|才驗得到|要先定/;
const SCREENS = /畫面|前端|頁面|總覽|清單/; // after the name of a spec: its screens are meant
// "平台的前置工作第 1、2 項" (of the same spec), "FEAT-0011〈平台要先做的事〉第 1 項", "規格〈平台要先做的事〉第 2 項"
const PLATFORM = /(?:FEAT-(\d{4})\s*的?\s*|這一份的?|這份規格的?|規格)?〈平台要先做的事〉\s*第\s*(\d+(?:\s*[、和]\s*\d+)*)\s*項|平台的前置工作\s*第\s*(\d+(?:\s*[、和]\s*\d+)*)\s*項/g;

function read(t) {
  // what stands in brackets explains; code spans and the numbers of criteria, questions and items are not tickets
  let line = t.blocked.replace(/（(FEAT-\d{4})）/g, " $1 "); // "任務頁（FEAT-0016）" names the spec
  for (let i = 0; i < 4; i++) line = line.replace(/（[^（）]*）/g, "");
  line = line.replace(/`[^`]*`/g, "");
  const waits = [];
  for (const raw of line.split(/[。；]/)) {
    if (!raw.trim()) continue;
    const hasCriterion = /AC-\d{4}-\d{2}/.test(raw);
    let clause = raw
      .replace(/AC-\d{4}-\d{2}(?:\s*(?:到|和|、)\s*(?:AC-\d{4}-)?\d{2})*/g, " ")
      .replace(/\b(?!FEAT-)[A-Z][A-Za-z]*-[A-Z]?\d+\b/g, " ");
    const kind = FREE.test(clause) ? "free" : hasCriterion || PART.test(clause) ? "part" : "full";
    // platform work first: what is left of the clause is read for tickets
    clause = clause.replace(PLATFORM, (all, other, a, b) => {
      const spec = other ?? t.spec;
      for (const n of (a ?? b).match(/\d+/g)) {
        if (!specs.get(spec)?.platform.has(n)) say(`${t.name}：寫到 FEAT-${spec}〈平台要先做的事〉第 ${n} 項，沒有這一項`);
        else if (kind !== "free") t.platform.push({ spec, n, kind });
      }
      return " ";
    });
    const found = []; // what this clause names
    let list = 0; // tickets written one after another are one list
    const add = (spec, num, scope = "") => {
      if (!specs.has(spec)) return say(`${t.name}：寫到 FEAT-${spec}，沒有這一份規格`);
      if (num && !specs.get(spec).tickets.has(num)) return say(`${t.name}：寫到 FEAT-${spec} 的票 ${num}，沒有這一張`);
      found.push({ spec, num, scope, kind, list: num ? list : 0 });
    };
    const ends = new Map(); // list -> where its last ticket ends
    let ctx = t.spec; // whose tickets a bare number means
    let named = null; // a spec that was named and has had no ticket number yet
    let last = null; // the last ticket read, for "到" and for lists
    let end = 0; // where the last thing read ended
    const closeNamed = (after) => {
      if (!named) return;
      add(named.spec, null, SCREENS.test(after) ? "frontend" : "");
      named = null;
    };
    const re = /FEAT-(\d{4})|這一份|這份規格|(票\s*)?(?<![\dA-Za-z-])(\d{2})(?![\d])/g;
    let m;
    while ((m = re.exec(clause))) {
      const gap = clause.slice(end, m.index);
      if (m[1]) {
        // "FEAT-0022 到 FEAT-0024": the specs between them too
        if (named && /^\s*到\s*$/.test(clause.slice(named.end, m.index))) {
          for (let n = Number(named.spec) + 1; n < Number(m[1]); n++) add(String(n).padStart(4, "0"), null, SCREENS.test(clause.slice(m.index)) ? "frontend" : "");
        }
        closeNamed(clause.slice(named?.end ?? 0));
        ctx = m[1];
        named = { spec: m[1], end: m.index + m[0].length };
        last = null;
      } else if (m[0] === "這一份" || m[0] === "這份規格") {
        closeNamed(clause.slice(named?.end ?? 0));
        ctx = t.spec;
        last = null;
      } else {
        const num = m[3];
        const listed = last && /^[\s、和及到，,票]*$/.test(gap);
        const leads = !clause.slice(0, m.index).trim();
        const asked = /(?:等|被|要)\s*$/.test(clause.slice(0, m.index));
        const afterName = named && /^\s*的\s*$/.test(clause.slice(named.end, m.index).replace(/票\s*$/, ""));
        if (!(m[2] || listed || leads || asked || afterName)) continue; // some other number
        if (!listed) list++;
        if (listed && /到/.test(gap) && last.spec === ctx) {
          for (let n = Number(last.num) + 1; n < Number(num); n++) add(ctx, String(n).padStart(2, "0"));
        }
        add(ctx, num);
        ends.set(list, m.index + m[0].length);
        named = null;
        last = { spec: ctx, num };
      }
      end = m.index + m[0].length;
    }
    closeNamed(clause.slice(named?.end ?? 0));
    // "票 01、票 05 的契約": the contract is in smc-docs once the spec is approved, so nothing is waited for
    for (const w of found) if (w.list && /^\s*的契約/.test(clause.slice(ends.get(w.list)))) w.kind = "free";
    // a spec named beside tickets of it ("標在 FEAT-0002 操作上的部分另外被 FEAT-0002 的票 03 擋住") is not a wait for all of it
    waits.push(...found.filter((w) => w.num || !found.some((x) => x.num && x.spec === w.spec)));
  }
  return waits;
}

// ---- who waits for whom
for (const t of tickets) {
  t.waits = read(t);
  t.before = new Map(); // ticket name -> "full" | "part"
  for (const w of t.waits) {
    if (w.kind === "free") continue;
    const spec = specs.get(w.spec);
    let them;
    if (w.num) them = [spec.tickets.get(w.num)];
    else if (w.scope === "frontend") them = [...spec.tickets.values()].filter((x) => x.frontend);
    else if (!t.frontend) them = [...spec.tickets.values()].filter((x) => x.backend);
    else them = [...spec.tickets.values()];
    for (const x of them) {
      if (x === t) {
        if (w.num) say(`${t.name}：寫到自己`);
        continue;
      }
      // the server never needs a screen: such a line names the wrong ticket (the one that builds the screen
      // rather than the one that builds what the screen shows)
      if (!t.frontend && !x.backend) say(`${t.name}：只動後端，等的 ${x.name} 只動前端；要的東西是後端哪一張做的，寫那一張`);
      if (t.before.get(x.name) !== "full") t.before.set(x.name, w.kind);
    }
  }
}

// ---- circles, and the round of each ticket: one more than the latest round among what it waits for
const round = new Map();
const onPath = [];
function roundOf(t) {
  if (round.has(t.name)) return round.get(t.name);
  if (onPath.includes(t.name)) {
    say(`互相等成一圈：${[...onPath.slice(onPath.indexOf(t.name)), t.name].join(" → ")}`);
    return 0;
  }
  onPath.push(t.name);
  let r = 1;
  for (const name of t.before.keys()) r = Math.max(r, roundOf(byName.get(name)) + 1);
  onPath.pop();
  round.set(t.name, r);
  return r;
}
for (const t of tickets) roundOf(t);

if (problems.length) {
  for (const p of [...new Set(problems)]) console.error(`✗ ${p}`);
  process.exit(1);
}

// --explain [FEAT-0002/01 …]: how the line of a ticket was read
if (process.argv.includes("--explain")) {
  const asked = process.argv.slice(process.argv.indexOf("--explain") + 1).filter((a) => !a.startsWith("--"));
  for (const t of tickets.filter((x) => !asked.length || asked.includes(x.name))) {
    console.log(`${t.name}（第 ${round.get(t.name)} 輪）：${t.blocked}`);
    for (const w of t.waits) {
      const what = w.num ? `FEAT-${w.spec}/${w.num}` : `FEAT-${w.spec} 整份${w.scope === "frontend" ? "的前端票" : ""}`;
      console.log(`    ${w.kind === "free" ? "不等" : w.kind === "part" ? "一部分等" : "等"} ${what}`);
    }
    for (const w of t.platform) console.log(`    ${w.kind === "part" ? "一部分等" : "等"} 平台：FEAT-${w.spec} 第 ${w.n} 項（${specs.get(w.spec).platform.get(w.n)}）`);
  }
  process.exit(0);
}

// ---- the longest chain, and the tickets most others wait for
const rounds = Math.max(...round.values());
const byRoundThenName = (a, b) => round.get(b.name) - round.get(a.name) || a.name.localeCompare(b.name);
// from a ticket of the last round back to the first: each step takes the latest ticket it waits for
const chain = [tickets.filter((t) => round.get(t.name) === rounds).sort(byRoundThenName)[0]];
while (chain[0].before.size) chain.unshift([...chain[0].before.keys()].map((n) => byName.get(n)).sort(byRoundThenName)[0]);
// the same count when a wait for one part of a ticket is left out
const fullRound = new Map();
const fullRoundOf = (t) => {
  if (!fullRound.has(t.name)) {
    const full = [...t.before.entries()].filter(([, kind]) => kind === "full").map(([n]) => fullRoundOf(byName.get(n)));
    fullRound.set(t.name, 1 + Math.max(0, ...full));
  }
  return fullRound.get(t.name);
};
const fullRounds = Math.max(...tickets.map(fullRoundOf));
// who waits for a ticket: the ones that name it, and the ones that wait for those
const direct = new Map(tickets.map((t) => [t.name, new Set()]));
for (const t of tickets) for (const n of t.before.keys()) direct.get(n).add(t.name);
const after = new Map();
const afterOf = (name) => {
  if (!after.has(name)) {
    const all = new Set(direct.get(name));
    for (const n of direct.get(name)) for (const x of afterOf(n)) all.add(x);
    after.set(name, all);
  }
  return after.get(name);
};
const MOST = 12;
const most = [...tickets].sort((a, b) => afterOf(b.name).size - afterOf(a.name).size || a.name.localeCompare(b.name)).slice(0, MOST);

// ---- milestones: a ticket is delivered in the latest milestone among its own spec's and those of what it waits
// for. A screen is delivered with the backend it shows, though it can be built before: the backend tickets of its
// own spec that its line names as "can be done at the same time", or all of them when it names none
const shows = (t) => {
  if (t.backend) return [];
  const own = specs.get(t.spec);
  const named = t.waits.filter((w) => w.kind === "free" && w.spec === t.spec && w.num).map((w) => own.tickets.get(w.num));
  const all = named.length ? named : [...own.tickets.values()].filter((x) => x.backend);
  return all.filter((x) => x !== t && !afterOf(t.name).has(x.name));
};
const milestone = new Map();
const milestoneOf = (t) => {
  if (!milestone.has(t.name)) {
    let m = specs.get(t.spec).milestone;
    for (const x of [...[...t.before.keys()].map((n) => byName.get(n)), ...shows(t)]) m = Math.max(m, milestoneOf(x));
    milestone.set(t.name, m);
  }
  return milestone.get(t.name);
};
for (const t of tickets) milestoneOf(t);

// ---- specs/ORDER.md
const where = (t) => (t.backend && t.frontend ? "後端、前端" : t.backend ? "後端" : "前端");
const short = (name) => name.replace("FEAT-", "");
// from the root of the repo: GitHub follows such a link, and so does the page scripts/book.mjs builds
const link = (t) => `[${short(t.name)}](/${t.file.split("\\").join("/")})`;
const waitsOf = (t) => {
  const names = [...t.before.entries()].sort(([a], [b]) => a.localeCompare(b));
  if (!names.length) return "—";
  // tickets of one spec are written together: 0002/01、03
  const groups = new Map();
  for (const [name, kind] of names) {
    const [s, n] = short(name).split("/");
    if (!groups.has(s)) groups.set(s, []);
    groups.get(s).push(kind === "part" ? `${n}*` : n);
  }
  return [...groups.entries()].map(([s, ns]) => `${s}/${ns.join("、")}`).join("；");
};
const lines = [];
lines.push("# 票的先後");
lines.push("");
lines.push("**這一頁是 `scripts/check-tickets.mjs` 從每一張票的「Blocked by」那一行算出來的，不要手改。** 票改了之後執行 `node scripts/check-tickets.mjs --write`；`scripts/check.sh` 會比對。");
lines.push("");
lines.push("- **第幾輪**：一張票等的票都在前面幾輪。同一輪的票彼此不等，可以同時做（同一個 repo 同時做兩張時用 worktree 隔開）。");
lines.push("- 「等誰」寫的是規格的編號和票的編號（`0002/01、03` 是 FEAT-0002 的票 01 和票 03）。帶 `*` 的只擋這張票的一部分（某一條 AC、畫面的部分）：票上寫了是哪一部分。");
lines.push("- 「里程碑」是這張票交得出去的里程碑，怎麼算的寫在〈里程碑〉那一節。它可能比規格的里程碑晚。");
lines.push("- 票上只寫到一份規格、沒有寫到哪一張時，算成等那一份的每一張票：只動後端的票只等它後端的票，寫的是畫面時只等它前端的票。");
lines.push("- **沒有算進輪次的**：平台的前置工作（每一份規格〈平台要先做的事〉；票上寫到的那幾項列在下面一節）、要先定的題目、要等公司答案的事。");
lines.push("- **輪次只看票等誰，不看哪一個里程碑先。** 同一輪裡先做哪幾張，看每一張票的「里程碑」那一欄：前面里程碑的先。");
lines.push("- 狀態是 `draft` 的票要等規格核定（PR 合併）才能做。這張表只回答「可以做了之後照什麼順序」。");
lines.push("");
const count = (list, f) => list.filter(f).length;
const lastRound = (f) => Math.max(0, ...tickets.filter(f).map((t) => round.get(t.name)));
lines.push(`一共 ${tickets.length} 張票、${rounds} 輪：只動後端的 ${count(tickets, (t) => t.backend && !t.frontend)} 張、只動前端的 ${count(tickets, (t) => !t.backend && t.frontend)} 張、兩邊都動的 ${count(tickets, (t) => t.backend && t.frontend)} 張。動到前端的票最晚在第 ${lastRound((t) => t.frontend)} 輪，動到後端的最晚在第 ${lastRound((t) => t.backend)} 輪。`);
lines.push("");
lines.push("## 每一輪有幾張");
lines.push("");
lines.push("| 輪 | 張數 | 後端 | 前端 | 哪幾份規格 |");
lines.push("|---|---|---|---|---|");
for (let r = 1; r <= rounds; r++) {
  const list = tickets.filter((t) => round.get(t.name) === r);
  const of = [...new Set(list.map((t) => t.spec))].sort();
  lines.push(`| ${r} | ${list.length} | ${count(list, (t) => t.backend)} | ${count(list, (t) => t.frontend)} | ${of.join("、")} |`);
}
lines.push("");
lines.push("## 每一份規格從第幾輪到第幾輪");
lines.push("");
lines.push("| 規格 | 票 | 最早 | 最晚 |");
lines.push("|---|---|---|---|");
for (const spec of specs.values()) {
  if (!spec.tickets.size) continue;
  const rs = [...spec.tickets.values()].map((t) => round.get(t.name));
  lines.push(`| FEAT-${spec.id} ${spec.title} | ${spec.tickets.size} | ${Math.min(...rs)} | ${Math.max(...rs)} |`);
}
lines.push("");
lines.push(`## 最長的一串（${chain.length} 張）`);
lines.push("");
const partLinks = chain.filter((t, i) => i && t.before.get(chain[i - 1].name) === "part").length;
lines.push(`一張等一張、不能同時做的最長的一串。它有幾張，全部做完至少就要幾輪：人再多也不會更少。要縮短，看這一串上的票。${partLinks ? `這一串有 ${partLinks} 個地方前一張只擋一部分；` : ""}只算整張被擋住的，最長的一串是 ${fullRounds} 張。最長的一串不只一條時，這裡列編號最前面的那一條。`);
lines.push("");
lines.push("| 輪 | 票 | 做什麼 | 動哪裡 | 前一張擋住它的 |");
lines.push("|---|---|---|---|---|");
chain.forEach((t, i) => {
  const held = !i ? "—" : t.before.get(chain[i - 1].name) === "part" ? "一部分" : "整張";
  lines.push(`| ${round.get(t.name)} | ${link(t)} | ${t.title.replace(/\|/g, "／")} | ${where(t)} | ${held} |`);
});
lines.push("");
lines.push(`## 最多票在等的 ${most.length} 張`);
lines.push("");
lines.push("這幾張晚了，後面晚的票最多。「直接等它的」是票上寫到它的；「連帶等它的」再加上等那些票的票。");
lines.push("");
lines.push("| 票 | 做什麼 | 輪 | 直接等它的 | 連帶等它的 |");
lines.push("|---|---|---|---|---|");
for (const t of most) lines.push(`| ${link(t)} | ${t.title.replace(/\|/g, "／")} | ${round.get(t.name)} | ${direct.get(t.name).size} | ${afterOf(t.name).size} |`);
// platform work that tickets wait for: no ticket, no round; due before the earliest round among them
const work = new Map(); // "0002 1" -> { spec, n, by: Map(ticket name -> kind) }
for (const t of tickets) {
  for (const w of t.platform) {
    const key = `${w.spec} ${w.n.padStart(3, "0")}`;
    if (!work.has(key)) work.set(key, { spec: w.spec, n: w.n, by: new Map() });
    if (work.get(key).by.get(t.name) !== "full") work.get(key).by.set(t.name, w.kind);
  }
}
const earliest = (w) => Math.min(...[...w.by.keys()].map((n) => round.get(n)));
const works = [...work.entries()].sort(([a, x], [b, y]) => earliest(x) - earliest(y) || a.localeCompare(b)).map(([, w]) => w);
lines.push("");
lines.push(`## 平台的前置工作（票上寫到的 ${works.length} 項）`);
lines.push("");
lines.push("每一份規格〈平台要先做的事〉列的工作不是票，沒有算進輪次。下面是票上寫到的那幾項：等它的票最早在第幾輪，它就要在那一輪開始之前做好。帶 `*` 的只擋那張票的一部分。有幾項是同一件事在兩份規格各列了一次，點進去那一項自己有寫。規格裡另外列的、沒有票寫到的（檢查的工具要認得新的表、模組的骨架這一類）不在這裡，看各份規格。");
lines.push("");
lines.push("| 最早第幾輪 | 平台的前置工作 | 等它的票 |");
lines.push("|---|---|---|");
for (const w of works) {
  const spec = specs.get(w.spec);
  const by = [...w.by.entries()].sort(([a], [b]) => round.get(a) - round.get(b) || a.localeCompare(b));
  lines.push(`| ${earliest(w)} | [FEAT-${w.spec} 第 ${w.n} 項](/${spec.file.split("\\").join("/")})：${spec.platform.get(w.n).replace(/\|/g, "／")} | ${by.map(([n, kind]) => short(n) + (kind === "part" ? "*" : "")).join("、")} |`);
}
const placed = [...milestoneNames.keys()].sort((a, b) => a - b).filter((k) => tickets.some((t) => milestone.get(t.name) === k));
if (placed.length) {
  const later = tickets.filter((t) => specs.get(t.spec).milestone && milestone.get(t.name) > specs.get(t.spec).milestone);
  lines.push("");
  lines.push("## 里程碑");
  lines.push("");
  lines.push("一份規格的里程碑是它的元件的里程碑（`product/roadmap.md`〈元件〉；規格開頭寫它從哪一個元件頁來）。一張票等的票在後面的里程碑時，它要到那個里程碑才做得完。所以這裡每一張票算在「它自己和它等的每一張票裡，最後面的那個里程碑」：這樣算，一個里程碑的票只等自己和前面里程碑的票，里程碑可以一個接一個交付。");
  lines.push("");
  lines.push("畫面的票另外多看一件事：它可以對著 mock 先做（輪次是這樣算的），但要有後端才交得出去。所以它至少算在它那一份後端的票所在的里程碑：票上寫了「後端的票 NN 可以同時做」的看那幾張，沒寫的看那一份全部後端的票。");
  lines.push("");
  lines.push("| 里程碑 | 票 | 後端 | 前端 | 最晚第幾輪 | 哪幾份規格（括號是只有幾張在這裡） |");
  lines.push("|---|---|---|---|---|---|");
  for (const k of placed) {
    const list = tickets.filter((t) => milestone.get(t.name) === k);
    const of = [...new Set(list.map((t) => t.spec))].sort().map((id) => {
      const here = count(list, (t) => t.spec === id);
      return here === specs.get(id).tickets.size ? id : `${id}（${here}）`;
    });
    lines.push(`| MVP-${k} ${milestoneNames.get(k)} | ${list.length} | ${count(list, (t) => t.backend)} | ${count(list, (t) => t.frontend)} | ${Math.max(...list.map((t) => round.get(t.name)))} | ${of.join("、")} |`);
  }
  const unplaced = count(tickets, (t) => !milestone.get(t.name));
  if (unplaced) lines.push("", `有 ${unplaced} 張票的規格沒有寫它從哪一個元件頁來，沒有算進來。`);
  lines.push("");
  lines.push(`### 比自己那一份規格的里程碑晚的票（${later.length} 張）`);
  lines.push("");
  lines.push("這些票因為等後面里程碑的票（畫面的票：因為它的後端在後面），算在後面。要讓它留在原來的里程碑，得把它等的那一部分拆出去或換個做法。帶 `*` 的只擋一部分。");
  lines.push("");
  lines.push("| 票 | 做什麼 | 規格的里程碑 | 算在 | 把它往後推的票 |");
  lines.push("|---|---|---|---|---|");
  for (const t of later) {
    const pushing = [...new Set([...t.before.keys(), ...shows(t).map((x) => x.name)])].filter((n) => milestone.get(n) === milestone.get(t.name))
      .sort().map((n) => short(n) + (t.before.get(n) === "part" ? "*" : ""));
    lines.push(`| ${link(t)} | ${t.title.replace(/\|/g, "／")} | MVP-${specs.get(t.spec).milestone} | MVP-${milestone.get(t.name)} | ${pushing.join("、")} |`);
  }
  if (exits.size) {
    // "AC-0031-69 到 AC-0031-76、AC-0031-78": three or more in a row are written as a range
    const runs = (acs) => {
      const sorted = [...new Set(acs)].sort();
      const out = [];
      for (let i = 0; i < sorted.length; ) {
        let j = i;
        while (j + 1 < sorted.length && sorted[j + 1].slice(0, 8) === sorted[i].slice(0, 8) && Number(sorted[j + 1].slice(8)) === Number(sorted[j].slice(8)) + 1) j++;
        if (j - i >= 2) out.push(`${sorted[i]} 到 ${sorted[j]}`);
        else for (let x = i; x <= j; x++) out.push(sorted[x]);
        i = j + 1;
      }
      return out.join("、");
    };
    const rows = [];
    for (const [k, list] of [...exits.entries()].sort(([a], [b]) => a - b)) {
      for (const [c, words] of list) {
        const by = verifiedBy.get(`${k} ${c}`) ?? [];
        const ts = [...new Set(by.map((v) => v.t))];
        const latest = Math.max(0, ...ts.map((t) => milestone.get(t.name)));
        rows.push({ k, c, words, by, ts, latest, isLate: latest > k });
      }
    }
    const withProof = rows.filter((r) => r.ts.length);
    const late = rows.filter((r) => r.isLate);
    const onlyBackend = count(withProof, (r) => r.by.every((v) => !v.frontend));
    const onlyFrontend = count(withProof, (r) => r.by.every((v) => !v.backend));
    lines.push("");
    lines.push(`### 出場條件由哪幾條驗收條件驗（${rows.length} 條）`);
    lines.push("");
    lines.push("里程碑的出場條件寫在 `product/roadmap.md`〈里程碑〉。驗一條出場條件的驗收條件，那一行寫著「（MVP-1 的出場條件 ①）」；這張表從那些記號排出來。有票的里程碑，每一條出場條件至少要有一條驗收條件寫到它，沒有的會被擋下。");
    lines.push("");
    lines.push("- 「在哪裡驗」是那幾條驗收條件寫在票的哪一段。只有後端：這一條是從 HTTP 驗的，沒有在畫面上驗。只有前端：這一條是在畫面上對著契約產生的 mock 驗的。");
    lines.push("- 「交得出去」是那幾張票算在哪一個里程碑（算法在上面），取最晚的。比出場條件自己的里程碑晚時標「晚」：那個里程碑要到那時候才驗收得完。票後面括號裡的里程碑，是那一張比出場條件晚、算在哪裡。");
    lines.push("");
    lines.push("| 出場條件 | 驗它的驗收條件 | 在哪裡驗 | 交得出去 |");
    lines.push("|---|---|---|---|");
    for (const r of rows) {
      const proof = r.ts.map((t) => {
        const m = milestone.get(t.name);
        return `${link(t)}：${runs(r.by.filter((v) => v.t === t).map((v) => v.ac))}${m > r.k ? `（MVP-${m}）` : ""}`;
      }).join("；");
      const sides = [r.by.some((v) => v.backend) ? "後端" : "", r.by.some((v) => v.frontend) ? "前端" : ""].filter(Boolean).join("、");
      const due = !r.ts.length || !r.latest ? "—" : r.isLate ? `**MVP-${r.latest}（晚）**` : `MVP-${r.latest}`;
      lines.push(`| **MVP-${r.k} ${r.c}** ${r.words.replace(/\|/g, "／")} | ${proof || "還沒有"} | ${sides || "—"} | ${due} |`);
    }
    lines.push("");
    lines.push(`有驗收條件的 ${withProof.length} 條裡：只在後端驗的 ${onlyBackend} 條，只在前端驗的 ${onlyFrontend} 條，兩邊都驗的 ${withProof.length - onlyBackend - onlyFrontend} 條。${late.length ? `要等後面的里程碑的 ${late.length} 條：${late.map((r) => `MVP-${r.k} ${r.c}（MVP-${r.latest}）`).join("、")}。` : "沒有一條要等後面的里程碑。"}`);
  }
}
for (let r = 1; r <= rounds; r++) {
  const list = tickets.filter((t) => round.get(t.name) === r);
  lines.push("");
  lines.push(`## 第 ${r} 輪（${list.length} 張）`);
  lines.push("");
  lines.push("| 票 | 做什麼 | 動哪裡 | 里程碑 | 等誰 |");
  lines.push("|---|---|---|---|---|");
  for (const t of list) lines.push(`| ${link(t)} | ${t.title.replace(/\|/g, "／")} | ${where(t)} | ${milestone.get(t.name) ? `MVP-${milestone.get(t.name)}` : "—"} | ${waitsOf(t)} |`);
}
const out = lines.join("\n") + "\n";
if (WRITE) {
  writeFileSync(ORDER, out);
  console.log(`✓ ${tickets.length} 張票、${rounds} 輪，寫好了 ${ORDER}`);
} else if (!existsSync(ORDER) || readFileSync(ORDER, "utf8") !== out) {
  console.error(`✗ ${ORDER} 和票上寫的不一樣：執行 node scripts/check-tickets.mjs --write`);
  process.exit(1);
} else {
  console.log(`✓ ${tickets.length} 張票等的票和平台的前置工作（${works.length} 項）都在、沒有互相等成一圈，一共 ${rounds} 輪；契約的 ${operations} 個操作都有票寫到；${conditions} 條出場條件都有驗收條件寫到；${ORDER} 是最新的`);
}
