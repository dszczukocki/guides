# Dev: Plan, Implement, Refactor, Migrate

**Catalogue.** Covers moving from a fuzzy request to shipped and verified code. The examples assume a JVM backend (Java, Spring Boot, Kafka, Postgres, Kubernetes; current LTS and major versions as of late 2026 are Java 25 and Spring Boot 4). Versions are placeholders in the prompts, and the structure works for any stack. All entries follow the [editorial standard](_editorial-standard.md).

The pattern behind every entry is **interview → plan → small verified steps**. Most agent failures here come from skipping the first two.

---

### DEV-PLN-01 · Spec interview (prompt me back, for features)
Tier: experimental · Written: 2026-12

**When to use:** the request fits in one sentence but the feature doesn't. **Not for:** well-specified tickets that have acceptance criteria.
**Naive baseline fails by:** the model starts building at once and silently fills gaps. Ten files later you find it assumed the wrong idempotency key.

```
<feature>{{one_sentence_feature}}</feature>
Context: {{?repo_or_module}} — read the relevant code before asking anything you could answer yourself.
The spec you produce will drive the plan and the tests, so a gap you fill silently now becomes a wrong test later.

Do not write code or a plan yet. Interview me until the spec is unambiguous:
- First list the assumptions you would otherwise make (max 8).
- Then ask questions one at a time, most output-changing first. Offer options with a recommended default so I can answer "default".
- Skip anything you can infer from the code; say what you inferred.
- Cover: inputs/outputs and contracts, failure and retry behaviour, idempotency, data ownership, security/authz, observability, rollout, non-goals.
Stop when another question wouldn't change the design. Then output the spec:
Goal · Non-goals · Acceptance criteria (testable, numbered) · Contracts (API/event schemas) · Failure modes & handling · Open risks · Assumptions A1..An.
Done when every acceptance criterion could become one test today.
```

**Why it works:**
- Ambiguity becomes an explicit choice instead of a silent guess.
- Ordering by "most output-changing first" keeps the interview short.
- Numbered acceptance criteria become test names later.

