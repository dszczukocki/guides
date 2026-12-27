# Functional Java — Field Reference

A working Java developer's handbook for functional programming on **Java 25 (LTS)**: the syntax, the
design decisions, and the places the frameworks fight back.

Three pages, in the order you'd actually reach for them:

| Page | What it's for |
|---|---|
| [`functional-java-cheatsheet.md`](functional-java-cheatsheet.md) | **Syntax & API.** Lambdas, streams, collectors, gatherers, records, `Optional`, parallelism. The lookup page. |
| [`functional-code-design.md`](functional-code-design.md) | **Design.** Which real problems are worth solving functionally, how to structure them — and the patterns that obfuscate code. |
| [`functional-java-interop.md`](functional-java-interop.md) | **Boundaries.** What happens to records and sealed types when they hit serialization, the database, the transaction, the thread, the cache and the build. One decision per section. |

---

## Jump by task

### "How do I write this?"
| I need | Go to |
|---|---|
| Method reference forms, capture rules | [cheatsheet §1](functional-java-cheatsheet.md#1-lambdas--method-references) |
| Which functional interface / primitive specialization | [cheatsheet §2](functional-java-cheatsheet.md#2-the-functional-interface-catalog) |
| Compose functions, predicates, comparators | [cheatsheet §3](functional-java-cheatsheet.md#3-composition) |
| `Optional` rules and footguns | [cheatsheet §4](functional-java-cheatsheet.md#4-optional--the-rules) |
| Stream sources / intermediates / terminals | [cheatsheet §5](functional-java-cheatsheet.md#5-streams--the-shape-of-a-pipeline) |
| `groupingBy`, `teeing`, `toMap` landmines | [cheatsheet §6](functional-java-cheatsheet.md#6-collectors) |
| Sliding windows, `distinctBy`, custom stream ops | [cheatsheet §7](functional-java-cheatsheet.md#7-gatherers--custom-intermediate-ops-final-since-java-24) |
| Sealed types, record patterns, exhaustive `switch` | [cheatsheet §8](functional-java-cheatsheet.md#8-algebraic-data-types-sealed--records--pattern-matching) |
| Checked exceptions inside a lambda | [cheatsheet §9](functional-java-cheatsheet.md#9-errors-as-values-result--either) |
| Memoization, lazy init, `StableValue` | [cheatsheet §10](functional-java-cheatsheet.md#10-laziness-memoization-and-caching) |
| A one-liner I write every week | [cheatsheet §17](functional-java-cheatsheet.md#17-one-liners-you-reach-for-weekly) |

### "How should I structure this?"
| I need | Go to |
|---|---|
| Replace a strategy interface + N impl classes | [design §1](functional-code-design.md#1-strategy--a-named-functional-interface) |
| Extensible processing / plugin dispatch | [design §2](functional-code-design.md#2-extensible-processing-closed-set-vs-open-set) |
| Logging/auth/timing around every handler | [design §3](functional-code-design.md#3-cross-cutting-concerns-middleware-as-unaryoperatorhandler) |
| Kill a template-method hierarchy | [design §4](functional-code-design.md#4-template-method--higher-order-function-the-with-pattern) |
| Collect all validation errors, not just the first | [design §5](functional-code-design.md#5-validation-accumulate-failures-instead-of-throwing-on-the-first) |
| Test a service without Mockito | [design §6](functional-code-design.md#6-injecting-behaviour-instead-of-collaborators) |
| Optional configuration without telescoping constructors | [design §7](functional-code-design.md#7-optional-configuration-consumerbuilder) |
| Retry + cache + metrics, composed | [design §8](functional-code-design.md#8-decorators-retry-cache-and-metrics-as-function-wrappers) |

### "Why is this code unreadable?"
| Symptom | Go to |
|---|---|
| `Function<A,Function<B,C>>`, 20-line inline lambdas, method-ref golf | [design §9 — the obfuscation gallery](functional-code-design.md#9-the-obfuscation-gallery--patterns-that-make-code-worse) |
| Reviewing a PR — smell → fix lookup | [design §10](functional-code-design.md#10-smell--fix-lookup-table) |
| The compiler can't infer my generic call | [design §12](functional-code-design.md#12-inference-gotchas-that-bite-these-patterns) |

### "What happens at the boundary?"
| The decision | Verdict | Go to |
|---|---|---|
| Can my sealed ADT be serialized? | **Only with explicit `@JsonSubTypes`** — it silently writes and fails to read otherwise | [interop §1](functional-java-interop.md#1-can-my-domain-type-cross-the-wire--records-yes-sealed-adts-only-with-explicit-subtypes) |
| Can my record be an entity? | No — but `@Embeddable` and projections, yes | [interop §2](functional-java-interop.md#2-can-my-domain-type-hit-the-database--not-as-an-entity-yes-as-everything-else) |
| `@Transactional` or `TransactionTemplate`? | Annotation by default; template when it must compose | [interop §3](functional-java-interop.md#3-where-does-the-transaction-boundary-go--a-value-when-it-must-compose) |
| Virtual threads or Reactor? | Virtual threads, unless you need real backpressure | [interop §4](functional-java-interop.md#4-concurrency--virtual-threads-and-the-narrow-case-left-for-reactive) |
| How does MDC / SecurityContext survive? | `ScopedValue` for yours, context-propagation for theirs | [interop §5](functional-java-interop.md#5-how-does-request-context-survive--the-one-most-codebases-get-wrong) |
| Is my hand-rolled cache good enough? | Not on user-supplied keys | [interop §6](functional-java-interop.md#6-caching--delete-your-computeifabsent-memoizer) |
| What can the build enforce for me? | Most of the checklists | [interop §7](functional-java-interop.md#7-what-do-i-let-the-compiler-enforce--most-of-it) |
| **Which dependencies earn their place?** | Delete what the JDK absorbed; consider what it still lacks | [interop §8](functional-java-interop.md#8-dependencies-what-the-jdk-absorbed-what-it-still-lacks) |
| Is Vavr worth it? | Yes for persistent collections + team-wide `Either`; no for a few call sites | [interop §8b](functional-java-interop.md#8b-still-genuinely-missing-from-the-jdk--worth-considering) |

---

## Checklists

Three, for three different moments:

- **Writing code** → [cheatsheet §16](functional-java-cheatsheet.md#16-review-checklist) — streams, `Optional`, collectors, parallelism
- **Reviewing a design** → [design §11](functional-code-design.md#11-design-review-checklist) — naming, exhaustiveness, ordering, injection count
- **Configuring the build** → [interop §7](functional-java-interop.md#7-what-do-i-let-the-compiler-enforce--most-of-it) — the Error Prone checks that make most of the above machine-enforced

> Promote every rule you can to a compiler error and delete it from the human checklist.

---

## Security-relevant sections

Functional code has its own failure modes that show up in review and in testing:

- [cheatsheet §15 — Security footguns](functional-java-cheatsheet.md#15-security-footguns-in-functional-java): unbounded laziness as memory DoS, `Files.walk` fd exhaustion, ReDoS via `splitAsStream`, records leaking mutable arrays, serialized lambdas, `toString()` leaking secrets
- [cheatsheet §13 — Parallelism](functional-java-cheatsheet.md#13-parallelism-parallel-vs-mapconcurrent-vs-structured-concurrency): `parallel()` on attacker-sized input stalls the shared `commonPool` process-wide
- [interop §1d — the serialization boundary](functional-java-interop.md#1d-the-form-that-works--and-its-worth-the-ceremony-run): an explicit subtype set is what makes `activateDefaultTyping` (deserialization RCE) unnecessary
- [interop §6 — Caffeine](functional-java-interop.md#6-caching--delete-your-computeifabsent-memoizer): an unbounded `computeIfAbsent` cache on user-supplied keys is a memory-exhaustion primitive

---

## Verification

Every non-preview snippet across the three pages was compiled with `javac --release 25` (Temurin
JDK 26.0.2) and executed; quoted outputs are real run output. Interop APIs were verified with
`javap` against the jars in this machine's `~/.m2/repository`, with versions listed in the
[interop baseline table](functional-java-interop.md#how-claims-are-marked).

Two categories are explicitly **not** verified and are marked inline:

- `[PREVIEW]` blocks (`StructuredTaskScope`, `StableValue`) — checked against JDK 26's preview API, not JDK 25's
- `[U]` items in the interop page — libraries absent from this machine, checked with no network access

Deliberately-broken "bad example" snippets were not compiled, and each page says so.
