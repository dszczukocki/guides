# Meta-Prompting: prompts that build, fix and test prompts

**Catalogue.** You'll write a lot of prompts, skills and agent briefs. These entries make the model help you write them, without accepting its first draft. They pair with [prompting-fundamentals](prompting-fundamentals.md) (the rubric) and [prompt-evals](prompt-evals-and-maintenance.md) (testing).

---

### META-01 · Prompt me back (interview first)
Tier: experimental · Written: 2026-12

**When to use:** any non-trivial request where you notice you're about to write a long prompt. **Not for:** tasks where you already have a spec.
**Naive baseline fails by:** you write a long prompt that misses the three things that matter, and the model fills those gaps with its defaults.

```
<goal>{{goal_in_one_sentence}}</goal>
Don't start the task yet. The spec you write in step 4 is what you'll then execute (and what I may reuse as a prompt), so a gap filled silently now becomes a wrong result later.
1. List the assumptions you'd otherwise make (max 6).
2. Ask up to 5 questions, ordered by how much the answer changes the output. Give options with a default so I can reply "defaults".
3. Skip any question you can answer from the files/context I've given, because each question costs me time; say what you inferred instead. If nothing is genuinely unclear, say so and go straight to step 4.
4. After my answers, restate the task as a spec: goal · inputs · constraints · output format · success check · what you will NOT do. Ask "Go?" and wait.
Done when the spec holds no assumption I haven't confirmed or defaulted.
```

**Why it works:**
- The assumption list exposes silent guesses.
- Defaults make the interview cheap to answer.
- The restated spec can be reused as a prompt by itself.