**Verify:** each acceptance criterion should map to one test you could write today. If one doesn't, it's still ambiguous.
**Variants:**
- agentic: Claude Code plan mode, or a brainstorming/interview skill if you have one installed (e.g. from a plugin), runs this kind of interview. Behaviour varies by version and plugin.
- daily-work version: [META-01](meta-prompting.md#meta-01--prompt-me-back-interview-first).

**See also:** DEV-PLN-02.

### DEV-PLN-02 · Spec → plan (no code)
Tier: experimental · Written: 2026-12

**When to use:** after DEV-PLN-01, or with a solid ticket. **Not for:** one-file changes.
**Naive baseline fails by:** the plan is a list of files to edit, with no failure modes, no rollout, no alternatives, and a big-bang first step.

```
<spec>{{spec}}</spec>
Produce an implementation plan. No code. The team reviews this plan before anyone writes code, and it is then split into agent-sized tasks, so every decision has to be visible here.

First list ambiguities that block the design; if any, ask (max 3) and stop. Otherwise continue with assumptions labelled A1..An.

Sections:
1. Scope / non-goals
2. Design — components touched, data model, API/event contract changes (schemas), Kafka topics/keys/partitioning, idempotency strategy, failure modes and what happens on each
3. Alternatives considered — at least one, with "rejected because"
4. Risks & unknowns — each with a spike that would retire it
5. Test strategy — which level (unit/slice/IT/contract) covers which acceptance criterion
6. Rollout — feature flag, migration order (expand/contract), rollback per step
7. Observability — metrics, logs, alerts that would show it working or broken

Slice vertically: slice 1 is a thin end-to-end path that can ship behind a flag, because it proves the integration before the details pile up.
Mark anything you're unsure about [VERIFY] instead of asserting it.
Done when every acceptance criterion in <spec> maps to a test level in §5 and every failure mode in §2 has a stated handling, or you've stopped with the blocking questions. Max 3 pages.
```

**Why it works:**
- A mandatory alternatives section and a spike per risk stop the plan from being a rationalisation.
- The vertical-slice rule rules out a big-bang start.

**Verify:** read §2's failure modes aloud and ask "what does the consumer do when this happens?". Every failure mode needs an answer in the plan.
**Failure modes:** the plan is over-engineered. Add "prefer the simplest design that meets the acceptance criteria; justify every new component".
**Variants:** spec-driven tooling such as OpenSpec turns DEV-PLN-01…03 into versioned artifacts in the repo: proposal, design, specs and tasks per change, with propose / apply / archive steps. It's worth it when specs must outlive the session and be reviewed like code. For a one-off feature, these prompts are lighter.
**See also:** DEV-PLN-03, [DEV-DOC-01 design review](dev-design-and-docs.md#dev-doc-01--design-review-against-quality-attributes).

### DEV-PLN-03 · Plan → tasks an agent (or a junior) can finish
Tier: experimental · Written: 2026-12

**Naive baseline fails by:** tasks like "implement service layer". They're too big, can't be verified, and their ordering is implicit.

```
<plan>{{approved_plan}}</plan>
Convert into tasks. Each task goes to an agent or a junior engineer with no other context, so anything it needs must be in the task itself. Each task:
id · title · goal (one sentence) · files/modules likely touched · acceptance check (a runnable command or test name) · depends-on · size (≤ one focused session; split anything bigger) · risk (L/M/H).

Order by dependency. Mark which tasks can run in parallel without touching the same files.
Flag any task without a runnable acceptance check as UNFINISHED — don't invent a vague one.
Output a markdown table, then a one-line critical path.
Done when every task has a runnable acceptance check or is marked UNFINISHED.
```

**Why it works:** "runnable acceptance check" is the definition of done that agents otherwise skip. The parallel-safe marking enables fan-out ([AGT-01](agentic-architecture.md#agt-01--orchestrator--workers-with-file-ownership)).
**Verify:** run one acceptance check before implementing. It should fail.

### DEV-IMP-01 · TDD loop with an honest stop condition (agentic)
Tier: experimental · Written: 2026-12

**When to use:** implementing one task from DEV-PLN-03 with an agent that can run tests. **Not for:** exploratory spikes.
**Naive baseline fails by:** the agent writes code, then writes tests that mirror it. When a test fails, it weakens the assertion. It then reports "all tests pass".

```
<task>{{task_from_plan}}</task>
Acceptance check: {{command_or_test}}
I'll review your final summary rather than the whole session, so it must be accurate about what ran and what didn't.

Work test-first:
1. Write the failing test(s) for the acceptance criteria. Run them; show the failure output.
2. Implement the smallest change that makes them pass. Run; show output.
3. Refactor only if it simplifies; re-run.
4. Run the module's full test suite: {{test_command}}.

Rules, with reasons:
- Don't edit or delete an existing test to make it pass, because that converts a real regression into a silent one. If you believe a test is wrong, stop and tell me why.
- Don't add dependencies without asking, because each one is a supply-chain and upgrade cost.
- If the same check fails 3 times with different fixes, stop and report hypotheses instead of trying a 4th — you're guessing.

Done when green, or when you stopped under a rule above; either way end with the summary (≤15 lines) listing: files changed, tests added, what you did NOT run or verify (e.g. ITs needing Docker).
```

**Why it works:**
- Showing the failure first proves the test can fail.
- The 3-strike rule is a circuit breaker against guess-loops.
- The "not verified" list surfaces sandbox gaps instead of hiding them.

**Verify:** look at the step-1 output. If there was no red, there was no TDD. `git diff` the test files: no existing assertion should be weakened.
**Variants:**
- hook: enforce "suite green before stop" with a Stop hook ([BLD §6](building-blocks-skills-subagents-hooks.md#6-hooks-turning-rules-into-law)).
- review: hand the result to the independent reviewer ([templates/agents/independent-reviewer.md](templates/agents/independent-reviewer.md)).

### DEV-REF-01 · Refactor behind a characterization net
Tier: experimental · Written: 2026-12

**When to use:** restructuring code whose behaviour must not change. **Not for:** "improve this code" with no target. Say what's wrong first.
**Naive baseline fails by:** "clean this up" mixes behaviour changes into the refactor, builds red mid-way, and leaves no evidence that behaviour was preserved.

```
Refactor {{target}} to achieve: {{concrete_goal e.g. "extract pricing rules from OrderService so they're unit-testable without Spring"}}.

1. Characterize first: list the observable behaviours of the current code (inputs → outputs, side effects, exceptions, logs/metrics others depend on). Write characterization tests pinning them, against the current public API only — including current bugs, which you list separately rather than fix. A behaviour you can't pin with a test (needs an external system, timing-dependent) goes on an UNPINNED list with how to check it by hand.
   Commit the characterization tests on their own and confirm they're green at that commit, before any production change, because that commit is the proof they describe the old behaviour.
2. Plan the refactor as a sequence of steps where each step compiles and keeps tests green. Name the refactoring for each (extract method, introduce parameter object, move class...).
3. Execute one refactoring step at a time; run tests after each.
4. Output: the step list with test results, the "behaviour preserved" argument (why each characterized behaviour still holds), and the list of bugs found but deliberately not fixed.

No behaviour changes in this task, because mixing them makes review impossible. Propose them as follow-ups.
Done when every characterized behaviour is pinned by a test or listed as UNPINNED, and tests were green after every step. Output ≤1 page plus test output.
```

**Why it works:** characterization tests turn "preserved" from a claim into a check. Writing bugs down separately stops the model from quietly "fixing" behaviour that someone depends on.
**Verify:** the characterization-test commit comes before the first production change in `git log`, and CI (or a local run) was green at that commit. If tests had to change during the refactor, each change needs a reason in the PR: either the test touched internals (fix the test to use the public API) or behaviour changed (the refactor broke the rule).

### DEV-MIG-01 · Major upgrade plan keyed to your observability (Spring Boot / Java / framework)
Tier: experimental · Written: 2026-12

**When to use:** Spring Boot or Java major/minor jumps, Kafka client upgrades, Hibernate majors. **Not for:** patch bumps. Let the dependency bot ([AUT-06](automation-headless-and-ci.md#aut-06--dependency-upgrade-risk-classifier)) handle those.
**Naive baseline fails by:**
- hallucinated "breaking changes" and missed real ones;
- an upgrade done in one leap;
- nobody notices that Micrometer metric names changed, so Grafana dashboards and alerts went silent.

```
Plan the upgrade of this repo from {{from_versions}} to {{to_versions}}. Plan only; don't edit yet. Each step of the plan becomes one PR that the team reviews and deploys separately, so steps must be small and independently verifiable.

0. Deterministic tools first — list the automated migrations that cover this jump and what they leave over: OpenRewrite recipes (e.g. the rewrite-spring `UpgradeSpringBoot_*` recipe for the target version), the `spring-boot-properties-migrator` dependency for renamed properties, and IDE/compiler deprecation reports. The rest of this plan covers only what those tools don't, because a recipe that's run and reviewed beats a hand-written change. If you can't confirm a recipe exists for the target version, say so.
1. Facts — from the official migration guides/release notes for every version in between (cite each; if you rely on memory, mark it [UNVERIFIED — check guide]): BOM changes, transitive upgrades (Hibernate, Jackson, Spring Kafka, Micrometer, Spring Security, Netty), removed/renamed properties and APIs.
2. Inventory — scan the repo. Table: breaking change | how to detect it here (exact rg pattern or property key) | files affected (count + 2 examples) | fix | risk H/M/L.
3. Observability impact — list metric names, tags, log formats and actuator endpoints that change. For each, the dashboards/alert rules/PromQL that reference it ({{?dashboards_and_alerts_path}}). A silent alert is worse than a failing build.
4. Sequence — smallest safe steps, each ending in a green build: e.g. latest patch of current → clear deprecation warnings → Java bump → framework bump → property migration → cleanup. One PR per step, with its verification command.
5. Safety — which tests cover the upgraded surface; characterization tests to add first; rollback per step; canary signals (consumer lag, p99, error rate, GC pauses).
6. Third-party compatibility — each non-framework dependency: COMPATIBLE (cite) | UNKNOWN | BLOCKER.
7. Open questions (max 5).
Done when every breaking change in §2 has a detection pattern and a step in §4.
```

**Why it works:**
- Step 0 lets deterministic code do the mechanical part ("the model proposes, code disposes"). The model handles what's left over.
- Detection patterns turn "breaking changes" into a grep-able checklist.
- §3 catches the failure that actually hurts a Kafka/Prometheus shop: a silent observability regression.
- Marking claims [UNVERIFIED] separates memory from documentation.

**Verify:** run the OpenRewrite recipe in dry-run mode first (`mvn rewrite:dryRun` or the Gradle `rewriteDryRun` task) and review the patch. Run every rg pattern from §2. Zero hits on a change the guide calls "common" deserves a second look. Diff `/actuator/prometheus` output before and after on a staging pod.
**Failure modes:** the model invents property renames. The §1 citation rule is the defence, so check 3 at random.
**See also:** [kubernetes guides](../kubernetes/), [prometheus tutorial](../prometheus-metrics-tutorial.md).

---

## Trust calibration

| Fast to trust | Slow to trust |
|---|---|
| Interview questions and assumption lists | "This is backward compatible" |
| Task decomposition and ordering | Claimed property or API renames between versions |
| Refactoring mechanics (extract, move, rename) | "Behaviour preserved" without characterization tests |
| Test scaffolding and boilerplate | "All tests pass" without the output shown |

## Quick reference

| Task | Entry | Prompt shell |
|---|---|---|
| Fuzzy feature → spec | DEV-PLN-01 | `Don't build yet. List assumptions, then interview me one question at a time.` |
| Spec → plan | DEV-PLN-02 | `Plan only: design, alternatives rejected-because, risks+spikes, test strategy, rollout, observability.` |
| Plan → tasks | DEV-PLN-03 | `Tasks with runnable acceptance checks, deps, parallel-safe marks.` |
| Implement | DEV-IMP-01 | `Red first (show output), smallest green, don't touch existing tests, 3-strike stop.` |
| Refactor | DEV-REF-01 | `Characterize first, green at every step, list bugs found but not fixed.` |
| Upgrade | DEV-MIG-01 | `Inventory with rg patterns + observability impact + stepwise green sequence.` |
