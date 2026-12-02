#!/usr/bin/env node
// The operations a spec lists are the operations of the contract.
//
// A spec has a table of its operations: the first column is headed "操作" and each row starts with an operationId
// in backticks; other columns give the method and path ("方法和路徑" or "路徑") and the permission ("權限"). The
// backend authorizes by the permission the contract gives an operation (AGENTS.md, 底線 3), so a spec that says
// another permission describes a product that will not be built. Fails when a row of such a table
//   - names an operation the contract does not have;
//   - gives a method or a path other than the contract's;
//   - gives a permission, and the permission of the contract is not among the ones the cell names.
// A table whose first column is headed otherwise is not read; neither is a row that does not start with a name in
// backticks. A spec none of whose operations is in the contract is not held to it: scripts/selftest.sh runs the
// checks without the contract of SMC and then with an example of its own.
import { readFileSync, readdirSync, existsSync } from "node:fs";
import { join } from "node:path";

const SPECS = "specs";
const CONTRACTS = join("contracts", "openapi");
const problems = [];
const say = (m) => problems.push(m);
const slash = (f) => f.split("\\").join("/");

// ---- the contract: method, path and permission of every operation
const operations = new Map(); // operationId -> { file, method, path, permission }
for (const f of existsSync(CONTRACTS) ? readdirSync(CONTRACTS).filter((n) => n.endsWith(".yaml")).sort() : []) {
  const file = join(CONTRACTS, f);
  let top = "", path = "", op = null;
  for (const line of readFileSync(file, "utf8").split("\n")) {
    if (/^\S/.test(line)) { top = line.replace(/:.*$/, ""); op = null; continue; }
    if (top !== "paths") continue;
    const p = /^ {2}(\/\S*):\s*$/.exec(line);
    if (p) { path = p[1]; op = null; continue; }
    const m = /^ {4}(get|put|post|patch|delete|head|options):\s*$/.exec(line);
    if (m) { op = { file, method: m[1].toUpperCase(), path, permission: "" }; continue; }
    if (/^ {4}\S/.test(line)) { op = null; continue; }
    if (!op) continue;
    const id = /^ {6}operationId:\s*(\S+)\s*$/.exec(line);
    if (id) operations.set(id[1], op);
    const permission = /^ {6}x-smc-permission:\s*(\S+)\s*$/.exec(line);
    if (permission) op.permission = permission[1];
  }
}

// the cells of a row of a Markdown table; a "|" inside backticks is not the end of a cell
const cells = (line) => {
  const out = [];
  let cell = "", code = false;
  for (const ch of line.trim().replace(/^\|/, "").replace(/\|$/, "")) {
    if (ch === "`") code = !code;
    if (ch === "|" && !code) { out.push(cell.trim()); cell = ""; continue; }
    cell += ch;
  }
  out.push(cell.trim());
  return out;
};

// ---- the tables of operations of the specs
let rows = 0;
for (const dir of existsSync(SPECS) ? readdirSync(SPECS).filter((n) => /^FEAT-\d{4}-/.test(n)).sort() : []) {
  const file = join(SPECS, dir, "spec.md");
  if (!existsSync(file)) continue;
  let head = null;
  const listed = []; // { where, name, said, permissions }
  readFileSync(file, "utf8").split("\n").forEach((line, i) => {
    if (!/^\s*\|/.test(line)) { head = null; return; }
    const c = cells(line);
    if (!head) { head = c; return; }
    if (head[0] !== "操作" || c.every((x) => /^[\s:-]*$/.test(x))) return;
    const name = /^`([a-z][A-Za-z0-9]*)`/.exec(c[0])?.[1];
    if (!name) return;
    const pathCol = head.findIndex((h) => h.includes("路徑"));
    const permissionCol = head.findIndex((h) => h.includes("權限"));
    if (pathCol < 0 && permissionCol < 0) return; // a table about the operations, not the list of them
    listed.push({
      where: `${slash(file)}:${i + 1}`,
      name,
      said: pathCol >= 0 ? /`(?:(GET|PUT|POST|PATCH|DELETE) )?(\/[^`\s]*)`/.exec(c[pathCol] ?? "") : null,
      permissions: permissionCol >= 0 ? [...(c[permissionCol] ?? "").matchAll(/`([a-z-]+:[a-z]+)`/g)].map((m) => m[1]) : [],
    });
  });
  if (!listed.some((r) => operations.has(r.name))) continue;
  for (const { where, name, said, permissions } of listed) {
    rows++;
    const op = operations.get(name);
    if (!op) { say(`${where}：規格的表列了操作 ${name}，契約沒有這個操作`); continue; }
    if (said && ((said[1] && said[1] !== op.method) || said[2] !== op.path))
      say(`${where}：${name} 規格寫的是 ${said[1] ?? ""} ${said[2]}，契約是 ${op.method} ${op.path}`);
    if (permissions.length && !permissions.includes(op.permission))
      say(`${where}：${name} 規格寫的權限是 ${permissions.join("、")}，契約的 x-smc-permission 是 ${op.permission}。後端照契約授權：兩邊要一樣`);
  }
}

if (problems.length) {
  for (const p of problems) console.error(`✗ ${p}`);
  process.exit(1);
}
console.log(`✓ 規格的表列的操作 ${rows} 列：都在契約裡，方法、路徑和權限和契約的一樣`);
