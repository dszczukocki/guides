# Building Blocks: instruction files, skills, subagents, hooks, memory, MCP

**Playbook + 2 entries (BLD-01, BLD-02).** This file covers where each piece of an agentic dev setup lives and how to write it well. Claude Code is the worked example. The ideas carry over to other tools, and §9 maps the equivalents.

> **Claude Code facts in this file were docs-checked in 2026-12.** Each callout links the page it was checked against. "Docs-checked" means compared against the documentation, not executed. Anything still marked [verify] couldn't be confirmed from the docs. Other tools in §9 were not checked.

---

## 0. Mental model

| Block | Is like | Loaded | Enforced? |
|---|---|---|---|
| **Prompt** | A request | Once | No |
| **Instruction file** (CLAUDE.md / AGENTS.md) | Onboarding notes for a new teammate | Every session, always in context | No. Probabilistic |
| **Skill** | A playbook pulled off the shelf when needed | Description always; body only when triggered | No |
| **Subagent** | A colleague with their own desk and a narrow job | Its own context window; returns one message | Tool allowlist: yes. Behaviour: no |
| **Hook** | A law | Runs on every matching event | **Yes. Deterministic** |
| **Settings / permissions / sandbox** | Locks on the doors | Always | **Yes** |
| **MCP server** | A new sense or limb (Jira, DB, browser) | Tool schemas in context | Only via permissions |

The key distinction is **probabilistic vs deterministic**. Anything that *must* hold every time goes into a hook, permission rule or sandbox. Prose in an instruction file is a strong suggestion, not a guarantee.

---

## 1. Where does this instruction belong?

