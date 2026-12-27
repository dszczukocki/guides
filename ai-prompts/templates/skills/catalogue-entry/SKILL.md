---
name: catalogue-entry
description: Draft a new entry for the ai-prompts catalogue, or check an existing one, against its editorial standard (ID, entry template, inclusion criteria, rubric score of 17 or more out of 20). Use when the user wants to add a prompt to ai-prompts/, says "make this a catalogue entry", or asks whether an entry meets the standard. Not for writing general prompts outside the catalogue (use META-03) or for skill descriptions (use META-05).
---
<!-- TEMPLATE. To activate it for this repo, copy it to .claude/skills/catalogue-entry/. It exists so that the catalogue's own standard is applied the same way every time. -->

# Catalogue entry

1. **Read** `ai-prompts/_editorial-standard.md`. It is the contract. Also read the target file, for its ID prefix, existing IDs and tone.
2. **Name the failure.** Write down the naive baseline and what goes wrong with it. If no real failure is fixed, say so and stop. The entry doesn't qualify.
3. **Draft** using the entry template:
   - next free ID in that file's prefix;
   - `Tier: experimental` unless the user confirms 3 or more real uses;
   - `Written: {{year_month e.g. 2027-01}}`. Add `Verified:` only after the user has actually run the prompt on a real input.
4. **The prompt itself must:**
   - use `{{snake_case}}` placeholders, with XML tags only for data;
   - give each rule a reason;
   - state an output contract;
   - permit the empty result (for analytic prompts);
   - require evidence for claims;
   - have an uncertainty policy;
   - contain no vendor names. Tool wiring goes in a dated callout.
5. **Score** the prompt on the rubric in `ai-prompts/prompting-fundamentals.md` §4. Quote the text behind every item scored below 2. Under 17, or a 0 on a blocking item: revise, then re-score.
6. **Check duplication.** Search (`rg`) the folder for overlapping entries. Link to them by ID rather than repeating content.
7. **Output** the entry ready to paste, the rubric table, and where it goes (file and position). Also list any quick-reference row to add to that file's footer and to `ai-prompts/README.md`.

Don't edit files unless the user asks. Propose first.

Done when the entry scores ≥17 with no 0 on items 4, 6 or 7, ends its prompt with a checkable "Done when", and bounds its output.
