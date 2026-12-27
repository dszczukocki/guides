# Subagent brief (template)

A subagent starts with **no context**. Anything you don't write here, it will guess or re-derive. Paste this template, fill it in, and delete any section that has nothing to say. See [AGT §4](../../agentic-architecture.md#4-context-engineering-for-agents).

```
## Requirement (verbatim from the requester; do not paraphrase)
{{user_requirement_verbatim}}

## Your goal
{{goal e.g. "a ranked list of the 5 riskiest modules for the Boot upgrade"}}   (the outcome, not the activity)

## Why it matters / how your output will be used
{{consumer_and_decision e.g. "the orchestrator picks which modules get characterization tests first"}}

## Already known (don't re-derive)
- {{known_facts e.g. paths, decisions already made, dead ends already tried}}

## Scope
In: {{in_scope e.g. infra/, api/}}
Out: {{out_of_scope}}
Siblings: {{sibling_coverage e.g. "Agent B covers security, Agent C covers tests"}}. Don't duplicate them.

## Constraints
- {{environment_rules e.g. "don't edit files", "no network", "absolute paths only"}}
- Budget: {{budget e.g. "≤ 30 tool calls; stop and report if there's no progress after 3 attempts"}}

## Output contract
- Format: {{output_format: table | JSON schema | ≤ N words}}. Write to {{?own_output_file}}, never to a shared file.
- Tag each claim [verified: how] or [inferred].
- Include open questions and what you did NOT check.
- Leave out: a recap of this brief, file dumps, and narration of your process.

## Done when
{{exit_criterion}}
```

**Why each part is there:**
- **Verbatim requirement.** Every paraphrase between agents loses information. Briefs add context; they never replace the requirement.
- **Siblings.** Naming who covers what is the cheapest way to avoid duplicated work.
- **`[verified]` / `[inferred]` tags.** The orchestrator can tell what to trust without re-reading everything.
- **"What you did not check."** Gaps come back as information instead of being smoothed over.
