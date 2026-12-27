# Templates — copy, adapt, then use

These files are **templates to copy into a project**. They aren't live config, and nothing in this folder is loaded by any tool where it sits. Each one is a worked example of the guidance in the playbooks.

Claude Code keys and fields were docs-checked in 2026-12 (each file cites the doc page). Docs-checked does not mean executed: only `hooks/block-cd.sh` and the prompt-lint snippet in [EVL §8](../prompt-evals-and-maintenance.md#8-prompt-lint-cheap-automatable) were run, against sample inputs. Anything still marked `[verify]` must be checked against your installed version before use.

| File | What it is | Copy to (Claude Code) | Explained in |
|---|---|---|---|
| [instruction-file.spring-service.md](instruction-file.spring-service.md) | Project instruction file for a Spring Boot / Kafka / Postgres service | `./CLAUDE.md` (or `AGENTS.md` + `@AGENTS.md` import) | [BLD §3](../building-blocks-skills-subagents-hooks.md#3-project-instruction-files) |
| [agents/independent-reviewer.md](agents/independent-reviewer.md) | Read-only reviewer subagent with a fixed verdict format | `.claude/agents/` | [AGT-02](../agentic-architecture.md#agt-02--independent-reviewer-loop-signature), [BLD §5](../building-blocks-skills-subagents-hooks.md#5-subagents) |
| [agents/debugger.md](agents/debugger.md) | Falsification-debugging subagent | `.claude/agents/` | [DEV-DBG-01](../dev-debug-perf-incident.md#dev-dbg-01--falsification-debugging-signature) |
| [skills/flyway-migration/](skills/flyway-migration/SKILL.md) | Example project skill: description as a classifier, a reference file, script hook-points | `.claude/skills/flyway-migration/` | [BLD §4](../building-blocks-skills-subagents-hooks.md#4-skills) |
| [skills/catalogue-entry/](skills/catalogue-entry/SKILL.md) | Skill that drafts or checks an entry for *this* catalogue against the editorial standard | `.claude/skills/catalogue-entry/` in this repo | [_editorial-standard.md](../_editorial-standard.md) |
| [hooks/block-cd.sh](hooks/block-cd.sh) | PreToolUse hook: blocks `cd` in Bash. Turns a prose rule into an enforced one. Settings snippet in the file header | `.claude/hooks/` + settings | [BLD §6](../building-blocks-skills-subagents-hooks.md#6-hooks-turning-rules-into-law) |
| [settings.permissions.example.jsonc](settings.permissions.example.jsonc) | Permission + sandbox policy sketch (allow / ask / deny) | Merge by hand into `.claude/settings.json` | [SAF §3](../agent-safety-and-permissions.md#3-permissions-and-sandbox) |
| [briefs/subagent-brief.md](briefs/subagent-brief.md) | Self-contained brief for any worker agent | Paste into the Agent/Task prompt | [AGT §4](../agentic-architecture.md#4-context-engineering-for-agents) |
| [briefs/reviewer-brief.md](briefs/reviewer-brief.md) | Reviewer brief built to prevent rubber-stamping | Paste into the reviewer prompt | [AGT §6–7](../agentic-architecture.md#6-review-loops-convergence-and-stop-conditions) |
| [briefs/synthesis-brief.md](briefs/synthesis-brief.md) | Merge N scout reports without averaging away the good ideas | Paste into the synthesis prompt | [AGT-03](../agentic-architecture.md#agt-03--parallel-diverse-brainstorm--synthesis) |

Before you install anything that runs code (hooks, scripts), read it. The same rule applies to third-party extensions ([SAF-03](../agent-safety-and-permissions.md#saf-03--skill--plugin--mcp-trust-review-before-install)).
