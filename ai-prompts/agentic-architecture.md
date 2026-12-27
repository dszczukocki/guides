# Agentic Architecture: patterns, trade-offs, failure modes

**Playbook + 4 entries (AGT-01…04).** This file is about when to use multiple LLM calls, agents and subagents, how to wire them, and how they fail. It's written for someone who thinks in distributed systems. The analogies are used where they help, and each one says where it breaks.

Mechanics (skill files, agent definitions, hooks) live in [building-blocks](building-blocks-skills-subagents-hooks.md). Ready-to-copy briefs live in [templates/briefs/](templates/briefs/).

---

## 0. Ground rules

- **Default to the lowest rung that works.** Every extra hop adds latency, cost, and a new place for errors to compound.
- **Agents are distributed systems with non-deterministic nodes.** Retrying a call gives a *different* answer, not the same one. Plan for that.
- **Climb a rung only after a measured failure.** "This might need multi-agent" is not a reason. "Single-agent review missed 4 of 10 seeded bugs" is.
- **Spend tokens on verification before generation.** One independent reviewer usually beats doubling the writer's effort.

---

## 1. The ladder

| Rung | Shape | Climb when | Don't climb when | Rough cost |
|---|---|---|---|---|
| 0 | Single prompt | — | It works. Most tasks stop here | 1× |
| 1 | Prompt chain (fixed steps) | Known steps that each need a different focus or contract | One prompt with a checklist does it | 2–4× |
| 2 | Routing (classify → specialised handler/model) | Input classes differ in handling or cost | Fewer than about 3 classes, or classifying is as hard as the task | ~1.1× + branch |
| 3 | Tool-using agent loop | The next step depends on observation (read code, run tests) | The path is deterministic. Write a script | 5–20× |
| 4 | Orchestrator → workers | Subtasks are independent **and** would pollute one context | Subtasks share heavy state or need tight back-and-forth | 10–50× |
| 5 | Multi-agent (peers, debate, long-lived roles) | You truly need adversarial or diverse judgment, or long autonomy | Almost always. Rung 4 plus an independent reviewer covers most needs | 30×+ |

Cost multipliers are relative and rough. Measure your own.

---

## 2. Pattern catalogue

