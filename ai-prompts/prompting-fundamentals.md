# Prompting Fundamentals — what "modern" means in late 2026

**Playbook.** These are the principles every other file in this folder relies on. They're written for current frontier reasoning models and still hold for smaller ones. Where small models differ, the text says so.

The one-line version: **give the model what it can't know (context, purpose, success criteria, and what to do when unsure), and stop giving it what it doesn't need (personas, shouting, step-by-step scripts).**

---

## 0. Ground rules

- **Treat output as untrusted.** Models invent APIs, flags, config keys, CVEs and version numbers. Trust the model on language and structure. Distrust it on facts you could check against an authoritative source.
- **Keep secrets and client data out of prompts.** Alias them instead ([pentest guide §0](ai-pentest-prompting-guide.md#0-ground-rules-before-you-prompt)). Data-routing rules are in [SAF §6](agent-safety-and-permissions.md#6-data-classification--what-may-go-where).
- **An answer is not permission.** The model's willingness to do something doesn't make it in scope, safe or correct.

---

## 1. Obsolete → modern

| 2023 folklore | Why it's obsolete or harmful now | Do this instead |
|---|---|---|
| ALL-CAPS, "CRITICAL!!!", "NEVER EVER" | Current models are highly steerable and overweight shouted rules. You get over-triggering, rigidity and odd refusals | State the rule once, in normal case, with its reason |
| "You are a world-class expert in X" | Adds no information and no accuracy | Describe the situation, audience, stakes and what good looks like. Keep a role only for register or perspective ("review as the on-call owner") |
| Tips, bribes, threats | Folklore. At best no effect, at worst noise | Say why it matters: "This ships Friday; a wrong migration locks the orders table" |
| "Think step by step" on a reasoning model | Duplicates built-in reasoning, burns tokens, can over-constrain | Set the effort or thinking budget. Point at the specific hard spot: "be careful with the retry/commit ordering" |
| Hand-written CoT scripts ("Step 1… Step 7…") | Locks the model into your plan, which may be worse than its own | Give goal, constraints and checks. Prescribe order only when order matters (destructive ops, compliance) |
| Long lists of "don't X, don't Y" | Negations prime the banned thing, contradict each other, and dilute attention | Say what to do instead. Keep 3–5 true hard constraints, each with a reason |
| Five near-identical few-shot examples | The model copies surface form and output collapses to the examples | 2–4 *varied* examples, including an edge case and an "unknown" case, labelled illustrative |
| "Be concise" / "be detailed" | Ambiguous | An output contract: sections, schema, length cap, what to omit |
| "Always give an answer" | Forces the model to make things up | Explicit permission: "If the evidence doesn't support a claim, say so and name what's missing" |
| Silently guessing on ambiguity | Confident wrong work | An uncertainty policy: ask when the cost of being wrong is high, otherwise state assumptions and proceed |
| One mega-prompt for everything | Can't be tested or debugged | Stages, each with its own contract and its own eval |
| "Output JSON only" plus regex scraping | Brittle | Structured outputs or tool schemas, plus validation and one retry ([AUT §3](automation-headless-and-ci.md#3-structured-output-that-tolerates-not-knowing)) |
| Paste everything "just in case" | Context rot: quality drops as irrelevant tokens grow | The minimal sufficient context, loaded just in time ([CTX](context-engineering.md)) |
| Tweak in the chat window until it "feels better" | No evidence and no regression safety | A golden set and versioned diffs ([EVL](prompt-evals-and-maintenance.md)) |

Caps and "IMPORTANT" aren't forbidden. They're a last resort, used after a rule has *demonstrably* failed in your eval. Even then, first check whether the context explains why the rule exists.

---

## 2. Core principles

1. **Context over commands.** Most bad outputs come from missing context, not missing instructions. Before you add a rule, ask what the model didn't know.
2. **Every rule carries its reason.** "Use `Instant` in UTC, because the reports join across three time zones" generalises to cases you didn't list. "Use `Instant`" doesn't.
3. **State success criteria.** Write a definition of done the output can be graded against: "compiles, covers the 3 acceptance cases, no new dependencies."
4. **Use an output contract.** Specify format, ordering, length, confidence tags, and what to omit. When code consumes the output, make the contract machine-checkable.
5. **Allow the empty answer.** "No defects found" is a valid review and "not in the sources" is a valid research result. Without that permission, the model pads.
6. **Require evidence and a falsifier.** Every claim should cite something checkable (`file:line`, a verbatim quote, a command plus its output) and name the scenario that would prove it wrong. This is the most effective single fix for hallucinated findings.
7. **Use an uncertainty policy.** *"If a requirement is ambiguous and getting it wrong is costly, ask up to 3 questions first. Otherwise state your assumptions as A1..An and proceed."*
8. **Frame neutrally.** "This is a race condition, right?" gets agreement. "What failure classes fit this evidence, and what rules each out?" gets analysis.
9. **Phrase constraints positively.** "Write in flowing paragraphs" beats "don't use bullet points".
10. **One outcome per prompt.** Split anything that needs two different kinds of judgment.

---

## 3. Prompt anatomy

Not every prompt needs every section. A two-line ad-hoc question needs sections 2 and 10. A prompt that runs 1 000 times in CI needs all of them.

```
# {{prompt_id}}  v{{semver}}   owner: {{owner}}   effort: low|medium|high
## 1. Situation & purpose     why this exists, who consumes the output, stakes
## 2. Task                    one outcome, stated as a goal, not a procedure
## 3. Context                 facts the model can't infer: conventions, schema, glossary, prior decisions
## 4. Inputs                  delimited + labelled; say which are untrusted data
<diff>{{diff}}</diff>
## 5. Constraints             3–5 hard limits, each "… because …"
## 6. Success criteria        checkable definition of done
## 7. Method hints (opt.)     only the non-obvious: order that matters, preferred tools, the verification step
## 8. Examples (opt.)         2–4, varied, one edge case, one "can't tell" case
## 9. Uncertainty policy      say so + what would resolve it; ask ≤3 if blocked, else state assumptions
## 10. Output contract        format/schema, order, length, omissions, where reasoning goes vs the answer
```

**Placement:**
- Put long documents at the top and the question at the bottom. That measurably helps on long inputs.
- Put stable text first and volatile input last. This is also the cache-friendly order ([CTX §3](context-engineering.md#3-ordering-placement-and-caching)).
- Say what to do when an input is empty or malformed.

---

## 4. The golden-prompt rubric (/20)

Score each item 0 (absent), 1 (partial) or 2 (clear).

| # | Criterion | 2 points looks like |
|---|---|---|
| 1 | Purpose and consumer | Says why the task exists and who or what consumes the output |
| 2 | Single outcome | One goal, stated as an outcome |
| 3 | Sufficient context | Everything non-inferable is present, nothing irrelevant |
| 4 | **Success criteria** ⛔ | Checkable; you could grade the output against it |
| 5 | Rules carry reasons | Short list, positive phrasing, each rule with a "because" |
| 6 | **Output contract** ⛔ | Format, order, length and omissions explicit; machine-checkable if code reads it |
| 7 | **Uncertainty policy** ⛔ | Permits "I don't know" or empty results; says when to ask and when to assume |
| 8 | Examples | Varied with an edge case, or deliberately omitted |
| 9 | Input hygiene | Inputs delimited; untrusted content marked as data |
| 10 | Calibrated effort, no folklore | Effort set on purpose; no shouting, bribes, fake personas or boilerplate CoT |

**Bands:**
- 17–20: ship.
- 13–16: usable; fix the lowest-scoring items.
- 9–12: rewrite.
- Below 9: start over.

**Scoring conventions.** Item 4 scores 2 only with an explicit, checkable "done when". Item 8's "deliberately omitted" means the prompt or its metadata says why (this catalogue does it once, in the [editorial standard](_editorial-standard.md#1-entry-template)). Item 9 scores 1 if any pasted free-form input (logs, docs, diffs, threads) sits outside tags; short parameters such as names and versions can stay inline. Item 10's "calibrated" requires a bounded main output, by count or length.

⛔ **Blocking items.** A 0 on item 4, 6 or 7 caps the prompt at "usable", whatever the total.

The rubric measures prompt hygiene, not outcomes. If a prompt scores 19 here but fails its golden set, believe the golden set ([EVL](prompt-evals-and-maintenance.md)).

---

## 5. Effort and reasoning budget

There are two separate dials, and neither of them is a phrase in the prompt:
- **Model choice:** which model or tier runs the task, small/fast vs frontier. This sets the capability ceiling and the price per token.
- **Effort:** how much that model reasons before answering. It's set with an effort parameter or a thinking budget, and controls depth, latency and cost within the chosen model.

Use them independently. A strong model at low effort is often better for a well-specified rewrite than a small model at high effort.

| Task shape | Model | Effort | Why |
|---|---|---|---|
| Classification, extraction, reformatting | Small/fast | Low | The answer is local. More reasoning adds latency, and occasionally creativity you don't want |
| Writing and rewriting with a clear spec | Mid or strong | Low–medium | Quality comes from the spec and samples, not from deliberation |
| Code review, debugging, design trade-offs | Strong | High | Multi-step causal reasoning, and errors are expensive |
| Synthesis and judgment over many inputs | Strongest | High | This is where the judgment happens, so spend here ([AGT §5](agentic-architecture.md#5-model-tiering-and-cost)) |

> **Claude Code** (docs checked 2026-12, [sub-agents](https://code.claude.com/docs/en/sub-agents)):
> - **Model:** set per session with `/model`, or per subagent with the frontmatter `model:` field.
> - **Effort:** set per subagent with the frontmatter `effort:` field. A session-level `/effort` command may exist [verify].
>
> Other tools expose `reasoning_effort` or thinking-budget parameters that work much the same way.

To point reasoning at something, name the hard spot: *"The subtle part is whether the offset commit can happen before the DB write. Check that path carefully."* That beats any generic "think hard".

---

## 6. Sycophancy: the quietest failure

The symptoms are agreeing with a wrong premise, praising bad code, caving on pushback, and softening review findings.

| Countermeasure | Prompt line |
|---|---|
| Counter-argument before the verdict | *"Before your recommendation, give the strongest case against it."* |
| Hide your preference | Present options as A/B without saying which one is yours. Ask "what's wrong with this?" instead of "is this good?" |
| Evidence per claim | *"Cite file:line or quote for each point; drop points you can't cite."* |
| Hold position under pressure | *"If I push back without new evidence, keep your answer and say what evidence would change it."* |
| Separate evaluating from implementing | Evaluate in one turn or context, implement in another. An author grading its own work is not a review |
| Independent critic | A fresh-context reviewer with a different brief ([AGT-02](agentic-architecture.md#agt-02--independent-reviewer-loop-signature)) |
| Test it | Put a pushback case in the golden set ([EVL §1](prompt-evals-and-maintenance.md#1-golden-set-recipe-20-cases)) |

"Are you sure?" isn't a countermeasure. The model flips. Ask for a falsification test instead: *"What observation would prove your answer wrong? How do I check it?"*

---

## 7. Scaffolding expiry and rule budget

**Rule budget (a heuristic, not a measured threshold).** In practice, once a prompt carries more than about 7 hard constraints, compliance with each one tends to drop. Your golden set tells you where the real limit is for your prompt and model. When you hit the budget, don't add an 8th rule. Do one of these instead:
- **Split** the prompt into stages.
- **Move** the rule into tooling: a JSON schema, a hook, a linter or a test (see [promotion ladder](building-blocks-skills-subagents-hooks.md#8-the-promotion-ladder-as-an-incident-log)).
- **Delete** a rule the model already follows unprompted.

**Scaffolding expiry.** Every rule in a long-lived prompt should record the failure that caused it:

```
- Use only table names that appear in <schema>, because the model invented tables (case #14).
  <!-- rule added v1.2, 2026-08 -->
```

At each model upgrade, delete one rule at a time and re-run the golden set. Remove any rule whose deletion changes nothing. This is dead-code removal for prompts, and it's the cure for folklore piling up. Old prompts collect workarounds that over-constrain stronger models.

---

## 8. Two cheap, high-leverage tricks

**Delta from default.** Use it for emails, designs, plans and READMEs:
```
First write what you'd produce with no guidance at all (≤150 words).
Then list what's generic about it — what any model would write for anyone.
Then rewrite it so that every generic part is replaced by something specific to {{context}}.
Output only the final version and a 3-line list of what changed.
```
Why: it exposes the model's default prior so your constraints can target it, instead of guessing at it.

**Ask for the check, not just the answer.** Use it anywhere facts matter:
```
For each claim, give the cheapest command, query or doc lookup that would confirm it.
```
Why: it turns the model from an oracle into an accelerator. You verify fast, and the model is pushed toward claims that can be checked.

---

## Trust calibration

| Fast to trust | Slow to trust, verify every time |
|---|---|
| Restructuring, rewording, summarising text you provided | API names, config keys, CLI flags, version-specific behaviour |
| Explaining code or a stack trace you pasted | "This is safe / correct / backward compatible" |
| Generating options and checklists | Counts, dates, "all occurrences" claims |
| Format conversion | Anything the model says it "ran" or "checked" without showing output |

## Quick reference

| Situation | Move |
|---|---|
| Output generic | Add context (audience, stakes, prior decisions), or use the delta-from-default trick |
| Output padded with weak findings | Allow the empty answer, require evidence and a falsifier |
| Model guessed wrong on something ambiguous | Add an uncertainty policy: ask ≤3, or state assumptions |
| Model agrees with everything | §6: hide your preference, counter-argument first |
| Prompt keeps growing | §7: rule budget, move rules into tooling, expire scaffolding |
| Not sure a prompt is good | Score it with §4; better, run it on 5 real inputs ([EVL](prompt-evals-and-maintenance.md)) |
| Bad output and you don't know why | [META-02 prompt debugger](meta-prompting.md#meta-02--prompt-debugger-bad-output--root-cause--minimal-fix) |
