# AI Prompts: modern prompting catalogue and agentic architecture

A working reference for using LLMs in **development**, **daily work** and **automation**. It has two parts:
- a catalogue of copy-paste "golden" prompts, each tied to the failure it fixes;
- playbooks for the architecture around those prompts: context, subagents, skills, hooks, safety and evals.

It's written for a senior engineer (Java/Spring, Kafka, Kubernetes, security). Examples use that stack, but the structure carries over to others.

**Status (written 2026-12, v1):**
- **All entries are `Tier: experimental`.** They're built from design principles and reviewed, but none has been run on real work yet. Promote an entry to `core` and add `Verified: YYYY-MM` after you've used it for real ([standard §2](_editorial-standard.md#2-inclusion-criteria-all-must-hold)).
- **Claude Code mechanics were docs-checked in 2026-12.** Callouts link the doc page they were checked against.
- **What's still uncertain** is marked `[verify]`. That covers anything not confirmed in docs, and all non-Claude tools.
- **Nothing here has been executed**, except two scripts tested against sample inputs: the `block-cd.sh` hook and the prompt-lint snippet ([EVL §8](prompt-evals-and-maintenance.md#8-prompt-lint-cheap-automatable)). No prompt has been run against a model.

> **New here?** Read [prompting-fundamentals.md](prompting-fundamentals.md) first (15 minutes). Then jump to the entry you need from the tables below.

---

## The five rules this folder keeps coming back to

1. **Give context, not commands.** Most bad outputs come from missing facts, not missing rules.
2. **Every analytic prompt allows the empty answer and requires evidence.** "No findings" is valid, and every claim cites `file:line`, a quote, or command output.
3. **The model proposes; code or a human disposes.** Rules that must hold go into hooks, permissions, schemas and tests, not prose.
4. **Independence comes from what you withhold.** Reviewers get the requirement and the artifact, never the author's reasoning.
5. **Measure before you climb.** Use one prompt before a chain, and a chain before agents. Add a rung only when the current one fails measurably.

---

## I want to…

### Foundations
| I want to… | Go to |
|---|---|
| Know which 2023 prompting habits to drop, and what replaced them | [prompting-fundamentals §1](prompting-fundamentals.md#1-obsolete--modern) |
| Write or score a prompt properly | [Anatomy](prompting-fundamentals.md#3-prompt-anatomy) · [Rubric /20](prompting-fundamentals.md#4-the-golden-prompt-rubric-20) |
| Stop the model agreeing with everything | [Sycophancy countermeasures](prompting-fundamentals.md#6-sycophancy-the-quietest-failure) |
| Keep long sessions from drifting | [context-engineering](context-engineering.md) · [CTX-01 handoff note](context-engineering.md#ctx-01--handoff-note-for-a-fresh-context) |
| Keep CLAUDE.md / AGENTS.md lean and correct | [CTX-02 distiller](context-engineering.md#ctx-02--instruction-file-distiller-claudemd--agentsmd-as-a-diff-not-a-rewrite) |
| Fix a prompt that gave a bad output | [META-02 prompt debugger](meta-prompting.md#meta-02--prompt-debugger-bad-output--root-cause--minimal-fix) |
| Have the model interview me before it starts | [META-01](meta-prompting.md#meta-01--prompt-me-back-interview-first) |

### Development
| I want to… | Go to |
|---|---|
| Turn a fuzzy feature into a spec, plan and tasks | [DEV-PLN-01…03](dev-plan-implement-refactor.md) |
| Have an agent implement test-first without cheating | [DEV-IMP-01](dev-plan-implement-refactor.md#dev-imp-01--tdd-loop-with-an-honest-stop-condition-agentic) |
| Refactor safely | [DEV-REF-01](dev-plan-implement-refactor.md#dev-ref-01--refactor-behind-a-characterization-net) |
| Plan a Spring Boot / Java major upgrade | [DEV-MIG-01](dev-plan-implement-refactor.md#dev-mig-01--major-upgrade-plan-keyed-to-your-observability-spring-boot--java--framework) |
| Review a PR for real defects, not style | [DEV-REV-01](dev-review-and-test.md#dev-rev-01--diff-scoped-review-for-a-springkafka-service-signature) + [DEV-REV-02 refuter](dev-review-and-test.md#dev-rev-02--second-opinion-refuter-pass) |
| Generate tests that would catch bugs | [DEV-TST-01](dev-review-and-test.md#dev-tst-01--contract-derived-mutation-minded-test-generation) |
| Review SQL or an API change | [DEV-REV-03](dev-review-and-test.md#dev-rev-03--sql--query-review-with-plan-evidence) · [DEV-REV-04](dev-review-and-test.md#dev-rev-04--api-contract-review-consumers-point-of-view) |
| Debug something non-obvious | [DEV-DBG-01](dev-debug-perf-incident.md#dev-dbg-01--falsification-debugging-signature) |
| Investigate latency or throughput | [DEV-PRF-01](dev-debug-perf-incident.md#dev-prf-01--performance-investigation-measure-dont-guess) |
| Triage a live incident, or write the postmortem | [DEV-INC-01](dev-debug-perf-incident.md#dev-inc-01--read-only-incident-triage-k8s--kafka--jvm) · [DEV-INC-02](dev-debug-perf-incident.md#dev-inc-02--blameless-postmortem-from-raw-evidence) |
| Understand unfamiliar code | [DEV-LEG-01](dev-debug-perf-incident.md#dev-leg-01--legacy-code-map-with-provenance) |
| Review a design, write an ADR, PR or commit | [dev-design-and-docs](dev-design-and-docs.md) |

### Daily work
| I want to… | Go to |
|---|---|
| Learn a technology so it sticks | [DAY-01](daily-work.md#day-01--socratic-learning-with-commitment-and-a-misconception-ledger) |
| Compare options with real evidence | [DAY-02](daily-work.md#day-02--source-grounded-option-comparison) |
| Summarise a doc, thread, meeting or RFC for a purpose | [DAY-03](daily-work.md#day-03--purposeful-summary-doc-thread-meeting-rfc) |
| Rewrite text so it doesn't sound like AI | [DAY-04](daily-work.md#day-04--de-slop-rewrite-with-a-style-spec-and-your-own-samples) |
| Stress-test a plan or decision | [DAY-05](daily-work.md#day-05--pre-mortem--grill) · [DAY-06](daily-work.md#day-06--disclosed-bias-pairing-instead-of-be-balanced) |
| Translate PL ↔ EN | [DAY-07](daily-work.md#day-07--pl--en-translation-with-register-glossary-and-back-translation) |
| Plan a week, give feedback, rehearse a negotiation | [DAY-08…10](daily-work.md#day-08--week-plan-with-a-not-doing-list) |
| Get a scheduled morning digest of what is blocking whom | [Personal automation](daily-work.md#personal-automation-daily-work-on-a-schedule) · [DAY-11](daily-work.md#day-11--morning-review-digest) |
| Turn a good chat into a reusable template or skill | [META-04](meta-prompting.md#meta-04--chat--reusable-template-or-skill) |

### Automation
| I want to… | Go to |
|---|---|
| Decide whether a task needs an LLM at all | [automation §1](automation-headless-and-ci.md#1-when-to-automate-and-with-what) |
| Get structured output that doesn't make things up | [§3](automation-headless-and-ci.md#3-structured-output-that-tolerates-not-knowing) |
| Build a CI PR review bot | [AUT-02](automation-headless-and-ci.md#aut-02--ci-pr-review-bot-diff-only-json-upsert-comment) |
| Triage alerts, generate release notes, extract data | [AUT-01](automation-headless-and-ci.md#aut-01--alert-triage-small-model-every-webhook) · [AUT-03](automation-headless-and-ci.md#aut-03--release-notes-with-a-coverage-invariant) · [AUT-05](automation-headless-and-ci.md#aut-05--extraction--data-cleaning-batch) |
| Grade outputs with an LLM judge | [AUT-04](automation-headless-and-ci.md#aut-04--llm-as-judge-one-criterion-per-call) |
| Test and version prompts like code | [prompt-evals-and-maintenance](prompt-evals-and-maintenance.md) |

### Agentic architecture
| I want to… | Go to |
|---|---|
| Decide between one prompt, a chain or agents | [The ladder](agentic-architecture.md#1-the-ladder) · [flowchart](agentic-architecture.md#3-decision-flowchart) |
| Pick a pattern and know how it fails | [Pattern catalogue](agentic-architecture.md#2-pattern-catalogue) · [failure modes](agentic-architecture.md#9-failure-modes) |
| Run a writer → independent reviewer loop until clean | [AGT-02](agentic-architecture.md#agt-02--independent-reviewer-loop-signature) |
| Fan out workers, or brainstorm with many agents | [AGT-01](agentic-architecture.md#agt-01--orchestrator--workers-with-file-ownership) · [AGT-03](agentic-architecture.md#agt-03--parallel-diverse-brainstorm--synthesis) |
| Know where an instruction belongs (prompt, CLAUDE.md, skill, subagent, hook, settings, MCP) | [building-blocks §1](building-blocks-skills-subagents-hooks.md#1-where-does-this-instruction-belong) |
| Write a skill that triggers correctly | [BLD §4](building-blocks-skills-subagents-hooks.md#4-skills) · [META-05](meta-prompting.md#meta-05--skill--subagent-description--trigger-test) |
| Map Claude Code concepts to Cursor, Copilot, Codex or Gemini | [Cross-tool table](building-blocks-skills-subagents-hooks.md#9-cross-tool-equivalence) |
| Design tools or an MCP server that agents use well | [BLD §7.1](building-blocks-skills-subagents-hooks.md#71-designing-tools-and-mcp-servers-for-agents) |
| Build my own agent loop, or run agents in parallel worktrees | [BLD §10](building-blocks-skills-subagents-hooks.md#10-beyond-the-cli-your-own-agent-loop-and-parallel-agents-in-worktrees) |

### Safety
| I want to… | Go to |
|---|---|
| Understand the main risk of tool-using agents | [Lethal trifecta](agent-safety-and-permissions.md#1-threat-model-the-lethal-trifecta) |
| Set up permissions and a sandbox properly | [SAF §3](agent-safety-and-permissions.md#3-permissions-and-sandbox) · [settings sketch](templates/settings.permissions.example.jsonc) |
| Feed web, issue or log content to an agent safely | [SAF-01](agent-safety-and-permissions.md#saf-01--untrusted-content-wrapper) |
| Security-review agent-written code | [SAF-02](agent-safety-and-permissions.md#saf-02--security-review-of-agent-written-diffs) |
| Vet a skill, plugin or MCP server before installing | [SAF-03](agent-safety-and-permissions.md#saf-03--skill--plugin--mcp-trust-review-before-install) |
| Run an AI PR bot in CI without leaking secrets | [SAF §7.1](agent-safety-and-permissions.md#71-ci-bots-that-read-untrusted-prs) |

### Templates (copy into a project)
See [templates/README.md](templates/README.md): instruction file, reviewer and debugger subagents, two skills, a hook, a permissions sketch, and three agent briefs.

### Domain guides
| File | What it's for |
|---|---|
| [ai-pentest-prompting-guide.md](ai-pentest-prompting-guide.md) | Prompting for authorised pentest work: scoping, phase prompts, confidence tagging, trust calibration |
| [../security/web/llm-app-pentest-cheatsheet.md](../security/web/llm-app-pentest-cheatsheet.md) | *Attacking* LLM apps (OWASP LLM Top 10). The defensive counterpart is [agent-safety](agent-safety-and-permissions.md) |

---

## Reading order

1. [prompting-fundamentals](prompting-fundamentals.md): principles, rubric, sycophancy
2. [context-engineering](context-engineering.md): what the model sees
3. The catalogue file for what you're doing today (`dev-*`, `daily-work`, `automation-*`)
4. [agentic-architecture](agentic-architecture.md) → [building-blocks](building-blocks-skills-subagents-hooks.md) → [agent-safety](agent-safety-and-permissions.md)
5. [prompt-evals-and-maintenance](prompt-evals-and-maintenance.md), once a prompt runs unattended or other people depend on it

## ID legend

`FUN` fundamentals · `CTX` context · `DEV-*` development (`PLN` plan, `IMP` implement, `REF` refactor, `MIG` migrate, `REV` review, `TST` test, `DBG` debug, `PRF` performance, `INC` incident, `LEG` legacy, `DOC` design/docs) · `DAY` daily work · `META` meta-prompting · `AUT` automation · `AGT` architecture · `BLD` building blocks · `SAF` safety · `EVL` evals · `PEN` pentest (reserved). IDs are stable and never reused. Full rules are in [_editorial-standard.md](_editorial-standard.md).

**Placeholders:** `{{required}}`, `{{?optional}}` and two more forms, see [editorial standard §3](_editorial-standard.md#3-placeholders-and-delimiters). XML tags such as `<diff>…</diff>` wrap data inside prompts.

---

## How this folder was built

The workflow is described in [agentic-architecture §10](agentic-architecture.md#10-case-study-the-workflow-that-built-this-folder), including its weaknesses:
1. Five fast-tier and three strong-tier brainstorming agents, each with a distinct angle.
2. A strong-tier author synthesised their reports and wrote the files.
3. Fresh, independent strong-tier reviewers checked the result against the original requirement, in a loop until no MAJOR issues remained.

## Contributing

- Follow [_editorial-standard.md](_editorial-standard.md). The [catalogue-entry skill](templates/skills/catalogue-entry/SKILL.md) applies it.
- Every new entry names the naive baseline it beats and gives a way to verify its output.
- When models stop failing the baseline, move the entry to its file's **Retired** section rather than deleting it.