| Pattern | Use when | Distributed-systems analogy | Where the analogy breaks |
|---|---|---|---|
| Prompt chain / pipeline | Fixed, known stages | Kafka Streams topology, fixed DAG | Stages don't fail loudly. Bad output flows downstream looking valid, and there's no schema registry unless you add a schema check |
| Routing | Different input classes or cost tiers | API gateway, content-based router | The router misclassifies confidently and there's no 404. Log routing decisions and sample them |
| Orchestrator → workers | Dynamic decomposition, independent subtasks | Saga orchestrator, scatter-gather | Workers aren't idempotent. A retry gives a different answer |
| Fan-out / fan-in + verify | Breadth: search, brainstorm, review many files | Scatter-gather + aggregator | No dedup key. Overlapping results need semantic merging, not `distinct()` |
| Evaluator–optimizer (writer ⇄ reviewer) | The quality bar can be stated and checked | CI gate, retry with validation | The validator is non-deterministic. It can pass bad output and invent failures |
| Plan → execute → verify | Long tasks, multi-file changes | `terraform plan` / `apply`, two-phase commit | The plan isn't binding. Execution drifts unless checked against it |
| Parallel diverse brainstorm → synthesis | Open design space | Ensemble, quorum read | Quorum assumes independent failures. The same model and prompt give correlated errors ([§7](#7-diversity-beats-headcount)) |
| Adversarial verification (refuter) | High-stakes claims, security, correctness | Chaos engineering, Jepsen | The adversary is rewarded for finding *something*. Require severity and evidence |
| Human checkpoint | Irreversible actions, scope decisions, taste | Manual approval gate in CD | Humans rubber-stamp when gates are frequent. Keep few, high-signal gates |
| Shared scratch state | Long runs, many workers | Event log, blackboard | No locks or transactions, so the last writer wins. Use append-only, one file per worker |

---

## 3. Decision flowchart

```mermaid
flowchart TD
  A[Task] --> B{One good prompt + checklist works?}
  B -->|yes| Z0[Rung 0. Stop.]
  B -->|no| C{Steps known in advance?}
  C -->|yes| D{Input classes differ in handling/cost?}
  D -->|yes| Z2[Routing → chains]
  D -->|no| Z1[Prompt chain]
  C -->|no| E{Needs to observe env? files, tests, web}
  E -->|no| Z1b[Chain with a planning step]
  E -->|yes| F{Subtasks independent AND context-heavy?}
  F -->|no| Z3[Single tool-using agent]
  F -->|yes| G[Orchestrator → workers]
  Z3 --> H{Quality checkable against a stated bar?}
  G --> H
  H -->|yes| I[Add independent reviewer loop]
  H -->|no| J[Add human checkpoint]
  I --> K{Irreversible / high blast radius?}
  K -->|yes| J
  K -->|no| L[Ship]
```

---

## 4. Context engineering for agents

**Subagents are context firewalls.** A subagent burns its own context on searching, reading and failing, and returns only a compressed result. That keeps the orchestrator's context small and its judgment sharp. This is the main reason to use subagents. Parallelism comes second.

**Freeze the requirement and pass it verbatim.** The orchestrator's paraphrase of the user's request is the biggest single source of drift in multi-hop systems. This is the telephone game: lossy serialisation at every hop. Treat the user's original words as an immutable contract, like a schema in a registry:
- pass them unchanged to every worker and every reviewer;
- briefs *add* context, they never *replace* the requirement;
- reviewers check against the frozen requirement, not against the author's restatement.

**A brief is self-contained.** A subagent starts with nothing. Anything you don't write down, it will guess or re-derive. Use [templates/briefs/subagent-brief.md](templates/briefs/subagent-brief.md):
- goal
- why it matters
- what's already known
- scope (in, out, "Agent B covers X")
- constraints and budget
- output contract with `[verified]` / `[inferred]` tags
- done-when

**Compressed returns.** Workers return conclusions with evidence pointers, not file dumps or process narrative. The orchestrator should be able to act without re-reading what the worker read.

**One output file per worker; the merge step owns the final file.** Shared mutable files lose updates silently.

**Ledger, not memory.** The orchestrator keeps progress and decisions in a plan or ledger file it re-reads. It doesn't rely on its context surviving.

---

## 5. Model tiering and cost

Put the expensive model where the judging happens.

| Role | Tier | Why |
|---|---|---|
| Scouts, breadth search, brainstorm variants | Cheap or fast | They only *propose*. Diversity matters more than depth |
| Synthesis, design, authoring | Strong | Judgment over many inputs |
| Reviewer | Strong, **different framing or family** from the author | Independence ([§7](#7-diversity-beats-headcount)) |
| Classification and routing inside the system | Cheap, low effort | The answer is local |

**Cost math (relative units):**
- 5 cheap scouts (about 1 each) plus 1 strong synthesis (about 5) is about 10 units.
- 5 strong scouts is 25 or more.
- A review loop costs about (writer + reviewer) × rounds. Two or three rounds is normal.
- Past 5 rounds, **the brief is broken, not the draft.**

---

## 6. Review loops: convergence and stop conditions

| Rule | Detail |
|---|---|
| **Stop when** | A *fresh* reviewer reports 0 MAJOR. Fresh means a new instance that sees the artifact, the frozen requirement and the resolved-items log, but not earlier discussion |
| **Hard cap** | 3–5 rounds. Past the cap, escalate to a human with the open MAJORs |
| **Oscillation detector** | A finding fixed in round *k* and back in *k+2* means two requirements conflict. Stop and ask the human |
| **Diminishing returns** | If round *k*'s MAJORs are re-labelled MINORs from earlier rounds, stop |
| **Frozen rubric** | Severity definitions are identical every round, and the editor can't argue findings down |
| **Resolved log** | The reviewer gets the list of resolved items and doesn't re-raise them unless the fix is broken |

Severity rubric. This is the canonical text, quoted word for word from [reviewer-brief](templates/briefs/reviewer-brief.md) and [independent-reviewer](templates/agents/independent-reviewer.md). Change it in all three places or none:
- MAJOR: wrong, misleading, missing a requirement, or would cause a reader to act incorrectly or break production.
- MINOR: unclear, suboptimal, or inconsistent.
- NIT: taste (report at most 5).

---

## 7. Diversity beats headcount

Three reviewers on the same model with the same prompt are closer to **one reviewer sampled three times** than to a quorum. Their errors are correlated, so quorum maths doesn't apply. This is the "same availability zone" lesson.

Real independence needs at least one of these axes to change:

| Axis | How |
|---|---|
| Model / family / tier | A different model reviews than authored |
| Framing | "Refute this" vs "review this". Refuters find different things |
| Information | The reviewer sees the requirement and the artifact, **never the author's reasoning** |
| Ground truth | Run it: tests, linters, type checkers, a real query plan. Execution beats opinion |

A cheaper model with a *different framing* can catch more than a stronger clone.

**Make the reviewer justify approval.** Most rubber-stamping happens because "no issues" costs nothing to say. Require "the 3 places I looked hardest and what I checked there" before a SHIP verdict. The same rule ("0 MAJOR is valid *if justified*") also stops the opposite failure, inventing issues to look useful.

---

## 8. Human checkpoints

Put gates where they pay for themselves:
- **after the spec or plan**, the cheapest place to change direction;
- **before irreversible or outward-facing actions**: push, deploy, send, delete, spend;
- **at the review-loop cap.**

Everywhere else, let the loop run. Frequent gates teach humans to press Enter ([SAF §4](agent-safety-and-permissions.md#4-human-gates-and-approval-fatigue)).

---

## 9. Failure modes

| Failure | Symptom | Cause | Mitigation | DS analogy |
|---|---|---|---|---|
| Duplicated work | Siblings return overlapping findings | Briefs don't partition the space | Named angles plus "Agent B covers X" in each brief | Missing partition key |
| Telephone game | Output far from the user's intent | Each hop paraphrases | Pass the frozen requirement verbatim ([§4](#4-context-engineering-for-agents)) | Lossy serialisation |
| Rubber-stamp reviewer | "LGTM, minor nits" on broken work | Gets the author's summary, no rubric, sycophancy | [Reviewer brief](templates/briefs/reviewer-brief.md), separate context, approval needs evidence | Health check that always returns 200 |
| Invented issues | Reviewer always finds 5 "majors" | Rewarded for volume | Location + quote rule; "0 MAJOR is valid" | Flapping alert |
| Judge–author collusion | Both miss the same class of error | Same model, same blind spots | Change an axis ([§7](#7-diversity-beats-headcount)) | Correlated failure, same AZ |
| Drift from brief | Worker does adjacent "helpful" work | Vague goal, no out-of-scope list | Done-when criterion; orchestrator diffs output against the contract | Scope creep |
| Oscillating loop | Rounds never converge | Conflicting requirements, no cap | Cap, oscillation detector, escalate | Retry storm without a circuit breaker |
| Compounding error | Small early mistake shapes everything | Chain without intermediate checks | Verify at stage boundaries (schema, tests) | Poison message downstream |
| Orchestrator context rot | Forgets constraints late in the run | Holds raw worker dumps | Compressed returns plus ledger file | Unbounded buffer |
| Silent clobber | Workers overwrite a shared file | Shared mutable state | One file per worker; merge step owns the output | Lost update |
| Fabricated verification | "Tests pass", none were run | Claims instead of evidence | Require command plus output excerpt, or the harness runs the checks | Trusting client-side validation |
| Over-climbing | Multi-agent for a one-prompt task | Architecture enthusiasm | Ladder plus measured-failure rule | Microservices for a CRUD app |

---

## Entries

### AGT-01 · Orchestrator → workers with file ownership
Tier: experimental · Written: 2026-12

**When to use:** many independent, context-heavy subtasks, for example "review these 12 modules" or "migrate these 8 services". **Not for:** coupled changes. Use a single agent for those.
**Naive baseline fails by:** one agent does all 12 modules in one context. By module 7 it has forgotten the rules from module 1, and its findings get shallower.

Orchestrator instruction:
```
<requirement>{{user_requirement_verbatim}}</requirement>
You coordinate; workers can't see this conversation or each other, so each brief is everything a worker knows.
Split this into independent subtasks, at most {{max_workers e.g. 5}}. For each, write a self-contained brief using the subagent-brief template: goal, why, known facts, scope (and which sibling covers what), constraints/budget, output contract, done-when.
If the requirement doesn't split into parts that are really independent, say so and do it as one task, because a forced split produces conflicting edits.
Assign each worker its own output file: {{scratch_dir}}/{{task_id}}.md. Workers don't edit shared files, because two writers on one file lose each other's changes.
Pass <requirement> verbatim inside every brief.
After workers return: verify each against its output contract (reject and re-brief once if it's off-contract), then merge into {{final_file}} yourself. Record decisions in {{scratch_dir}}/LEDGER.md.
Report (≤20 lines): per-worker status (done | off-contract | failed), conflicts between workers and how you resolved them, and anything unverified.
Done when every worker's output passed its contract check or is reported as failed, and {{final_file}} covers every part of <requirement>.
```

**Why it works:** each worker's context stays small and on-topic, file ownership prevents lost updates, and verbatim requirements stop drift.
**Verify:** compare 2 worker outputs against their briefs. Off-contract output means the brief was ambiguous.
**See also:** [subagent brief](templates/briefs/subagent-brief.md), [DEV-PLN-03](dev-plan-implement-refactor.md#dev-pln-03--plan--tasks-an-agent-or-a-junior-can-finish) (its parallel-safe marks feed this).

### AGT-02 · Independent reviewer loop (signature)
Tier: experimental · Written: 2026-12

**When to use:** any artifact where quality can be stated: code, docs, plans, this catalogue. **Not for:** taste-only work. Use a human for that.
**Naive baseline fails by:** the author self-reviews, or a reviewer gets the author's summary. The result is LGTM on broken work, or endless nitpicks.

Loop:
```
round = 1
loop:
  author (or fixer) produces/updates artifact
  fresh reviewer gets: artifact paths + frozen requirement + severity rubric + resolved-items log
                       (never the author's reasoning or chat)
  reviewer returns VERDICT: SHIP|FIX, MAJOR/MINOR/NIT with location+quote+fix, "checked-and-fine" list
  if 0 MAJOR → done, stop
  if a resolved item reappears:
     fix was broken (reviewer shows how) → fixer fixes it again, as a normal finding
     it flips back and forth with conflicting rationale → stop, escalate (two requirements conflict)
  if round == cap (3–5) → stop, escalate with open MAJORs
  fixer addresses MAJORs (and cheap MINORs); appends to resolved log
  round += 1
```
Use [templates/briefs/reviewer-brief.md](templates/briefs/reviewer-brief.md) for the reviewer and [templates/agents/independent-reviewer.md](templates/agents/independent-reviewer.md) as a Claude Code subagent definition.

**Why it works:**
- Withholding the author's context is what makes the review independent.
- The fixed rubric keeps "MAJOR" meaning the same thing in every round.
- Requiring justification for approval prevents rubber-stamping.

**Verify:** seed one deliberate MAJOR defect in round 1. If the reviewer misses it, the brief is too weak.
**Failure modes:**
- Reviewer and author share blind spots. Change one axis ([§7](#7-diversity-beats-headcount)).
- The fixer "fixes" by deleting the content. The reviewer checks requirement coverage, not just errors.

### AGT-03 · Parallel diverse brainstorm → synthesis
Tier: experimental · Written: 2026-12

**When to use:** open design spaces, such as "what should this catalogue contain?" or "how could we architect X?". **Not for:** questions with a single correct answer.
**Naive baseline fails by:** one long brainstorm converges early on the first good idea. N identical brainstorms return N copies of it.

```
Scout brief (×N, cheap tier, run in parallel):
  <requirement>{{requirement_verbatim}}</requirement>
  You're one of N scouts; a synthesiser merges your report with the others into one design.
  Your angle: {{distinct_angle}}. Other scouts cover: {{other_angles}} — don't duplicate them, because overlap wastes the fan-out.
  Don't write files; the synthesiser owns the output. Return ≤1500 words: proposals, the 3 most non-obvious ideas, what you're unsure of. A short report is fine if your angle turns out thin.
  Done when every proposal stays within your angle.

Synthesis brief (strong tier):
  <requirement>{{requirement_verbatim}}</requirement>
  <scout_reports>{{scout_reports}}</scout_reports>
  Merge into one design. For each decision: which scouts proposed it, which contradicted it, why you chose. List good ideas you're deliberately dropping and why. Flag ideas only one scout had — they're the value of fan-out; don't average them away.
  Where scouts conflict and the requirement doesn't decide it, mark it OPEN for the human instead of choosing silently.
  Output: decision table (decision · proposed by · contradicted by · rationale), then dropped ideas with reasons, then OPEN items.
  Done when every single-scout idea is in the decision table or the dropped list.
```

**Why it works:** distinct angles partition the space. Telling the synthesiser to keep single-source ideas preserves the diversity you paid for.
**Verify:** take 3 single-scout ideas from the reports. Each should appear in the synthesis, either adopted or in the "deliberately dropped" list with a reason. If any is missing, the synthesis averaged it away.
**Variants:** mix model families or tiers for real diversity ([§7](#7-diversity-beats-headcount)). Full brief: [templates/briefs/synthesis-brief.md](templates/briefs/synthesis-brief.md).

### AGT-04 · Plan → execute → verify with drift check
Tier: experimental · Written: 2026-12

**When to use:** multi-file or multi-hour agent tasks. **Not for:** small, single-step edits.
**Naive baseline fails by:** "implement this feature" gets a working-looking result that quietly differs from what was agreed. Steps get skipped, scope creeps, and checks are claimed but never run. Nothing exists to compare the result against.

```
<requirement>{{requirement_verbatim}}</requirement>
I'll judge the result against PLAN.md, not against your summary, so PLAN.md has to stay true throughout.

Phase 1 (plan, read-only): produce PLAN.md — steps, each with files touched and a verification command. List ambiguities: ask up to 3 questions if the answers would change the plan; otherwise record your assumptions in PLAN.md. Stop for approval.
Phase 2 (execute): implement one plan step at a time. After each step, run its verification and append the command and result to PLAN.md. If you need to deviate from the plan, write the deviation and reason in PLAN.md before doing it, because a deviation written afterwards reads as a justification. If a step's verification fails twice, or the step turns out to be impossible, stop and report instead of improvising around it.
Phase 3 (verify): diff what was done against PLAN.md and `git diff --stat`. Report as a table: step · status (done-verified | done-unverified | deviated | not done) · evidence. Then list checks not run.
Done when every PLAN.md step has a status and evidence in the Phase 3 table.
```

**Why it works:** the plan becomes a contract you can check, and writing deviations down first makes drift visible instead of silent.
**Verify:** Phase 3's diff against `git diff --stat`.

---

## 10. Case study: the workflow that built this folder

The [README](README.md#how-this-folder-was-built) has the history. As an architecture it decomposes like this:

```
5 cheap scouts (distinct angles) ─┐
3 strong scouts (deeper angles) ──┼─► strong author (synthesis + writing) ─► fresh strong reviewer ─┐
                                  │                                          ▲                     │
                                  │                                          └── fixer ◄── MAJORs ─┘
                                  │                                          stop: 0 MAJOR / cap
```

**Patterns used:**
- fan-out with partitioned angles (AGT-03);
- tiering: cheap breadth, strong judgment (§5);
- evaluator–optimizer with fresh reviewers (AGT-02);
- a frozen verbatim requirement passed to author and reviewers (§4).

**Weaknesses, stated honestly:**
- **Correlated blind spots.** All agents come from one model family. Brainstorm diversity came only from framing. Reviewers share the author's priors on what "modern" means.
- **No ground truth.** The output is prose about practices. Nothing runs, so reviewers judge plausibility, not correctness. Tool-specific claims carry `[verify]` for that reason.
- **Synthesis is a bottleneck.** One author decides what survives from 8 reports. Single-scout ideas are the easiest to lose.
- **Cost.** 8 brainstorm scouts (5 cheaper, 3 strong), 1 docs-verification agent, 1 author, and 7 independent review rounds with fixes. It's worth it for a reference document read many times, and overkill for a one-off answer.
- **The loop ran past its own cap.** Seven rounds is beyond the 3–5 in [§6](#6-review-loops-convergence-and-stop-conditions). Rounds 4–6 found only rubric and done-when consistency issues, which is the diminishing-returns signal §6 describes. The lesson: write the rubric's scoring conventions into the brief up front (here they were only written down in round 5), and run a per-block convention checker before the first review.

---

## Trust calibration

| Fast to trust | Slow to trust |
|---|---|
| Worker outputs checked against a contract | "I verified X" without the command and output |
| Reviewer findings with location, quote and fix | Reviewer approval without "where I looked" |
| Fan-out for breadth and recall | Consensus among same-model agents as evidence of correctness |

## Quick reference

| Situation | Pattern / entry |
|---|---|
| Many independent heavy subtasks | AGT-01 orchestrator → workers |
| Quality bar can be stated | AGT-02 reviewer loop |
| Open design space | AGT-03 diverse brainstorm → synthesis |
| Long multi-file change | AGT-04 plan → execute → verify |
| Not sure you need any of this | §1 ladder: rung 0 first |