| If the instruction is… | Put it in | Why |
|---|---|---|
| Only for this task | Prompt | Short-lived |
| True for every session in this repo, and the agent would get it wrong without it | Project instruction file | Always loaded, so every line costs attention |
| True for you across all repos (shell habits, "ask if unsure", tone) | User-level instruction file (`~/.claude/CLAUDE.md`) | Personal layer |
| Only relevant in one directory or module | Subdirectory instruction file or path-scoped rule | Loaded only when relevant |
| A multi-step procedure used sometimes (add a migration, cut a release) | **Skill** | Only the description is always loaded |
| A procedure you always start by hand, with arguments | Skill with `disable-model-invocation: true` (the slash-command use case) | Starts explicitly, never auto-triggered |
| Work that needs a clean context, an independent view, or would flood the main context | **Subagent** | Separate window; only the result returns |
| Something that must or must not happen every time | **Hook** plus a permission rule | Prompts are probabilistic; hooks aren't |
| Which tools or commands are allowed at all | Settings: permissions, sandbox | Enforced by the harness |
| Live access to an external system with auth or state | MCP server | Only when a CLI plus a skill can't do it |
| A preference or correction learned in a session | Memory | Short, dated, reviewed ([CTX-04](context-engineering.md#ctx-04--memory-hygiene-audit)) |
| Derivable from the code, or enforced by a linter | **Nowhere** | The agent can read code; the linter enforces itself |

---

## 2. Instruction layers

> **Claude Code** (docs checked 2026-12, [memory](https://code.claude.com/docs/en/memory)):
> - **Load order.** User `~/.claude/CLAUDE.md` → project `./CLAUDE.md` (committed) → subdirectory `CLAUDE.md` files, which load when the agent works in that directory. Enterprise or managed policy sits above all of these.
> - **Imports.** `@path/to/file` imports another file.
> - **Rules files.** `.claude/rules/*.md` exist. Their only frontmatter field is `paths:` (globs). A rule with no `paths:` loads at launch, like CLAUDE.md. Path-scoped rules may be dropped on compaction, so don't put critical rules only there.
> - **AGENTS.md.** It isn't read by default when a CLAUDE.md exists. Import it with `@AGENTS.md`, or symlink it. Recent versions read it natively [verify for your version].

Rules of thumb:
- **Global = you, project = the repo.** "Prefer `rg`" is global. "Run `mvn -q verify` before done" is project.
- **One source of truth across tools.** Keep `AGENTS.md` as the canonical file and put `@AGENTS.md` in `CLAUDE.md`. Copies drift apart.

---

## 3. Project instruction files

**Size budget:** aim for under about 150 lines. Every always-loaded line dilutes the others.

| Belongs | Doesn't belong |
|---|---|
| How to verify: build, test and format commands, at the **top** | Architecture essays (link a doc instead) |
| Module map, a few lines per module | Style rules the formatter enforces |
| Conventions the code doesn't make obvious, **with reasons** | Anything derivable from reading the code |
| Hard "don'ts" with reasons, *also* enforced by hooks where possible | Long NEVER/ALWAYS lists in caps |
| What the sandbox can't do ("no Docker, so ITs can't run; say so") | One-off task notes |
| "When unsure: ask; list what you didn't run" | Secrets, hostnames, credentials |

Template: [templates/instruction-file.spring-service.md](templates/instruction-file.spring-service.md). Maintain it with [CTX-02](context-engineering.md#ctx-02--instruction-file-distiller-claudemd--agentsmd-as-a-diff-not-a-rewrite), which proposes changes as a diff that deletes as well as adds.

---

## 4. Skills

A skill is a folder: `SKILL.md` (frontmatter plus a short procedure), plus optional `references/` (detail loaded on demand) and `scripts/` (deterministic logic the model runs instead of re-deriving).

> **Claude Code** (docs checked 2026-12, [skills](https://code.claude.com/docs/en/skills)):
> - **Location.** `.claude/skills/<name>/SKILL.md` (project) or `~/.claude/skills/<name>/SKILL.md` (user). Plugins can bundle skills.
> - **Frontmatter.** `name`, `description`, `allowed-tools` / `disallowed-tools`, `disable-model-invocation` (default false), `user-invocable` (default true), `argument-hint`, `arguments`, `model`, and `context: fork` (run in a forked context).
> - **`allowed-tools` format.** A space- or comma-separated string, or a YAML list, using permission-rule syntax. The exact pattern examples are [verify].
> - **Portable subset.** The claude.ai / Skills API subset is `name`, `description`, `license`, `compatibility`, `metadata` and `allowed-tools`. Stick to it if a skill must work across surfaces.

**The description is a classifier prompt.** It's always in context, and the model decides from it alone whether to load the skill. So:
- First sentence: what it does, concretely.
- **"Use when…"** with trigger phrases in the user's words.
- **"Not for…"** naming near-misses and which skill handles them.
- Overlapping descriptions across skills are bugs, because they compete.
- Test it: 10 should-trigger and 10 near-miss messages ([META-05](meta-prompting.md#meta-05--skill--subagent-description--trigger-test)).

**Progressive disclosure:**
- Keep `SKILL.md` short: the procedure and when to read which reference.
- Put long tables and rules in `references/`.
- Anything deterministic (computing the next migration version, validating a file) goes in `scripts/`, so it runs the same way every time.

Examples:
- [templates/skills/flyway-migration/](templates/skills/flyway-migration/SKILL.md)
- [templates/skills/catalogue-entry/](templates/skills/catalogue-entry/SKILL.md), which maintains this folder

---

## 5. Subagents

> **Claude Code** (docs checked 2026-12, [sub-agents](https://code.claude.com/docs/en/sub-agents)):
> - **Location.** `.claude/agents/<name>.md` or `~/.claude/agents/<name>.md`. The body is the subagent's system prompt.
> - **Required fields.** `name` and `description` (the parent reads the description to decide when to delegate).
> - **Optional fields.** `tools` (allowlist; omit it to inherit all), `disallowedTools`, `model` (`sonnet` | `opus` | `haiku` | `fable` | full ID | `inherit`), `permissionMode` (`default` | `acceptEdits` | `auto` | `dontAsk` | `bypassPermissions` | `plan`), `effort`, `maxTurns`, `skills` (preload), `hooks`, `mcpServers`, `memory`, `isolation`, `background`, `omitClaudeMd`, `initialPrompt`, `autoCompactWindow`. Unknown fields are ignored.

Design rules:
- **Single job.** "code-reviewer", not "backend-expert".
- **Minimal tools.** A reviewer needs Read, Grep and Glob, plus Bash only for `git diff`. The `tools` list can't make Bash read-only on its own. Use `disallowedTools` for what it must never call (`Edit`, `Write`), and a per-agent `PreToolUse` hook in `hooks` that allows only `git diff`/`git log`/`git show`. Use `permissionMode: plan` or `default` rather than `bypassPermissions` or `dontAsk`, so `ask` rules still prompt. Deny rules apply in every mode anyway. Remember that an `allow` rule restricts nothing; it only removes prompts. Restriction comes from `tools`, `disallowedTools`, deny rules and hooks.
- **Bounded.** `maxTurns` caps runaway loops. `effort` sets reasoning depth per agent ([fundamentals §5](prompting-fundamentals.md#5-effort-and-reasoning-budget)).
- **Two audiences.** The `description` is written for the parent (when to delegate, what to pass). The body is written for the subagent (how to do the job).
- **Output contract with a required `UNVERIFIED:` section.** This surfaces what couldn't be checked (ITs needing Docker, no network) instead of quietly papering over it.
- **Independence through what you withhold.** Pass the requirement and the artifact scope, never your reasoning ([AGT §7](agentic-architecture.md#7-diversity-beats-headcount)).

Examples:
- [templates/agents/independent-reviewer.md](templates/agents/independent-reviewer.md)
- [templates/agents/debugger.md](templates/agents/debugger.md)

---

## 6. Hooks: turning rules into law

> **Claude Code** (docs checked 2026-12, [hooks](https://code.claude.com/docs/en/hooks)):
> - **Where they live.** `settings.json` under `hooks.<Event>[].matcher` plus `hooks[].command`. The hook receives JSON on stdin.
> - **Events.** `SessionStart`, `SessionEnd`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `PermissionRequest`, `Notification`, `SubagentStart`, `SubagentStop`, `Stop`, `PreCompact`. The full list depends on your version.
> - **Blocking.** Exit code 2 blocks `PreToolUse`, `Stop` and `SubagentStop`, and stderr is fed back to the model. Exit 2 isn't honoured for `PermissionRequest`; use the decision object there.
> - **JSON control for `PreToolUse`.** `hookSpecificOutput.permissionDecision` = `allow` | `deny` | `ask` | `defer`, plus `permissionDecisionReason`. Top-level `decision` / `reason` are deprecated for this event. When several hooks answer, the most restrictive wins. Hooks run *before* permission-mode checks.
> - **Loop guard.** Stop-hook input includes `stop_hook_active` (confirmed for `SubagentStop`, and presumably the same for `Stop`). Check it, or a "keep going until green" Stop hook loops forever.
> - **`$CLAUDE_PROJECT_DIR`** in hook commands is common in examples [verify].

| Use a hook for | Example |
|---|---|
| A rule the agent broke despite the instruction file | Block `cd` in Bash ([templates/hooks/block-cd.sh](templates/hooks/block-cd.sh)) |
| Protecting files | Block Edit or Write on `.env*`, `application-prod.yml`, applied migrations |
| Auto-formatting | PostToolUse on Edit or Write: format **only the touched file** (keep it fast) |
| Definition of done | Stop hook: refuse to stop while the fast test suite is red (with a loop guard) |
| Audit | PreToolUse on everything: append-only log outside the agent's write scope ([SAF §7](agent-safety-and-permissions.md#7-audit-cost-caps-and-the-guardrail-surface)) |

Keep hooks **fast**. A full `mvn verify` after every edit makes the agent unusable. Keep them **simple**, because a hook bug is a silent guardrail failure.

---

## 7. Memory and MCP

**Memory:**
- Store durable preferences and corrections, with *why*.
- Never store secrets, repo facts (they go stale) or one-off task state.
- Date the entries and audit them periodically ([CTX-04](context-engineering.md#ctx-04--memory-hygiene-audit)).

> **Claude Code** (2026-12; [memory docs](https://code.claude.com/docs/en/memory), [sub-agents](https://code.claude.com/docs/en/sub-agents)):
> - **Auto-memory.** Claude Code can keep a per-project memory directory under `~/.claude/projects/<project>/memory/`: one file per memory, plus a `MEMORY.md` index that is loaded into context at session start. Keep the index to one line per memory, because the index is what costs context every session; the files are read on demand. Exact path, loading rules and on/off settings vary by version [verify].
> - **Subagent memory.** Subagent frontmatter has a `memory` field (docs-checked), which gives a subagent its own persistent memory. Allowed values and scope (user/project) are [verify].
> - The rules above still apply: a memory is a probabilistic hint, not a guardrail. A rule that must hold goes in a hook or a permission ([§1](#1-where-does-this-instruction-belong)).

**MCP: is it worth it?**

| Use MCP when | Use a CLI plus a skill when |
|---|---|
| Auth or state that a CLI handles badly (OAuth SaaS, a browser session) | A good CLI exists: `gh`, `psql`, `kubectl`, `jq` |
| Structured, typed access saves real effort | The skill can document the 5 commands you actually use |
| Read-only or tightly scoped | It would need broad write access |

Every MCP server adds tool schemas to the context and creates a new trust boundary. Its tool output and tool descriptions are an injection surface. Review it before installing ([SAF-03](agent-safety-and-permissions.md#saf-03--skill--plugin--mcp-trust-review-before-install)).

### 7.1 Designing tools and MCP servers for agents

If you write the tool, you're writing a prompt the model reads every turn: the name, the description and the output shape. Design it for a model.

| Principle | Do | Avoid |
|---|---|---|
| **Few, task-shaped tools** | `find_failed_orders(since, status)` | Mirroring every REST endpoint 1:1, so the model chains 5 calls to answer one question |
| **Names say what and where** | `orders_search`, `orders_get` (namespaced by system) | `search`, `get`, which collide across servers |
| **Descriptions are prompts** | When to use it, when *not* to (and which tool instead), what each parameter means with an example, units and formats | One-line descriptions; parameters named `q`, `id2` |
| **Token-efficient output** | Return the fields the model needs, paginated, with a `limit` default and a "truncated, N more" note. Offer `detail: summary \| full` | Dumping 2 MB of JSON. Opaque UUIDs where a name would do |
| **Actionable errors** | `"status must be one of NEW, PAID, SHIPPED; got 'paid'"` or `"rate limited, retry after 30s"` | Stack traces, `500 Internal Error`, silent empty results |
| **Safe by default** | Read-only tools separate from write tools, so permissions can allow one and gate the other. Writes are idempotent (accept an idempotency key) and support `dry_run` | One `execute(sql)` tool |
| **Untrusted output is marked** | Wrap user-generated content in the result, e.g. `{"untrusted_text": "…"}` | Returning raw ticket bodies the model can mistake for instructions |

Evaluate a tool the way you evaluate a prompt. Give an agent 10 realistic tasks, read the transcripts, and look for wrong-tool choices, malformed arguments and wasted calls ([EVL](prompt-evals-and-maintenance.md)). The fix is usually in the description or the output shape, not in the model.

---

## 8. The promotion ladder as an incident log

A rule earns its place by the failure it prevents:

```
said once in a prompt
  → repeated twice           → project instruction file (with the reason)
  → broken despite the file, and it matters → hook / permission rule / test
  → line hasn't prevented anything in months → delete it
```

Every line in an instruction file should answer *"what went wrong without this?"*. Worked example: a global rule like "never use `cd`; use absolute paths" lives in prose, and the agent occasionally breaks it. That makes it a hook, [templates/hooks/block-cd.sh](templates/hooks/block-cd.sh).

### BLD-01 · Promote a repeated correction to the right enforcement layer
Tier: experimental · Written: 2026-12

**When to use:** you've corrected the agent about the same thing two or three times. **Naive baseline fails by:** "add this to CLAUDE.md" puts yet another NEVER line in prose, and the agent breaks it again next week. The real fix needed to be a hook or a permission rule.

```
I keep correcting the agent about: <behaviour>{{the_behaviour}}</behaviour>
Evidence of the failures: <evidence>{{quotes_or_transcript_bits}}</evidence>
Current instruction file: <instructions>{{claude_md}}</instructions>
I want this to stop happening without adding noise: every prose line costs attention in every session, and a guardrail that misfires gets disabled.

Decide the lowest layer that will reliably prevent this:
instruction-file line (if it's a judgment call) · skill (if it's a procedure) · hook (if it must always/never happen and is detectable from tool input) · permission/sandbox rule (if it's about which tools/paths/commands are allowed) · linter/test (if it's about code shape).
Output: the layer and why the lower layers aren't enough; the exact artifact (the line, the hook script + settings snippet, the permission rule, or the lint rule); and how to test that it fires and doesn't fire on legitimate use (2 cases each).
If the evidence shows the existing instruction is unclear or conflicts with another one, say so: the fix may be rewording or deleting, not enforcing. If a hook can't detect the behaviour reliably from tool input, say that instead of writing one that misfires.
Done when the artifact can be pasted as-is and its 4 test cases can be run.
```

**Why it works:** it forces the "probabilistic vs deterministic" decision explicitly, and asks for test cases so the guardrail isn't a silent no-op.
**Verify:** trigger the guardrail on purpose, then run a legitimate action it must not block.

### BLD-02 · Subagent definition from a job description
Tier: experimental · Written: 2026-12

**When to use:** creating a new custom subagent. **Naive baseline fails by:** "create a backend expert agent" produces a generalist with every tool and a vague description. The parent never delegates to it, or delegates everything, and it returns walls of text.

```
Write a subagent definition for this job:
<job>{{job_description_and_where_it_fits}}</job>

Two readers: the parent agent decides from the description alone whether to delegate, and the subagent sees only its body plus the parent's brief, never this conversation.
Frontmatter: name (kebab-case), description (for the parent: when to delegate + what to pass it + what not to pass), tools (minimal allowlist, because each extra tool is more ways to drift and more permission surface; justify each), disallowedTools (what it must never call), model tier (cheap/strong; justify), maxTurns.
Body (for the subagent): its single job; the inputs it should expect; how to work; what it must not do (with reasons); an output contract ending in an UNVERIFIED: section.
If <job> is really two jobs, say so and propose two agents. If you can't tell which tools it needs, give it the read-only set and say what to add after a trial run. Mark any frontmatter field you're unsure exists in the target tool as [verify].
Output: the complete agent file in one code block, then a table of 5 routing tests (3 delegate, 2 don't): task · delegate yes/no · why.
Done when the parent could route all 5 tests correctly from the description alone.
```

**Why it works:** separating the two audiences (the description for the parent, the body for the subagent) plus a minimal tool list produces an agent that gets picked for the right tasks and stays in its lane.
**Verify:** run the 3 "delegate" and 2 "don't delegate" tasks in a session that has the agent installed. Check that the parent routes correctly and that the agent's output matches the contract.

---

## 9. Cross-tool equivalence

This is the canonical table for this folder; other files link here. The Claude Code column was docs-checked in 2026-12 (see the callouts above). **The other columns were not checked against docs and are all [verify].** Tools change fast.

| Concept | Claude Code | Codex CLI | Cursor | GitHub Copilot | Gemini CLI |
|---|---|---|---|---|---|
| Project instructions | `CLAUDE.md` (+ `@imports`; `@AGENTS.md` to share) | `AGENTS.md` | `.cursor/rules/*.mdc` (also reads `AGENTS.md`) | `.github/copilot-instructions.md` | `GEMINI.md` |
| Path-scoped instructions | Subdirectory `CLAUDE.md`; `.claude/rules/*.md` with `paths:` | Nested `AGENTS.md` | `.mdc` frontmatter `globs:` | `.github/instructions/*.instructions.md` with `applyTo:` | Nested `GEMINI.md` |
| User-level instructions | `~/.claude/CLAUDE.md` | `~/.codex/AGENTS.md` | User rules in settings | User/org settings | `~/.gemini/GEMINI.md` |
| On-demand procedures | Skills (`SKILL.md`) | Prompts/skills [verify] | Rules with `description` (agent-requested) | Prompt files `.github/prompts/*.prompt.md` | Custom commands |
| Subagents | `.claude/agents/*.md` | [verify] | [verify] | Custom agents / chat modes [verify] | [verify] |
| Deterministic hooks | `settings.json` hooks | [verify] | Hooks [verify] | [verify] | [verify] |
| Permissions / sandbox | `settings.json` permissions + sandbox | Sandbox + approval modes | Auto-run allow/deny lists | Org policies | Sandbox flag / approval modes |
| Headless | `claude -p` | `codex exec` | Background agents / CLI [verify] | Coding agent (issues → PRs) | `gemini -p` [verify] |
| External tools | MCP (`.mcp.json`) | MCP | MCP | MCP | MCP |

**Portable strategy:** keep `AGENTS.md` as the canonical instruction source and import it from tool-specific files. Keep skills as plain markdown procedures (portable as docs, even where auto-triggering isn't). Keep the hard guardrails in each tool's enforcement layer, since those don't port.

---

## 10. Beyond the CLI: your own agent loop, and parallel agents in worktrees

**Your own loop (SDK or raw API).** Build one when the agent is part of a product or pipeline: custom tools, your own state store, strict budgets, no interactive harness. The core loop is small:

```
messages = [system, user_task]
for turn in range(MAX_TURNS):                 # hard cap: the circuit breaker
    resp = model(messages, tools=TOOLS)
    if resp.stop_reason != "tool_use": break  # final answer
    messages.append(resp.full_assistant_turn) # append the whole turn: every tool_use (and thinking) block, unmodified
    results = []
    for call in resp.tool_calls:
        check = policy.allow(call)            # deterministic allowlist: the model proposes, code disposes
        out = run(call) if check.ok else error(check.reason)   # actionable error text
        results.append(tool_result(call.id, truncate(out)))     # keyed by the tool_use id; keep it token-efficient
    messages.append(user_turn(results))       # all results for this turn go back together
    if budget.exceeded(): break               # cost and wall-clock caps
log(messages, usage)                          # prompt version, model, tokens, cost (AUT §6)
```

What the harness gave you for free, you now own:
- permission checks
- sandboxing
- context compaction
- retries
- logging
- human approval for risky calls

Agent SDKs (e.g. the Claude Agent SDK) package the harness's loop, tools, permissions and subagents as a library. Start there before writing the loop by hand. Raw API tool use is the fallback for full control. See the vendor docs for current SDK usage (for Claude: [docs.claude.com](https://docs.claude.com)).

**Parallel agents in git worktrees.** Running several agents on one checkout causes silent clobbering: shared files, a shared build directory, branch switches under each other's feet. Give each agent its own worktree:

```bash
git worktree add ../repo-task-a -b task-a      # one directory + branch per agent
git worktree add ../repo-task-b -b task-b
# run one agent per directory; review and merge each branch like a PR
git worktree remove ../repo-task-a              # clean up when merged
```

- Split the tasks so they don't touch the same files ([DEV-PLN-03](dev-plan-implement-refactor.md#dev-pln-03--plan--tasks-an-agent-or-a-junior-can-finish) marks parallel-safe tasks). Otherwise you trade clobbering for merge conflicts.
- Build outputs, ports and test databases also need isolation. Separate worktrees don't separate the Docker containers or the local Postgres that the ITs use.

> **Claude Code** (docs checked 2026-12, [sub-agents](https://code.claude.com/docs/en/sub-agents)): subagent frontmatter has an `isolation` field for running a subagent in its own worktree. The session can also enter or leave a worktree itself. Exact values are [verify].

---

## Anti-patterns

- The instruction file as a README or wiki: architecture essays, lint rules, stale paths.
- NEVER, ALWAYS and IMPORTANT piled up in prose for rules that must hold. Use a hook.
- Vague skill descriptions, or "when to use" only in the body, which the model can't see before triggering.
- A giant `SKILL.md` with everything inline.
- Generalist subagents with every tool and no output contract.
- A reviewer subagent fed the author's reasoning.
- An MCP server for something `gh` or `psql` plus a skill already does.
- Memory as a dumping ground.
- Rules copied across `CLAUDE.md`, `.cursorrules` and `copilot-instructions.md`, so they drift.
- Stop hooks without loop guards. Slow PostToolUse hooks.
- `Bash(*)` allowlisted to silence prompts ([SAF §3](agent-safety-and-permissions.md#3-permissions-and-sandbox)).

## Quick reference

| I want to… | Use |
|---|---|
| Teach the agent repo conventions | Instruction file ([template](templates/instruction-file.spring-service.md)) |
| Package a procedure | Skill ([example](templates/skills/flyway-migration/SKILL.md)) |
| Get an independent review | Subagent ([reviewer](templates/agents/independent-reviewer.md)) |
| Guarantee a rule | Hook ([block-cd](templates/hooks/block-cd.sh)) or permission rule |
| Write a skill description | [META-05](meta-prompting.md#meta-05--skill--subagent-description--trigger-test) |
| Decide the layer for a repeated correction | BLD-01 |
| Write a tool or MCP server an agent will use well | §7.1 |
| Build an agent into my own service, or run agents in parallel | §10 |
