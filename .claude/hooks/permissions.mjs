#!/usr/bin/env node
// Claude Code PreToolUse hook: applies the permission rules of opencode.jsonc to Claude Code's tool calls.
//
// The rules of this repo are written once, in opencode.jsonc ("permissions", the last matching rule wins).
// OpenCode enforces them itself. Claude Code has rules of its own with another order (deny, then ask, then
// allow), in which "deny .env.*, but allow .env.example" cannot be said. So this hook reads the same list and
// answers for Claude Code: deny, ask (the person decides) or allow. A tool call no rule speaks about gets no
// answer here, and Claude Code's own permission mode decides.
//
//   shell               Bash: the whole command and each part of a compound command; the strictest answer wins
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

function forCommand(rules, root, cwd, command) {
  const whole = String(command || "").trim();
  const parts = whole.split(/&&|\|\||[;|\n]/).map((part) => part.trim()).filter(Boolean);
  let found = null;
  for (const part of new Set([whole, ...parts])) found = stricter(found, decide(rules, "shell", part));
  // Paths outside this repo that the command names: a sibling repo that is off limits stays off limits
  for (const word of whole.split(/\s+/)) {
    const token = word.replace(/^['"(]+|['");]+$/g, "");
    if (!/^(\.\.|\/|~\/)/.test(token) || token.startsWith("//")) continue;
    const file = path.resolve(cwd, token.replace(/^~\//, (process.env.HOME || "~") + "/"));
    if (inside(root, file)) continue;
    const outside = decide(rules, "external_directory", file, file + "/");
    if (outside && outside.effect !== "allow") found = stricter(found, outside);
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
    const rule = evaluate(loadRules(root), root, call.tool_name, call.tool_input, call.cwd || root);
    record(call, rule);
    if (!rule) return;
    const said = `opencode.jsonc: ${rule.action} "${rule.resource}" is ${rule.effect}`;
    if (rule.effect === "deny") answer("deny", `${said}. This repo does not allow it; do not work around it, tell the user what you needed.`);
    else if (rule.effect === "ask") answer("ask", `${said}: the user decides.`);
    else answer("allow", said);
  } catch (error) {
    answer("deny", `The permission hook of this repo could not read its rules (${error.message}). Nothing runs until that is fixed: tell the user.`);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
