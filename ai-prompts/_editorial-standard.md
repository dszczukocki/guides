# Editorial Standard — how entries in this folder are written

The contract every file in `ai-prompts/` follows. Read it before adding or changing an entry. The [`catalogue-entry` skill](templates/skills/catalogue-entry/SKILL.md) applies it for you.

Two kinds of file:
- **Catalogue**: numbered entries with stable IDs you can copy and paste (`dev-*`, `daily-work`, `meta-prompting`, `automation-*`).
- **Playbook**: principles, architecture and workflow (`prompting-fundamentals`, `context-engineering`, `agentic-architecture`, `building-blocks-*`, `agent-safety-*`, `prompt-evals-*`).

Each file says in its first lines which kind it is.

---

## 1. Entry template

Keep each entry to about 60 lines. Leave out a field when it adds nothing. Every prompt ends with a checkable "Done when …" and bounds its main output by count or length. Entries leave out few-shot examples on purpose: the output contract and the `e.g.` hints carry the format, and catalogue examples get cloned into every output. Add 2–4 from your own golden set when an entry goes to production. **Naive baseline**, **The prompt** and **Verify** are always required.

````
### DEV-REV-01 · Short imperative title
Tier: core | experimental · Written: 2026-12 [· Verified: YYYY-MM]

**When to use:** one line. **Not for:** one line.
**Naive baseline fails by:** what "just ask" produces and why that hurts.

```
<the prompt — copy-paste ready, data wrapped in XML tags, {{placeholders}}>
Done when every finding has a triggering scenario, or the result is "No defects found" with what was checked.
```

**Variables:** only the non-obvious ones, plus where to get them.
**Why it works:** 1–3 bullets that name the mechanism (output contract, falsifier, isolation, neutral framing).
**Verify:** a concrete, cheap check you actually run.
**Failure modes:** how it still goes wrong, and the mitigation.
**Variants:** small/fast model · agentic (skill or subagent) · headless (CI, JSON schema).
**See also:** IDs.
````

## 2. Inclusion criteria (all must hold)

