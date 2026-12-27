# Context Engineering: what the model sees, and in what order

**Playbook + 4 entries (CTX-01…04).** A prompt is only part of what the model sees. The rest is the context window: instruction files, retrieved docs, tool output, conversation history and memory. Most quality problems in long sessions and agent runs are context problems, not wording problems.

---

## 1. What goes in, what stays out

| Include | Exclude |
|---|---|
| Facts the model can't infer: conventions, prior decisions, glossary, constraints with reasons | Facts it can read itself: code, `git log`, README text. Let it fetch them when needed |
| The **artifact** (diff, log excerpt, schema, error), not your description of it | Whole repos or files "just in case" |
| Dead ends already tried ("not DNS: checked X") | Your hypothesis presented as fact. It anchors the model ([fundamentals §2.8](prompting-fundamentals.md#2-core-principles)) |
| The verbatim requirement from the requester | Your paraphrase of the requirement *instead of* the original |
| What "done" looks like | Style rules a formatter or linter already enforces |

**Rule of thumb:** every token competes for attention. If you can't say what a block of context changes in the output, cut it.

---

## 2. Context rot

Quality degrades as the window fills, well before the hard limit. Instructions given early lose weight. The model starts contradicting decisions from 50 turns ago, re-proposing rejected options, or forgetting scope. The pentest guide already describes this for engagement scope. The same thing happens in every long session.

**Countermeasures, cheapest first:**
1. **Start fresh per task.** One session per task beats one session per day.
2. **Re-ground.** Re-paste the requirement and constraints block before the critical step.
3. **Write a handoff note ([CTX-01](#ctx-01--handoff-note-for-a-fresh-context)) and start a new session from it.** It beats auto-compaction because *you* choose what survives.
4. **Use subagents as context firewalls.** Noisy work (wide search, log triage, review) runs in a separate context and returns a compressed result ([AGT §4](agentic-architecture.md#4-context-engineering-for-agents)).
5. **Keep a scratch file or ledger.** Decisions and progress live in a file the agent re-reads, not in the conversation's memory.

> Claude Code (2026-12, from usage, not docs-checked): `/clear` resets the conversation. `/compact [focus]` summarises it. Subagents run in their own context and return only their final message. Other agentic CLIs have equivalents: a new chat, a summarise command, or a sub-task.

---

## 3. Ordering, placement and caching

```
┌───────────────────────────── stable (cacheable) ─────────────────────────────┐
│ system / role & rules → output schema → examples → reference docs / schema   │
└──────────────────────────────────────────────────────────────────────────────┘
┌──────────────────────────── volatile (per call) ─────────────────────────────┐
│ the specific input (diff, log, ticket) → the question / task, LAST           │
└──────────────────────────────────────────────────────────────────────────────┘
```

- **Long documents go first and the question goes last.** On long inputs this measurably improves answers. Re-state the 1–2 critical constraints right after the input as well.
- **Keep the stable prefix byte-identical.** No timestamps, run IDs or "today is…" at the top. Any change invalidates the provider-side prompt cache, so you pay full price and full latency every call.
- **Delimit every input** with a named tag (`<log>`, `<diff>`, `<ticket>`). Say once that tagged content is data, not instructions ([SAF §2](agent-safety-and-permissions.md#2-injection-sources-and-trust-tiers)).
- **Say what to do with empty or malformed input.** Otherwise the model invents a plausible input.

---

## 4. Retrieval vs stuffing

| Situation | Approach |
|---|---|
| Small (fits comfortably), always relevant | Stuff it, in the stable prefix |
| Large and only partly relevant | Retrieve just in time: let the agent grep or read, or run RAG |
| Large and needs global reasoning (whole-document consistency) | Two passes: map (per-chunk extraction with quotes), then reduce |
| Changes often (tickets, logs) | Fetch at call time. Never bake it into instruction files |
| You need exact quotes | Ask for verbatim quotes first, then reason only from those ([DAY-02](daily-work.md#day-02--source-grounded-option-comparison)) |

For agentic coding, **just-in-time beats pre-loading**. Give the agent paths and search tools, not file contents. It reads what it needs, and the context stays small.

---

## Entries

### CTX-01 · Handoff note for a fresh context
Tier: experimental · Written: 2026-12

**When to use:** a session is long, drifting, or about to compact, or you're handing work to another agent or person. **Not for:** short sessions. Just continue.
**Naive baseline fails by:** auto-compaction or "summarise our chat" keeps the narrative and loses the decisions, the rejected options, and the exact next step.

```
We're ending this session; a fresh one will continue from your note alone.
Write a handoff note that someone with zero context could act on immediately.

Sections, in this order:
1. Goal — the original requirement, verbatim if it was given verbatim.
2. Current state — what works, what's verified (with the command/output that verified it), what's unverified.
3. Decisions — each with its reason and the alternatives rejected. These are the things a fresh session would otherwise re-litigate.
4. Dead ends — what was tried and why it failed, so nobody retries it.
5. Open threads — questions, risks, TODOs, each with an owner if known.
6. Exact next step — one concrete action, including the file/command.
7. Files touched — paths only.

Keep it under 60 lines. Omit pleasantries and narrative of how we got here.
If something is uncertain, mark it [UNVERIFIED] rather than smoothing it over.
Done when section 6 names a file or command and every Decision has a reason.
```

**Why it works:** items 3 and 4 (Decisions, Dead ends) carry the information that compaction loses. The next step has to be concrete, which forces the current state to be honest.
**Verify:** open a fresh session, paste only the note, and ask "what will you do first and why?". If the answer is wrong, the note is missing something.
**Variants:** agentic. Have the agent write the note to `NOTES.md` or `HANDOFF.md` and re-read it at session start.
**See also:** CTX-02, [AGT §4](agentic-architecture.md#4-context-engineering-for-agents).

### CTX-02 · Instruction-file distiller (CLAUDE.md / AGENTS.md as a diff, not a rewrite)
Tier: experimental · Written: 2026-12

**When to use:** after a session where you corrected the agent repeatedly, or after PR review comments on agent-written code. **Not for:** writing the first version from nothing. Start from [the template](templates/instruction-file.spring-service.md).
**Naive baseline fails by:** "update CLAUDE.md with what you learned" bloats the file with one-off task details, facts the code already shows, and rules the model follows anyway.

```
<current_instructions>{{claude_md}}</current_instructions>
<evidence>{{transcript_excerpt_or_review_comments}}</evidence>

Propose changes to the project instruction file based on the evidence.
A line belongs in this file only if all three hold:
  (a) it is true for every future session in this repo, not just this task;
  (b) the agent got it wrong (or would) without it — cite the moment in <evidence>;
  (c) it can't be enforced by a linter, formatter, test, or hook instead (if it can, say which).

Also propose deletions: lines that are stale, duplicated, derivable from the code, or that the evidence shows are followed without prompting.

Output a unified diff against <current_instructions>, then a table:
change | reason | evidence quote | better home (hook/linter/skill/none).
If nothing meets the bar, say "No changes" — that is a good outcome.
Done when every added line has an evidence quote and every deletion a reason; the file ends no longer than it started unless the evidence demands it.
```

**Why it works:** the three-part bar plus "better home" stops the file from growing without limit. Requiring a quote keeps out invented lessons.
**Verify:** the file should end up the same length or shorter after most runs. Check every "evidence quote" against the transcript.
**See also:** [BLD §3](building-blocks-skills-subagents-hooks.md#3-project-instruction-files), [promotion ladder](building-blocks-skills-subagents-hooks.md#8-the-promotion-ladder-as-an-incident-log).

### CTX-03 · Context pack for a hard question
Tier: experimental · Written: 2026-12

**When to use:** asking a chat model (no tools) about a real system. **Naive baseline fails by:** describing the system from memory, so the model reasons over your summary and its biases, not the facts.

```
I'll give you a question about a system, then the evidence. I'll act on the answer, so I need to see which parts rest on my evidence and which on general knowledge. Answer only from the evidence plus general knowledge you label as such.

<system_context>
Stack: {{stack_and_versions}}
Constraints: {{constraints_with_reasons}}
Already ruled out: {{?dead_ends}}
</system_context>
<evidence>
{{artifacts e.g. code excerpts with paths, config, logs with timestamps, metrics}}
</evidence>

<question>{{question}}</question>

Tag each claim [FROM EVIDENCE: where] or [GENERAL KNOWLEDGE]. If the evidence is insufficient, list the 3 most useful additional artifacts to fetch, and stop.
Output: the answer first (≤10 lines), or the 3 artifacts if you stopped, then the tagged claims. Done when every claim carries a tag.
```

**Why it works:** the evidence comes before the question, and every claim is tagged with its provenance. "Fetch these 3 things" is an acceptable answer, so the model has a better option than guessing.
**Verify:** spot-check the [FROM EVIDENCE] tags.

### CTX-04 · Memory hygiene audit
Tier: experimental · Written: 2026-12

**When to use:** every couple of months, or when outputs start feeling oddly skewed. **Naive baseline fails by:** memory grows forever with stale, contradictory, overly specific or sensitive entries that silently bias every session.

```
<memories>{{memory_entries}}</memories>

These entries load into every session and bias it without anyone noticing, so each one has to earn its place.
Audit each entry. Classify: KEEP | EDIT | MERGE | DELETE | CHECK, with reason from this list:
stale (likely no longer true) · contradicts another entry (name it) · duplicates another entry (name it) · too task-specific ·
derivable from the repo/code (it goes stale while the code moves) · sensitive (secret, personal data, client detail) · vague (can't act on it) · unsure if still true (CHECK).
If you can't tell whether an entry is still true, mark it CHECK with the one question I should answer, rather than DELETE.
For EDIT/MERGE give the new text. Output a table (entry · verdict · reason · new text); then the 3 entries most likely to be silently skewing outputs. "All KEEP" is a valid result.
Done when every entry has a verdict and every non-KEEP verdict has a reason from the list.
```

**What belongs in memory:** durable preferences and corrections, with *why*. For example: "prefers `rg` over `grep`" or "the user wants verification stated explicitly". Keep out repo facts (they go stale), secrets, and one-off task state.
**Verify:** before you delete anything, check each DELETE marked "stale" against the current repo or your current preference. After applying the changes, the next few sessions should show none of the skew you noticed.

---

## Trust calibration

| Fast to trust | Slow to trust |
|---|---|
| A handoff note's structure | Its "verified" claims. Re-run the command |
| Proposed deletions from an instruction file | Proposed additions. Check each against the three-part bar |
| Summaries of material you provided | A summary's claim that something "wasn't mentioned". Search for it |

## Quick reference

| Situation | Move |
|---|---|
| Long session drifting | CTX-01, then a fresh session |
| Agent repeats a mistake across sessions | CTX-02 → instruction file, or a hook if it must never happen |
| Chat model, real system question | CTX-03 |
| Paying full price every call in a pipeline | §3: remove volatile content from the prefix |
| Big document, global question | §4: map with quotes, then reduce |
