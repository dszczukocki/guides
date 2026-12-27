# Dev: Design Review and Engineering Docs

**Catalogue.** This file covers design critique, ADRs, PR descriptions, commit messages and docs. Write-ups fail in two ways: they are **generic**, so they could describe any system, or they are **unfaithful**, so they describe what the model thinks happened rather than what the diff shows. The entries below anchor every claim to an artifact.

---

### DEV-DOC-01 · Design review against quality attributes
Tier: experimental · Written: 2026-12

**When to use:** before building anything with more than one service, topic or datastore involved. **Not for:** settled designs you only want blessed. In that case, run [DAY-05 pre-mortem](daily-work.md#day-05--pre-mortem--grill) instead.
**Naive baseline fails by:** "review my design" produces praise, a generic list of "considerations" (scalability, security, monitoring), and no verdict.

```
Review this design. I'm the author. I want it stress-tested, not approved: find the most serious flaw if one exists. A GO verdict is a valid outcome if you can justify it with the mechanisms you checked.

<design>{{design_doc_or_diagram_description}}</design>
Quality attributes that matter here, in priority order: {{quality_attributes e.g. correctness of money flows > availability > latency p99 < 200ms > cost}}
Constraints: {{team_size_deadline_existing_platform}}

1. Restate the design in 5 lines so I can check you understood it.
2. For each quality attribute: does the design achieve it? The specific mechanism, or the gap. Use the scenario form "when X happens, the system does Y" (e.g. "when the consumer crashes after the DB write but before the offset commit...").
3. Failure modes: partial failures, retries/duplicates, ordering, backpressure, poison input, dependency outage, deploy/rollback mid-flight, schema evolution.
4. Alternatives: the strongest one I didn't choose and when it would be better.
5. Verdict: GO | GO WITH CHANGES (list) | RETHINK (why), and the single biggest risk.
Each issue: severity (MAJOR/MINOR), the scenario, a concrete change. Skip generic advice that applies to every system, because I can't act on it.
If the design is too vague to judge an attribute, mark it UNDERSPECIFIED and name the missing decision instead of assuming one. Ask up to 3 questions only if the gaps block the verdict.
Done when every MAJOR has a scenario and a concrete change, and the verdict is stated, or you've asked the questions that block it.
```

**Why it works:**
- Prioritising the quality attributes means "is it good?" can be answered.
- The scenario form ("when X, then Y") turns vague concerns into testable statements.
- The restatement in step 1 catches misunderstanding before it spoils the critique.

**Verify:** each MAJOR's scenario should be reproducible in a design-level walkthrough or a chaos test.
**See also:** [Kafka topic & event design antipatterns](../kafka-topic-and-event-design-antipatterns.md), [DEV-PLN-02](dev-plan-implement-refactor.md#dev-pln-02--spec--plan-no-code).

### DEV-DOC-02 · ADR that records the forces, not just the decision
Tier: experimental · Written: 2026-12

**Naive baseline fails by:** an ADR with one real option and two straw men, no negative consequences, and invented facts filling the gaps.

```
Draft an ADR from the discussion below. Format: MADR-style.
The reader is an engineer a year from now who wasn't in the discussion and is deciding whether to revisit the decision. They need the forces and the rejected options more than the conclusion.
<discussion>{{thread_meeting_notes_or_design_doc}}</discussion>

Sections: Title (decision as a statement) · Status · Context & forces (the drivers that pulled in different directions) · Options (≥2 genuinely viable, each with pros/cons in terms of the forces; no straw men, because a reader can't re-evaluate a choice that was never real) · Decision & rationale · Consequences — positive AND negative, including what becomes harder · Revisit when (the condition that should reopen this).
Use only facts present in <discussion>; anything missing that the ADR needs goes under "TO VERIFY" rather than being filled in. If the discussion shows only one viable option, say so under Options instead of inventing a second.
Done when each rejected option has a "lost because" tied to a named force. Max 1 page.
```

**Why it works:** stating the forces lets a future reader re-evaluate the decision when the forces change. The "Revisit when" line is what makes an ADR useful later. "TO VERIFY" keeps invented facts out.
**Verify:** someone who wasn't in the discussion reads it and can say why the losing option lost.

### DEV-DOC-03 · PR description from the actual diff
Tier: experimental · Written: 2026-12

**Naive baseline fails by:** the agent writes the PR from its memory of the session. That includes things it tried and reverted, and leaves out the risky part.

```
Write a PR description from the diff — not from memory of the session, because the diff is what reviewers will see.
<diff>{{git_diff_base_head}}</diff>
<ticket>{{?ticket_or_requirement}}</ticket>
<test_evidence>{{?commands_run_and_output}}</test_evidence>

Sections:
- Why (1–3 lines, link the ticket). No ticket → "Why: not provided — author to fill in".
- What changed (bullets grouped by behaviour, not by file)
- Risk & rollout (what could break, flags, migrations, rollback)
- How tested: only from <test_evidence>, because a test run you didn't see can't be reported. Without it, write "Not provided — author to fill in" and list the tests added or changed in the diff. Either way, list what wasn't tested.
- Reviewer focus (the 1–3 places that most need human eyes, with file:line)
No marketing words. If the diff contains changes unrelated to the ticket, list them under "Also in this PR" so they're visible.
Done when every "What changed" bullet maps to a hunk in <diff>.
```

**Why it works:**
- Grounding in the diff removes stale narrative.
- "Reviewer focus" points human attention where it matters.
- "Also in this PR" surfaces scope creep.

**Verify:** every "What changed" bullet maps to a hunk.

### DEV-DOC-04 · Commit message
Tier: experimental · Written: 2026-12

**Naive baseline fails by:** "write a commit message" returns a restatement of the diff ("Update OrderService.java, add method") with no *why*. Unrelated changes get bundled under one vague subject.

```
Write a commit message for the staged diff. The readers are future maintainers running `git log` or `git blame` who won't open the diff; they need to know why the change was made.
<diff>{{git_diff_cached}}</diff>
<why>{{?ticket_or_one_line_reason}}</why>
Conventional Commits. Subject: imperative, ≤72 chars, says what changes for a user/caller of this code. Body (≤6 lines): why (the problem or decision), not a restatement of the diff; mention breaking changes with "BREAKING CHANGE:".
Take the why from <why> or from what the diff itself makes evident (e.g. a test reproducing a bug). If neither gives it, write the subject and put "Why: TODO" in the body rather than inventing a reason.
Output only the message, ready for `git commit -F`. If the diff mixes unrelated changes, output only a split suggestion instead.
Done when the subject is ≤72 chars and the body gives a why or "Why: TODO", or you've output the split suggestion.
```

**Why it works:** a body that says *why* is the only part `git log` can't reconstruct, and the diff often doesn't contain it, so the prompt asks for it and refuses to invent it. The split suggestion catches commits that should have been two.
**Verify:** `git log` six months from now. Does the body explain the change without opening the diff?

### DEV-DOC-05 · Docs from code (README / runbook / module guide)
Tier: experimental · Written: 2026-12

**Naive baseline fails by:** docs that restate the code, list every class, and describe config keys that don't exist.

```
Write a {{doc_type: README | runbook | module guide}} for {{audience e.g. "on-call engineer who's never seen this service"}}.
Read the code and config; don't describe what you didn't read.

Include only what the audience needs to act: purpose (2 lines) · how to run/test locally · config that matters (key, default, effect — copy key names exactly from the code) · operational signals (metrics, logs, alerts, dashboards) · common failures and what to do · who/what depends on this.
Every config key, command and metric name must appear verbatim in the code or build files; cite file:line for each in an HTML comment so it's checkable.
Things the audience needs that the code can't tell you (dashboard links, alert names, owners, escalation paths) go in a "TO FILL IN" list rather than being guessed. A short doc with gaps marked is better than a complete-looking one with invented names.
Done when every key, command and metric has a file:line comment and every gap is in TO FILL IN. Max 2 pages.
```

**Why it works:** citations in HTML comments make the doc verifiable without cluttering it. An audience-first scope stops class-by-class dumps.
**Verify:** grep every cited key and command. Run the "how to run locally" steps exactly as written in a clean checkout.

---

## Trust calibration

| Fast to trust | Slow to trust |
|---|---|
| Structure and phrasing of ADRs, PRs and commits | Facts filled into gaps (versions, numbers, "we agreed") |
| Failure-mode brainstorming in design review | "This design handles X" without a mechanism named |
| Grouping diff changes by behaviour | Config keys and metric names in generated docs |

## Quick reference

| Task | Entry | Prompt shell |
|---|---|---|
| Design review | DEV-DOC-01 | `Attack it against these prioritized quality attributes; "when X, the system does Y"; verdict.` |
| ADR | DEV-DOC-02 | `Forces, ≥2 viable options, negative consequences, revisit-when, TO VERIFY for gaps.` |
| PR description | DEV-DOC-03 | `From the diff only; risk, how tested (what wasn't), reviewer focus file:line.` |
| Commit | DEV-DOC-04 | `Conventional, imperative ≤72, body = why; suggest a split if mixed.` |
| Docs | DEV-DOC-05 | `Audience-first; every key/command verbatim from code with a citation.` |
