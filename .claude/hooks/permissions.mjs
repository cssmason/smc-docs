#!/usr/bin/env node
// Claude Code PreToolUse hook: applies the permission rules of opencode.jsonc to Claude Code's tool calls.
//
// The rules of this repo are written once, in opencode.jsonc ("permissions", the last matching rule wins).
// OpenCode enforces them itself. Claude Code has rules of its own with another order (deny, then ask, then
// allow), in which "deny .env.*, but allow .env.example" cannot be said. So this hook reads the same list and
// answers for Claude Code: deny, ask (the person decides) or allow. A tool call no rule speaks about gets no
// answer here, and Claude Code's own permission mode decides.
//
//   shell               Bash: each part of a compound command gets its own answer and the strictest wins; the
//                       whole command is read as well, for what is denied wherever it appears. A path outside
//                       this repo is also read the way the rules spell it ("../smc-docs/x"), however it was typed
//   read                Read, Grep, Glob
//   edit                Edit, Write, NotebookEdit; a file that may not be read may not be written either
//   external_directory  any of the file tools on a path outside this repo, and outside paths named in a command
//   skill               Skill (the ones Claude loads by itself)
//
// It fails closed: when the rules cannot be read, every call is denied and the reason says why.
// With SMC_HOOK_LOG set to a file, every answer is appended to it as one JSON line: a run without a person at the
// keyboard is read from that file afterwards (an "ask" there is a question nobody could answer).
// Tested without Claude Code by permissions.test.mjs. Harness file: changed by a person only (D-47).
import { appendFileSync, readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const STRICTNESS = { deny: 3, ask: 2, allow: 1 };

export function stripJsonc(text) {
  let out = "", i = 0, quoted = false;
  while (i < text.length) {
    const c = text[i], n = text[i + 1];
    if (quoted) {
      out += c;
      if (c === "\\") { out += n; i += 2; continue; }
      if (c === '"') quoted = false;
      i++; continue;
    }
    if (c === '"') { quoted = true; out += c; i++; continue; }
    if (c === "/" && n === "/") { while (i < text.length && text[i] !== "\n") i++; continue; }
    if (c === "/" && n === "*") { i += 2; while (i < text.length && !(text[i] === "*" && text[i + 1] === "/")) i++; i += 2; continue; }
    out += c; i++;
  }
  return out.replace(/,(\s*[}\]])/g, "$1");
}

export function loadRules(root) {
  const config = JSON.parse(stripJsonc(readFileSync(path.join(root, "opencode.jsonc"), "utf8")));
  const rules = config.permissions;
  if (!Array.isArray(rules) || rules.length === 0) throw new Error("opencode.jsonc has no permissions list");
  return rules;
}

