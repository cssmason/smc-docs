// Cases for permissions.mjs against the rules in opencode.jsonc: node .claude/hooks/permissions.test.mjs
// Each line is a tool call and what the rules must answer: deny, ask, allow, or none (no rule speaks).
import path from "node:path";
import os from "node:os";
import { existsSync, mkdtempSync, readFileSync, rmSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { evaluate, loadRules } from "./permissions.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, "../..");
const rules = loadRules(root);
const at = (relative) => path.resolve(root, relative);
const cases = [
  // main means approved: pushing and the git hooks belong to a person
  ["Bash", { command: "git push origin main" }, "deny"],
  ["Bash", { command: "git push" }, "deny"],
  ["Bash", { command: "scripts/check.sh && git push" }, "deny"],
  ["Bash", { command: "git commit --no-verify -m x" }, "deny"],
  ["Bash", { command: "git commit -n -m x" }, "deny"],
  ["Bash", { command: "SMC_ALLOW_HARNESS=1 git commit -m x" }, "deny"],
  ["Bash", { command: "SMC_ALLOW_BREAKING=1 scripts/check.sh" }, "deny"],
  ["Bash", { command: "git config core.hooksPath /dev/null" }, "deny"],
  // harness files: the person decides
  ["Edit", { file_path: at("scripts/check.sh") }, "ask"],
  ["Edit", { file_path: at(".githooks/pre-commit") }, "ask"],
  ["Edit", { file_path: at(".github/workflows/check.yml") }, "ask"],
  ["Write", { file_path: at("opencode.jsonc") }, "ask"],
  ["Edit", { file_path: at("AGENTS.md") }, "ask"],
  ["Edit", { file_path: at("contracts/AGENTS.md") }, "ask"],
  ["Edit", { file_path: at(".spectral.yaml") }, "ask"],
  ["Edit", { file_path: at("tools/spectral/package.json") }, "ask"],
  ["Edit", { file_path: at(".claude/settings.json") }, "ask"],
  ["Write", { file_path: at(".claude/hooks/permissions.mjs") }, "ask"],
  ["Edit", { file_path: at("CLAUDE.md") }, "ask"],
  ["Edit", { file_path: at("contracts/CLAUDE.md") }, "ask"],
  // the work of this repo: no rule speaks, Claude Code's own mode decides
  ["Edit", { file_path: at("specs/FEAT-0001-network-segments/spec.md") }, "none"],
  ["Write", { file_path: at("contracts/openapi/console-api.yaml") }, "none"],
  ["Edit", { file_path: at("GLOSSARY.md") }, "none"],
  ["Read", { file_path: at("docs/data-design.md") }, "none"],
  ["Bash", { command: "git status --short" }, "none"],
  ["Bash", { command: "scripts/check.sh" }, "none"],
  ["Bash", { command: "scripts/trace.sh FEAT-0001" }, "none"],
  // the two code repos can be read, to see where things stand when cutting tickets, and never changed
  ["Read", { file_path: at("../smc-backend/README.md") }, "allow"],
  ["Grep", { pattern: "x", path: at("../smc-frontend/src") }, "allow"],
  ["Glob", { pattern: "**/*.java", path: at("../smc-backend") }, "allow"],
  ["Edit", { file_path: at("../smc-backend/pom.xml") }, "deny"],
  ["Write", { file_path: at("../smc-backend/scripts/verify.sh") }, "deny"],
  ["Edit", { file_path: at("../smc-frontend/package.json") }, "deny"],
  ["Bash", { command: "ls ../smc-backend" }, "none"],
  ["Read", { file_path: at("../somewhere-else/notes.md") }, "none"],
  // the browser tool
  ["Bash", { command: "agent-browser open https://example.com" }, "ask"],
  ["Bash", { command: "npx agent-browser open https://example.com" }, "deny"],
  ["Bash", { command: "agent-browser connect 9222" }, "ask"],
  ["Bash", { command: "agent-browser connect 9333" }, "deny"],
  ["Bash", { command: "agent-browser cookies" }, "deny"],
  ["Bash", { command: "AGENT_BROWSER_PROFILE=x agent-browser open https://example.com" }, "deny"],
  // skills: this repo's only
  ["Skill", { skill: "grill-with-docs" }, "allow"],
  ["Skill", { skill: "to-spec" }, "allow"],
  ["Skill", { skill: "to-tickets" }, "allow"],
  ["Skill", { skill: "git-commit" }, "allow"],
  ["Skill", { skill: "implement" }, "deny"],
  ["Skill", { skill: "something-from-home" }, "deny"],
];

let failed = 0;
for (const [tool, input, expected] of cases) {
  const rule = evaluate(rules, root, tool, input);
  const got = rule ? rule.effect : "none";
  if (got !== expected) {
    failed++;
    console.log(`✗ ${tool} ${JSON.stringify(input)}: expected ${expected}, got ${got}${rule ? ` (${rule.action} "${rule.resource}")` : ""}`);
  }
}
// the hook as Claude Code calls it: JSON on stdin, a decision on stdout. SMC_HOOK_LOG is the log of the session that
// set it; the checks and the pre-commit hook run this file inside such a session, and the calls made here are not
// that session's tool calls, so they are made without it.
const run = (call, env = {}) => execFileSync("node", [path.join(here, "permissions.mjs")], {
  input: JSON.stringify(call), encoding: "utf8", env: { ...process.env, CLAUDE_PROJECT_DIR: root, SMC_HOOK_LOG: "", ...env },
});
const said = (text) => (text ? JSON.parse(text).hookSpecificOutput.permissionDecision : "none");
const scratch = mkdtempSync(path.join(os.tmpdir(), "smc-hook-test-"));
const sessionLog = path.join(scratch, "session.jsonl");
const askedFor = path.join(scratch, "asked-for.jsonl");
process.env.SMC_HOOK_LOG = sessionLog;
const lines = (file) => (existsSync(file) ? readFileSync(file, "utf8").trim().split("\n").map((line) => JSON.parse(line)) : []);
const protocol = [
  [said(run({ tool_name: "Bash", tool_input: { command: "git push" }, cwd: root })), "deny", "a denied command over stdin"],
  [said(run({ tool_name: "Bash", tool_input: { command: "git status" }, cwd: root })), "none", "a command no rule speaks about"],
  [said(run({ tool_name: "Edit", tool_input: { file_path: "AGENTS.md" }, cwd: root })), "ask", "a relative path is resolved from cwd"],
  [said(run({ tool_name: "Bash", tool_input: { command: "git status" } }, { CLAUDE_PROJECT_DIR: "/nonexistent" })), "deny", "rules that cannot be read"],
];
run({ tool_name: "Bash", tool_input: { command: "git push" }, cwd: root }, { SMC_HOOK_LOG: askedFor });
protocol.push(
  [lines(askedFor).map((line) => `${line.tool} ${line.what}: ${line.effect}`).join(), "Bash git push: deny", "an answer is written to the log that was asked for"],
  [String(lines(sessionLog).length), "0", "lines these cases left in the log of the session they ran in"],
);
rmSync(scratch, { recursive: true, force: true });
for (const [got, expected, what] of protocol) {
  if (got !== expected) { failed++; console.log(`✗ ${what}: expected ${expected}, got ${got}`); }
}
// .claude/settings.json: the hook is only asked about the tools its matcher names, and a few things are refused
// there without asking. The built-in web tools are open (D-123): settings.json neither refuses them nor lets them
// through, so Claude Code asks the person itself, per site for WebFetch (AGENTS.md, rule 8).
const settings = JSON.parse(readFileSync(path.join(root, ".claude/settings.json"), "utf8"));
const asked = new Set((settings.hooks?.PreToolUse ?? []).flatMap((entry) => String(entry.matcher).split("|")));
const refused = new Set(settings.permissions?.deny ?? []);
const named = (list, tool) => (list ?? []).some((rule) => rule === tool || rule.startsWith(`${tool}(`));
const wiring = [
  ...["Bash", "Read", "Grep", "Glob", "Edit", "Write", "NotebookEdit", "Skill"].map((tool) => [asked.has(tool), `the hook is asked about ${tool}`]),
  ...["Bash(git push *)"].map((rule) => [refused.has(rule), `settings.json denies ${rule}`]),
  ...["WebFetch", "WebSearch"].map((tool) => [
    !named(settings.permissions?.deny, tool) && !named(settings.permissions?.allow, tool) && !named(settings.permissions?.ask, tool),
    `settings.json leaves ${tool} to Claude Code's own question`,
  ]),
  [settings.autoMemoryEnabled === false, "auto memory is off"],
];
for (const [holds, what] of wiring) {
  if (!holds) { failed++; console.log(`✗ ${what}`); }
}
const total = cases.length + protocol.length + wiring.length;
console.log(failed ? `${failed} of ${total} cases failed` : `✓ ${total} cases: the rules of opencode.jsonc answer Claude Code's tool calls as expected`);
process.exit(failed ? 1 : 0);