**Verify:** the spec from step 4 should score ≥17 on the [rubric](prompting-fundamentals.md#4-the-golden-prompt-rubric-20).
**See also:** [DEV-PLN-01](dev-plan-implement-refactor.md#dev-pln-01--spec-interview-prompt-me-back-for-features), the feature-sized version.

### META-02 · Prompt debugger (bad output → root cause → minimal fix)
Tier: experimental · Written: 2026-12

**When to use:** a prompt gave a bad output and you don't know why. **Not for:** "make my prompt better" with no failing case. Use META-03 for that.
**Naive baseline fails by:** "improve this prompt" makes it longer and more generic, adds caps, and the real cause stays.

```
A prompt produced a bad output. Diagnose why, then propose the smallest fix.
<prompt>{{prompt}}</prompt>
<input>{{input_it_ran_on}}</input>
<bad_output>{{output}}</bad_output>
<what_i_wanted>{{expected_or_what_was_wrong}}</what_i_wanted>

1. Root cause, choosing from: missing context (what fact?) · ambiguous instruction (which words, two readings) · conflicting rules (which) · no output contract · no permission to abstain · leading framing · examples cloned · input not delimited · effort too low/high · the task is two tasks.
   Cite the exact prompt text responsible.
2. Minimal fix as a diff — change as few lines as possible, because big rewrites make it impossible to know what helped.
3. One more input on which the fixed prompt might still fail, and why.
If the prompt is fine and the failure is model capability or bad input, say so.
Done when the root cause quotes the responsible text (or, for an absence, names what is missing and where it belongs), and the diff touches only that spot — or you've said the prompt isn't the cause. Max 20 lines plus the diff.
```

**Why it works:**
- A closed list of causes makes the diagnosis specific.
- The minimal diff keeps changes attributable.
- The "still might fail" input becomes your next eval case.

**Verify:** re-run the fixed prompt on the original input and on the new failing-candidate input, 3 times each.

### META-03 · Prompt improver with test cases
Tier: experimental · Written: 2026-12

**When to use:** a prompt that will be reused, before it goes into a skill, bot or template. **Naive baseline fails by:** "make this prompt better" returns a longer prompt. It adds a persona and "be thorough", and you can't tell whether it actually performs better.

```
Improve this prompt for: {{purpose_and_consumer}}.
<prompt>{{prompt}}</prompt>

1. Score it on this rubric (0–2 each): purpose/consumer · single outcome · sufficient context · success criteria · rules with reasons · output contract · uncertainty policy · examples · input hygiene · no folklore. Quote the text behind each low score.
2. Rewrite it. Remove anything that doesn't change the output (personas, shouting, generic "be thorough"), because every extra line competes for attention with the lines that matter. Add only what the low scores call for. If it already scores ≥17, say so and change only the lowest items; "no rewrite needed" is a valid result.
3. Give 3 test inputs — typical, edge, adversarial/ambiguous — and for each, what a good output must contain or avoid.
Output: score table, rewritten prompt, test cases, 3-line changelog.
Done when each low score is quoted, the rewrite addresses it, and each test input has a pass condition, or you've said no rewrite is needed.
```

**Why it works:** quoting the text behind each score keeps the critique grounded, and the test cases let you judge old against new on evidence rather than on how it reads.
**Verify:** run the old and new prompt on the 3 tests. Keep the new one only if it wins.

### META-04 · Chat → reusable template (or skill)
Tier: experimental · Written: 2026-12

**When to use:** you just had a chat that went well after several corrections, and you'll need it again. **Naive baseline fails by:** saving the first prompt you typed, which misses every correction that made it work.

```
Turn this conversation into a reusable prompt template. I'll run it later in fresh sessions that don't have this chat, so it has to produce the corrected result the first time.
<conversation>{{?transcript}}</conversation>   (leave out to use the current chat)

Output one markdown document with these sections:
1. Template — fixed instructions, including every correction I made mid-chat, because those corrections are the real requirements. Variables as double-brace snake_case slots. Include the template's own output contract.
2. Variables — each slot with an example value and where to get it.
3. Guardrails — 3 inputs where the template would likely fail, and the line in the template that handles each.
4. Eval — 2 sample inputs, each with what a good output and a bad output look like.
5. Home — keep as a prompt, make it a skill, or make it a subagent, based on frequency, need for tools/scripts, and whether it needs a clean context. One line of reasoning.
If two corrections conflict, or one is ambiguous, list it under OPEN and ask instead of picking one. If the chat was a one-off that won't generalise, say so and stop.
Done when every mid-chat correction maps to a template line and OPEN is empty or asked, or you've said the chat is a one-off.
```

**Why it works:** the corrections you made mid-chat are the real specification. Section 5 (Home) routes the result into the right building block ([BLD §1](building-blocks-skills-subagents-hooks.md#1-where-does-this-instruction-belong)).
**Verify:** open a fresh session and run the template on one of the original chat's inputs. It should produce the corrected output on the first try, without any of the mid-chat corrections being repeated.

### META-05 · Skill / subagent description + trigger test
Tier: experimental · Written: 2026-12

**When to use:** writing the `description` of a skill or a subagent. **Naive baseline fails by:** "Helps with database stuff". Then the skill never triggers, or triggers on everything, or overlaps with another skill.

```
Write the description field for a {{kind: skill | subagent}} that {{what_it_does}}.
<existing>{{?names_and_descriptions_of_installed_skills_and_agents}}</existing>

The description is a classifier prompt: it's always in context, and the model decides from it alone whether to load or delegate. So:
- First sentence: what it does, concretely.
- "Use when…" with trigger phrases in the user's own words (including casual phrasings).
- "Not for…" naming the near-miss cases and which other skill handles them.
- ≤ 3 sentences / ~350 characters if possible.
Then give 10 user messages that should trigger it and 10 near-misses that should not (half of them plausible confusions with the skills in <existing>).
If you can't make it distinct from an existing skill in about 3 sentences, say so and propose narrowing or merging instead of writing an overlapping description.
Output: the description in a code block, then a table: message · should trigger (yes/no) · confusable with.
Done when each near-miss names the skill that should handle it, or "none" — or you've proposed narrowing or merging instead.
```

**Why it works:** describing it as a classifier makes the model write for routing, not for marketing. The 20 test messages give you a trigger eval.
**Verify:** run the 20 messages and count misroutes. For a packaged plugin, `claude plugin eval` runs eval cases repeatedly in isolated sessions with and without the plugin, and reports the score delta ([docs](https://code.claude.com/docs/en/plugin-evals), checked 2026-12). The `skill-creator` skill also has trigger-testing support.
**See also:** [BLD §4](building-blocks-skills-subagents-hooks.md#4-skills).

---

## Trust calibration

| Fast to trust | Slow to trust |
|---|---|
| Assumption lists and interview questions | "The improved prompt is better". Test it |
| Diagnosis that quotes the responsible prompt text | Diagnosis without a quote |
| Trigger-phrase brainstorming | Self-assessed trigger accuracy. Run the 20 messages |

## Quick reference

| Task | Entry | Prompt shell |
|---|---|---|
| Unclear request | META-01 | `Don't start. Assumptions, ≤5 questions with defaults, restated spec, "Go?"` |
| Bad output | META-02 | `Root cause from a closed list + quote, minimal diff, one more risky input.` |
| Improve a prompt | META-03 | `Score with rubric + quotes, rewrite, 3 test inputs.` |
| Save a good chat | META-04 | `Fixed instructions incl. my corrections, {{slots}}, failure inputs, prompt/skill/subagent?` |
| Skill description | META-05 | `What · use when (user words) · not for · 10 trigger + 10 near-miss tests.` |