1. **Fixes a named failure.** The entry states the naive baseline and what goes wrong with it. If no failure is fixed, the entry doesn't go in.
2. **Has a verification step.** Output you can't check cheaply needs a check written into the entry.
3. **Has an output contract.** It states format, length or order, confidence tagging, and what to leave out.
4. **Allows the empty answer.** For analytic prompts (review, debug, research, triage), "nothing found" and "can't tell from this input" are valid outputs. Without that, the model pads.
5. **Passes the deletion test.** Every line earns its place. No persona magic, politeness padding, shouting or bribes (see [fundamentals §1](prompting-fundamentals.md#1-obsolete--modern)).
6. **Has a model-agnostic core.** The prompt text names no vendor or model. Tool-specific wiring goes in a dated callout.
7. **Contains no secrets or client data.** Use the aliasing rule from the [pentest guide §0](ai-pentest-prompting-guide.md#0-ground-rules-before-you-prompt) (`HOST_A`, `USER_1`).
8. **Scores ≥17/20 on the [rubric](prompting-fundamentals.md#4-the-golden-prompt-rubric-20).** Practise what we preach.

**Tier:**
- `core`: the owner has used it for real at least 3 times with good results.
- `experimental`: plausible and rubric-clean, but not yet battle-tested.

**v1 status (2026-12):** every entry is `experimental`. They were written from design principles and haven't been run yet. Promote an entry to `core` after real use and add `Verified: YYYY-MM`. Delete it if it doesn't hold up.

**Dates:**
- `Written: YYYY-MM`: when the entry was drafted.
- `Verified: YYYY-MM`: when the owner last ran it against a real input and checked the result. Add this only after that has actually happened.

## 3. Placeholders and delimiters

| Convention | Meaning |
|---|---|
| `{{snake_case}}` | Required value |
| `{{?snake_case}}` | Optional. Delete the line if you have nothing |
| `{{snake_case e.g. example}}` | Required value with an example hint. Replace the whole thing |
| `{{snake_case: a \| b \| c}}` | Pick one of the listed values |
| `<diff>{{diff}}</diff>` | XML tags wrap **data** inside a prompt, never variables. Tagged content is treated as untrusted data |

Every placeholder starts with a `snake_case` name. These four forms are the only ones allowed. `<var>` and `[paste]` are banned: `<var>` collides with data tags, and `[paste]` reads like a markdown link.

## 4. IDs

`PREFIX-AREA-NN`, stable forever. If you retire an entry, its ID is never reused.

| Prefix | File |
|---|---|
| `FUN` | [prompting-fundamentals.md](prompting-fundamentals.md) |
| `CTX` | [context-engineering.md](context-engineering.md) |
| `DEV-PLN` / `DEV-IMP` / `DEV-REF` / `DEV-MIG` | [dev-plan-implement-refactor.md](dev-plan-implement-refactor.md) |
| `DEV-REV` / `DEV-TST` | [dev-review-and-test.md](dev-review-and-test.md) |
| `DEV-DBG` / `DEV-PRF` / `DEV-INC` / `DEV-LEG` | [dev-debug-perf-incident.md](dev-debug-perf-incident.md) |
| `DEV-DOC` | [dev-design-and-docs.md](dev-design-and-docs.md) |
| `DAY` | [daily-work.md](daily-work.md) |
| `META` | [meta-prompting.md](meta-prompting.md) |
| `AUT` | [automation-headless-and-ci.md](automation-headless-and-ci.md) |
| `AGT` | [agentic-architecture.md](agentic-architecture.md) |
| `BLD` | [building-blocks-skills-subagents-hooks.md](building-blocks-skills-subagents-hooks.md) |
| `SAF` | [agent-safety-and-permissions.md](agent-safety-and-permissions.md) |
| `EVL` | [prompt-evals-and-maintenance.md](prompt-evals-and-maintenance.md) |
| `PEN` | Reserved for [ai-pentest-prompting-guide.md](ai-pentest-prompting-guide.md) once it is brought up to this standard (no IDs assigned yet) |

## 5. Vendor neutrality and dating

There are three layers, each aging at a different speed:

| Layer | Example | Dating |
|---|---|---|
| Principle | "Allow the empty answer" | Undated. These age slowly |
| Technique / entry | DEV-REV-01 | `Written: YYYY-MM`. Add `Verified: YYYY-MM` once it has actually been run |
| Tool mechanics | settings keys, CLI flags, frontmatter fields | Dated callout with its source: `> Claude Code (docs checked 2026-12, <doc URL>): …` |

- The canonical cross-tool equivalence table lives in [building-blocks §9](building-blocks-skills-subagents-hooks.md#9-cross-tool-equivalence). Other files link to it instead of repeating it.
- `[verify]` marks a tool-specific detail the author wasn't sure of when writing. Check it against current docs before you rely on it.
- "Docs checked" means the claim was compared with the vendor documentation. It doesn't mean it was executed. Docs-checked facts can still be wrong for your installed version.
- `[stale?]`: any `Verified:` or docs-checked date older than 9 months. Re-check it on the next pass.
- On every major model release, re-run the golden sets ([EVL](prompt-evals-and-maintenance.md)) and look for scaffolding to delete ([fundamentals §7](prompting-fundamentals.md#7-scaffolding-expiry-and-rule-budget)).

## 6. Retiring entries

When models start doing the right thing by default, the entry has served its purpose. Move it to a `## Retired` section at the bottom of its file:

```
### DEV-XXX-NN · Title — RETIRED 2027-03
Why retired: baseline no longer fails (golden set 19/20 without the scaffolding, model X).
```

A growing Retired section is a sign the catalogue is being maintained. Most prompt lists only ever grow.

## 7. Footer for catalogue files

Every catalogue file ends with two tables, as the pentest guide does:
1. **Trust calibration**: which outputs in this domain are fast to trust and which are slow to trust.
2. **Quick reference**: task, entry ID, and a one-line prompt shell.