// "*" is any run of characters, "?" is one. A pattern that ends in " *" also matches the command without
// arguments, the way OpenCode reads "git push *".
export function matches(pattern, value) {
  let source = pattern.replace(/[.+^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*").replace(/\?/g, ".");
  if (source.endsWith(" .*")) source = source.slice(0, -3) + "( .*)?";
  return new RegExp(`^${source}$`, "s").test(value);
}

// The last matching rule wins; null when no rule of this action matches any of the values
export function decide(rules, action, ...values) {
  let found = null;
  for (const rule of rules) {
    if (rule.action === action && values.some((value) => matches(rule.resource, value))) found = rule;
  }
  return found;
}

function stricter(left, right) {
  if (!left) return right;
  if (!right) return left;
  return STRICTNESS[right.effect] > STRICTNESS[left.effect] ? right : left;
}

function inside(root, file) {
  const relative = path.relative(root, file);
  return relative === "" || (!relative.startsWith("..") && !path.isAbsolute(relative));
}

function forFile(rules, root, cwd, given, action) {
  const file = path.resolve(cwd, String(given || "."));
  let found = decide(rules, action, file);
  if (action === "edit") {
    const read = decide(rules, "read", file);
    if (read && read.effect === "deny") found = stricter(found, read);
  }
  if (!inside(root, file)) found = stricter(found, decide(rules, "external_directory", file, file + "/"));
  return found;
}

// The paths a command names that lie outside this repo, each with the text that named it
function outsidePaths(root, cwd, text) {
  const found = [];
  for (const word of text.split(/\s+/)) {
    for (const piece of new Set([word, word.slice(word.lastIndexOf("=") + 1)])) {
      const token = piece.replace(/^['"(]+|['");]+$/g, "");
      if (!/^(\.\.|\/|~\/)/.test(token) || token.startsWith("//")) continue;
      const file = path.resolve(cwd, token.replace(/^~\//, (process.env.HOME || "~") + "/"));
      if (!inside(root, file)) found.push({ token, file });
    }
  }
  return found;
}

function forCommand(rules, root, cwd, command) {
  const whole = String(command || "").trim();
  const parts = whole.split(/&&|\|\||[;|\n]/).map((part) => part.trim()).filter(Boolean);
  // What is denied is denied wherever it appears in the command. An "ask" or an "allow" is about one part:
  // "cd x && git -C ../smc-docs show …" is as allowed as its parts are
  const anywhere = decide(rules, "shell", whole);
  let found = anywhere && anywhere.effect === "deny" ? anywhere : null;
  for (const part of new Set(parts)) {
    // The rules name a sibling repo as "../smc-docs". The same place typed as an absolute path, with "~", or from
    // a subdirectory gets the same answer: the part is read once as typed and once spelled from this repo's root
    let spelled = part;
    for (const { token, file } of outsidePaths(root, cwd, part)) {
      spelled = spelled.split(token).join(path.relative(root, file) + (/\/$/.test(token) ? "/" : ""));
      // A sibling repo that is off limits stays off limits
      const outside = decide(rules, "external_directory", file, file + "/");
      if (outside && outside.effect !== "allow") found = stricter(found, outside);
    }
    found = stricter(found, decide(rules, "shell", part));
    if (spelled !== part) found = stricter(found, decide(rules, "shell", spelled));
  }
  return found;
}

// The rule that answers a tool call, or null
export function evaluate(rules, root, toolName, toolInput = {}, cwd = root) {
  switch (toolName) {
    case "Bash": return forCommand(rules, root, cwd, toolInput.command);
    case "Read": return forFile(rules, root, cwd, toolInput.file_path, "read");
    case "Grep":
    case "Glob": return forFile(rules, root, cwd, toolInput.path, "read");
    case "Edit":
    case "Write": return forFile(rules, root, cwd, toolInput.file_path, "edit");
    case "NotebookEdit": return forFile(rules, root, cwd, toolInput.notebook_path || toolInput.file_path, "edit");
    case "Skill": return decide(rules, "skill", String(toolInput.skill || toolInput.name || "").replace(/^\//, ""));
    default: return null;
  }
}

// The exceptions to a rule that refuses or asks: the later "allow" rules of the same kind that it would have
// caught. Said with the refusal, so that one refused spelling is not read as "nothing here is allowed"
export function allowedInstead(rules, rule) {
  if (rule.effect === "allow") return [];
  const later = rules.slice(rules.indexOf(rule) + 1);
  return later
    .filter((other) => other.action === rule.action && other.effect === "allow")
    .filter((other) => matches(rule.resource, other.resource.replace(/ \*$/, "").replace(/[*?]/g, "x")))
    .map((other) => other.resource);
}

function answer(decision, reason) {
  process.stdout.write(JSON.stringify({
    hookSpecificOutput: { hookEventName: "PreToolUse", permissionDecision: decision, permissionDecisionReason: reason },
  }));
}

function record(call, rule) {
  if (!process.env.SMC_HOOK_LOG) return;
  try {
    const input = call.tool_input || {};
    const what = String(input.command || input.file_path || input.path || input.skill || "").slice(0, 300);
    appendFileSync(process.env.SMC_HOOK_LOG, JSON.stringify({
      time: new Date().toISOString(), tool: call.tool_name, what,
      effect: rule ? rule.effect : "none", rule: rule ? `${rule.action} ${rule.resource}` : null,
    }) + "\n");
  } catch { /* a log that cannot be written never decides a tool call */ }
}

function main() {
  let call;
  try {
    call = JSON.parse(readFileSync(0, "utf8"));
    const root = process.env.CLAUDE_PROJECT_DIR || path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
    const rules = loadRules(root);
    const rule = evaluate(rules, root, call.tool_name, call.tool_input, call.cwd || root);
    record(call, rule);
    if (!rule) return;
    const said = `opencode.jsonc: ${rule.action} "${rule.resource}" is ${rule.effect}`;
    const instead = allowedInstead(rules, rule);
    const ways = instead.length ? ` Allowed without asking: ${instead.map((way) => `"${way}"`).join(", ")}.` : "";
    if (rule.effect === "deny") answer("deny", `${said}. This repo does not allow it; do not work around it, tell the user what you needed.${ways}`);
    else if (rule.effect === "ask") answer("ask", `${said}: the user decides.${ways}`);
    else answer("allow", said);
  } catch (error) {
    answer("deny", `The permission hook of this repo could not read its rules (${error.message}). Nothing runs until that is fixed: tell the user.`);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
