# Authoring brief for project pages

This file is the single source of rules for all writers and reviewers of `projects/*.md`.

## Target learner

- Mid or senior backend developer. Knows Java well. Knows some Python and Bash.
  Uses Git, Docker, Kubernetes and Kafka at work as a *user*, not as an expert.
- New to Rust and Go internals, systems programming, deep networking, security
  engineering, and AI agent tooling.
- Has evenings and weekends. Works on a MacBook (Apple Silicon). Linux VMs
  (Lima, OrbStack, UTM, Multipass) or a cheap VPS are available.
- Goal: real skill that transfers to work, interviews and a portfolio.

## Difficulty calibration (most important rule)

- A project must be a **stretch, but doable**. The learner must not drown.
  The learner must not be bored.
- Each project has a clear **MVP** (the mandatory steps) that a motivated learner
  finishes in the stated time. Optional steps add depth for those who want it.
- Do not propose "build a production database" or "write an OS". Scope it down:
  "build a key-value store with a write-ahead log and crash recovery".
- Do not propose tutorial-level work ("hello world REST API").
- Use these size labels:
  - **S** — 1–2 days
  - **M** — 1–2 weekends
  - **L** — 3–4 weekends
  - **XL** — 5–8 weekends (use rarely)
- Use these difficulty labels: **★☆☆** approachable, **★★☆** stretch, **★★★** hard.

## Language: ASD-STE100 Simplified Technical English (adapted)

- Short sentences. Procedural sentences: max 20 words. Descriptive: max 25 words.
- One instruction per sentence. Use the imperative for steps ("Write", "Add", "Measure").
- Active voice. Simple present tense.
- One word = one meaning. Do not use synonyms for the same thing.
- Avoid phrasal verbs and idioms ("set up" → "configure"/"install", "figure out" → "find").
- Technical names (product names, APIs, protocols) are allowed as they are.
- **Quality over word limits.** When a concept is important for the learner
  (a pitfall, a "why", a safety warning), explain it fully. Clarity wins.
- No marketing tone. No filler ("In today's fast-paced world...").

## Accuracy rules

- Only name language or tool features that you are sure exist in the stated version.
  - Python 3.15 (released Oct 2026). See `../programming/python/Python 3.15 What's New (Practical).md`
    in this repo for features. Free-threaded build and JIT exist since 3.13/3.14.
  - Java 25 (LTS, Sept 2025). Virtual threads (final since 21), scoped values (final in 25),
    structured concurrency (still preview in 25), compact source files and instance main methods
    (final in 25), module import declarations (final in 25), flexible constructor bodies (final in 25),
    FFM API (final since 22), stream gatherers (final since 24), compact object headers (product in 25).
    Mark preview features as **preview** and say `--enable-preview` is needed.
- If you are not sure a feature exists, do not name it. Describe the concept instead.
- Prefer stable, maintained, widely used libraries. Name concrete tools and versions only when certain.
- Security projects: only against own machines, own lab, or legal training targets. Say this explicitly.

## Page structure

Each topic file:

```
# <Topic title>

<2–4 sentence intro: why this topic matters for a backend developer in 2026/2027.>

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|

---

## <N>. <Project name>

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** <short list, links to other projects if relevant>

### Description
<What you build. The real-world problem it solves. Where this exists in industry.>

### Why this project is worth it
<What the learner gets: skills, mental models, career value. Concrete, not generic.>

### Suggested tech stack
- <item> — <one-line reason>

### Expected outcomes
- <Observable result: a tool that does X, a measurement Y, a skill Z>
- At the end you can explain: <key concepts>

### Plan of actions
1. **[Mandatory]** <step> — <done when ...>
2. **[Mandatory]** ...
3. **[Optional]** ...

### Pitfalls and tips
- <2–5 high-value items. Explain the "why".>

### Stretch goals            (optional section; short)
```

Rules for the plan:
- 5–10 steps. Each step is short (one or two sentences) and has a "done when" check
  where it helps.
- Mandatory steps form the MVP. Optional steps are clearly extra.
- Steps are in a logical build order.

## Reviewer checklist (for the independent Opus reviewer)

A "major" issue is any of:
1. Factual error (wrong API, non-existent feature, wrong version, wrong concept).
2. Difficulty or size label is clearly wrong for the target learner, or the MVP is too big/too small.
3. Missing required section, or plan steps not marked Mandatory/Optional.
4. Project is not real-world based, or the value for the learner is vague.
5. Unsafe or illegal instruction (security), or missing safety/legal note.
6. STE violations that hurt clarity (long, ambiguous, passive, idiom-heavy sentences).
7. Duplicate of another project in the catalogue, or a poor choice compared to an obvious better one.
8. Plan steps that are vague ("build the app") or not testable.

Minor issues (style nits, word choice) are listed separately and are optional to fix.
