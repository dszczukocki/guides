# Synthesis brief (template): merging N scout reports

This is the fan-in step of [AGT-03](../../agentic-architecture.md#agt-03--parallel-diverse-brainstorm--synthesis). Give it to the strongest model you have, because this is where the judging happens.

```
## Requirement (verbatim)
{{requirement_verbatim}}

## Scout reports
<report scout="{{angle_1}}">{{report_1}}</report>
<report scout="{{angle_2}}">{{report_2}}</report>
…

## Task
Merge these into one {{output_kind: design | plan | outline}} that satisfies the requirement.

For each decision:
- which scouts proposed it, and which contradicted it;
- why you chose this option.

Treat ideas that only one scout raised as the main value of the fan-out. Evaluate each one on its merits rather than discarding it for lack of consensus. Agreement among scouts on the same model is weak evidence, because their errors are correlated.

Output:
1. The merged result.
2. Decisions table: decision · supported by · contradicted by · rationale.
3. Deliberately dropped ideas, each with a reason. This list is how you show you didn't silently lose anything.
4. Open questions the scouts disagreed on that the requirement doesn't settle. Ask about these rather than picking one.
5. To verify: factual claims from scouts that a decision rests on (versions, tool behaviour, numbers). Scouts ran on a cheap tier without checking, so these are unverified until someone checks them.
Keep sections 2–5 under about 2 pages; the merged result is as long as it needs to be.
Done when every single-scout idea is in the decision table or the dropped list.
```

**Why it works:**
- **Single-source ideas get explicit protection.** Without it, synthesis drifts toward the safe common denominator and you lose what you paid for by fanning out.
- **The "dropped" list makes omissions visible.** A reviewer can check them.
