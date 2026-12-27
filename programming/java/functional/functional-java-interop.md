# Functional Java on a Modern Stack — Decisions & Verified Answers

Page 3 of 3 ([index](./README.md)). Pages 1 and 2 argue for a specific shape of code: **records and
sealed types as your domain data, functions as your behaviour**
([cheatsheet](./functional-java-cheatsheet.md), [design](./functional-code-design.md)).

This page answers the question that decides whether you can actually do that:
**what happens when that data crosses a boundary?** Serialization, persistence, the transaction,
the thread, the cache, the build. One decision per section, each with a verdict.

It is not a library survey. Section 8 lists what's dead and why, because knowing what *not* to add
is worth more than another options table.

## How claims are marked

No network access was available. Claims about APIs were verified against the jars in this machine's
`~/.m2/repository` — by running code against them, or by `javap`/jar inspection.

```text
[RUN]  compiled and executed here; the quoted output is that run's real output
[JAR]  verified by javap or jar inspection (signature / class / property exists)
[?]    NOT verified — check it against your build before relying on it
```

> **What's on this machine is not the recommendation.** The local repository reflects what these
> builds happened to pull, not what's worth using. §§1–7 are boundary decisions on the stack that
> *is* here, so they're verification-dense. **§8 is deliberately not limited to it** — a library is
> excluded there for being redundant or half-adoptable, never for being absent from a disk.

**Baseline** — what this machine actually resolved:

| | Version | |
|---|---|---|
| JDK | Temurin 26.0.2, compiled `--release 25` | [RUN] |
| Spring Boot | 4.1.1 | [JAR] |
| Spring Framework | 7.0.9 | [JAR] |
| Hibernate ORM | 7.4.5.Final | [JAR] |
| Jackson | 2.22.1 | [RUN] |
| Caffeine | 3.2.4 | [JAR] |
| Micrometer context-propagation | 1.2.1 | [JAR] |
| Reactor Core | 3.8.6 | [JAR] |
| Error Prone | 2.50.0 | [JAR] |

---

## 1. Can my domain type cross the wire? — records yes, sealed ADTs **only with explicit subtypes**

This is the section that changes what you write. All four findings below are `[RUN]` against
**Jackson 2.22.1**.

### 1a. Plain records: zero configuration

```java
record Money(long cents) {}

record Order(String id, Money total, List<String> tags) {
    Order {
        Objects.requireNonNull(id, "id");
        tags = List.copyOf(tags);
        if (id.isBlank()) throw new IllegalArgumentException("blank id");
    }
}
```

```java
new ObjectMapper().writeValueAsString(new Order("o-1", new Money(500), List.of("a")));
// {"id":"o-1","total":{"cents":500},"tags":["a"]}          nested record, no annotations
```

**Your compact constructor runs on deserialization.** [RUN]

```java
mapper.readValue("{\"id\":\"\",\"total\":{\"cents\":1},\"tags\":[]}", Order.class);
// ValueInstantiationException, cause = IllegalArgumentException
```

That is the strongest practical argument for records as DTOs: validation and defensive copying
live in one place and apply to *every* construction path — code, JSON, test fixture. No `@Valid`
wiring, no "the API layer forgot to check it".

### 1b. The trap: a sealed ADT serializes fine and can never be read back [RUN]

Page 1 §8 tells you to model domains as `sealed interface` + records. Do that and hand it to
Jackson unannotated:

```java
sealed interface Bare permits BareA, BareB {}
record BareA(int x) implements Bare {}
record BareB(String s) implements Bare {}
```

```java
mapper.writeValueAsString((Bare) new BareA(1));
// {"x":1}          <- SUCCEEDS. The type is gone. No error, no warning.

mapper.readValue("{\"x\":1}", Bare.class);
// InvalidDefinitionException: Cannot construct instance of `Bare` (no Creators...):
// abstract types either need to be mapped to concrete types, have custom deserializer,
// or contain additional type information
```

Write path succeeds, read path fails. If that write is an event you published to Kafka or a row you
persisted, the data is already unreadable before anyone notices.

### 1c. `@JsonTypeInfo` alone is **not** enough — Jackson 2.22.1 does not read `permits` [RUN]

The intuitive fix — annotate the interface and let Jackson derive the subtypes from the sealed
hierarchy — does not work:

```java
@JsonTypeInfo(use = JsonTypeInfo.Id.NAME, property = "type")
sealed interface Derived permits DerivedA, DerivedB {}
```

```java
mapper.writeValueAsString((Derived) new DerivedA(1));
// {"type":"K$DerivedA","x":1}                    <- binary class name leaked as the type id

mapper.readValue(that, Derived.class);
// InvalidTypeIdException: Could not resolve type id 'K$DerivedA'
//   as a subtype of `Derived`: known type ids = []        <- EMPTY. Nothing was registered.
```

> **Verdict: `sealed` buys you nothing at the Jackson boundary in 2.22.1.** The compiler knows the
> permitted subtypes; Jackson does not ask. You must list them.

### 1d. The form that works — and it's worth the ceremony [RUN]

```java
@JsonTypeInfo(use = JsonTypeInfo.Id.NAME, property = "type")
@JsonSubTypes({ @JsonSubTypes.Type(value = Card.class,     name = "card"),
                @JsonSubTypes.Type(value = Transfer.class, name = "transfer") })
sealed interface Payment permits Card, Transfer {}

record Card(String last4, int expiryYear) implements Payment {}
record Transfer(String iban)              implements Payment {}

record Order(String id, Payment payment) {}
```

```java
mapper.writeValueAsString(new Order("o-1", new Card("4242", 2030)));
// {"id":"o-1","payment":{"type":"card","last4":"4242","expiryYear":2030}}

Order back = mapper.readValue(json, Order.class);
// Order[id=o-1, payment=Card[last4=4242, expiryYear=2030]]

// ...and it lands straight in an exhaustive switch — the whole point of the ADT:
String describe = switch (back.payment()) {
    case Card(var l4, var y) -> "card ****" + l4 + " exp " + y;
    case Transfer(var iban)  -> "transfer " + iban;
};
```

**Stable string names (`"card"`), never class names.** A class name in the payload is a refactor
away from a wire break, and it leaks your package layout to whoever reads the JSON.

**The boundary is also a security control** [RUN] — an unknown type id is rejected, not constructed:

```java
mapper.readValue("{\"type\":\"crypto\",\"wallet\":\"x\"}", Payment.class);
// InvalidTypeIdException: Could not resolve type id 'crypto'
//   as a subtype of `Payment`: known type ids = [card, transfer]
```

That closed set is exactly why you never enable `activateDefaultTyping` — it reopens the set to any
class on the classpath, which is the classic Java deserialization RCE.

> **The rule this section earns:** a sealed hierarchy that gets serialized needs `@JsonSubTypes`
> with explicit names, and a round-trip test per subtype. Adding a permitted subtype is a compile
> error in your `switch` (good) and a *silent* runtime failure at the wire (bad) — so the test is
> the only thing that couples them.

---

## 2. Can my domain type hit the database? — not as an entity, yes as everything else

**Entities cannot be records.** JPA requires a no-arg constructor, non-final fields, and mutable
state for dirty checking and lazy proxies. This is structural, not a configuration gap.

```java
@Entity
record OrderEntity(@Id String id, long cents) {}     // will not work; stop trying
```

**Records as `@Embeddable` are supported in Hibernate 7.** [JAR] — `hibernate-core-7.4.5.Final`
ships `EmbeddableInstantiatorRecordStandard`, plus `…RecordIndirecting` and
`…RecordIndirectingWithGap` for the property-order cases:

```java
record Address(String street, String city, String postcode) {}   // @Embeddable as a record

@Entity
class CustomerEntity {
    @Id String id;
    @Embedded Address address;          // [?] verify null-component handling on your schema
    CustomerEntity() {}
}
```

**Projections are where records shine** — read paths return immutable data and never leak entities:

```java
var rows = em.createQuery("""
        select new com.acme.OrderView(o.id, o.total, c.name)
        from OrderEntity o join o.customer c
        where o.status = :s""", OrderView.class)
        .setParameter("s", OPEN)
        .getResultList();                     // List<OrderView> — records, no session needed
```

```java
// Spring Data record projections [?] — verify against your Spring Data version
public record OrderView(String id, long cents) {}
interface OrderRepo extends Repository<OrderEntity, String> {
    List<OrderView> findByStatus(Status status);
}
```

**The shape to standardise on:** mutable entity, package-private, never leaves the repository;
immutable record everywhere else.

> **The `@Transactional` + lazy `Stream` trap.** Returning a `Stream` from a transactional method
> hands the caller a pipeline whose connection is already closed — the terminal op fails, or a lazy
> association throws `LazyInitializationException` far from the cause. Terminalise inside the
> transaction (`.toList()`). Same for a lazily-mapped `Optional` chain over an entity.

---

## 3. Where does the transaction boundary go? — a value, when it must compose

`TransactionTemplate` is design §4's `withTransaction`, already in your stack [JAR]:

```java
public <T> T execute(TransactionCallback<T>) throws TransactionException;    // spring-tx 7.0.9
public interface TransactionCallback<T> { T doInTransaction(TransactionStatus); }
```

```java
Order order = txTemplate.execute(status -> repo.load(id));
```

**Use `@Transactional` by default.** Reach for the template when the boundary must **compose with
something else**, because then the ordering is visible:

```java
// retry OUTSIDE the transaction: a fresh transaction per attempt
Order order = withRetry(3, Duration.ofMillis(50), () -> txTemplate.execute(s -> repo.load(id)));
```

`@Retryable` + `@Transactional` on the same method gives you the *other* order — retrying inside a
transaction that may already be rollback-only. That's a real defect class, and it's invisible at
the call site. Annotations hide composition order; functions show it.

**Spring's other SAMs worth passing lambdas to** [JAR]:

```text
RowMapper<T>             T mapRow(ResultSet, int)              -> a record constructor, per row
Converter<S,T>           T convert(S)
HandlerFunction<T>       T handle(ServerRequest)               -> design §3's Handler
HandlerFilterFunction    R filter(ServerRequest, HandlerFunction<T>)  -> design §3's Middleware
```

```java
// JdbcClient (spring-jdbc 7.0.9 [JAR]) + a record constructor = the whole DAO method
List<Order> open = jdbcClient.sql("select id, cents from orders where status = :s")
        .param("s", "OPEN")
        .query((rs, i) -> new Order(rs.getString("id"), rs.getLong("cents")))
        .list();
```

---

## 4. Concurrency — virtual threads, and the narrow case left for reactive

Spring Boot 4.1.1 ships the switch [JAR] — the property is in its configuration metadata:

```properties
spring.threads.virtual.enabled=true
```

```text
VIRTUAL THREADS (+ structured concurrency, Gatherers.mapConcurrent) WHEN:
  - the problem is "make N blocking calls concurrently"   <- the overwhelmingly common case
  - you want stack traces that name your code and a debugger that works
  - you want ThreadLocal-based context to keep working    (see §5 — it is not free)

REACTOR WHEN:
  - you need real BACKPRESSURE over an unbounded source: Kafka, SSE, WebSocket, million-row
    result sets. Virtual threads do NOT solve backpressure — this is the one thing they don't do.
  - you are already reactive end-to-end and the boundary cost exceeds the benefit
```

"I need concurrency" stopped being a reason to go reactive. "I need to not fall over when the
producer outruns the consumer" still is.

```java
// The modern fan-out in a controller — page 1 §13. [PREVIEW in 25 — JEP 505]
try (var scope = StructuredTaskScope.open()) {
    var profile = scope.fork(() -> profiles.byId(id));
    var orders  = scope.fork(() -> orderService.forUser(id));
    scope.join();                                   // either failure cancels the other
    return new Dashboard(profile.get(), orders.get());
}
```

```java
// Bounded blocking IO inside a pipeline — final API, no preview flag
List<Response> all = urls.stream()
        .gather(Gatherers.mapConcurrent(16, http::get))     // <=16 in flight, order preserved
        .toList();
```

> **Never `parallelStream()` in a request handler.** It runs on the JVM-wide
> `ForkJoinPool.commonPool` (page 1 §13) *and* silently drops `SecurityContext`/MDC. Both of the
> above are strictly better.

---

## 5. How does request context survive? — the one most codebases get wrong

Virtual threads make context propagation *more* important, not less: you now create millions of
threads, and `ThreadLocal` inheritance is exactly what you must not rely on.

**Three options, and they are not interchangeable:**

```java
// 1. ScopedValue — FINAL in Java 25 [RUN, page 1 §13]. Immutable, auto-unbound, inherited by
//    forked subtasks in a StructuredTaskScope. The right answer for YOUR OWN context.
static final ScopedValue<Principal> CALLER = ScopedValue.newInstance();

ScopedValue.where(CALLER, principal).run(() -> handle(request));
// deep inside: CALLER.get()
```

```java
// 2. Micrometer context-propagation 1.2.1 [JAR] — the bridge for context you DON'T own
//    (MDC, SecurityContext, tracing), across executors and reactive boundaries.
public interface ThreadLocalAccessor<V> { Object key(); V getValue(); void setValue(V); }
public interface ContextSnapshot {
    Scope setThreadLocals();
    <C> C updateContext(C);
}
```

```java
ContextSnapshot snapshot = ContextSnapshotFactory.builder().build().captureAll();   // [?] builder API
executor.submit(() -> { try (var scope = snapshot.setThreadLocals()) { doWork(); } });
```

```java
// 3. An explicit parameter. Unfashionable, always correct, and the only one that survives
//    a refactor into a different execution model.
Report build(RequestContext ctx, Query q) { ... }
```

```text
Use ScopedValue          for context you define, in code you control, on Java 25+
Use context-propagation  for MDC / SecurityContext / tracing — you don't own those ThreadLocals
Use a parameter          when the call depth is shallow, or correctness matters more than ergonomics
Use a plain ThreadLocal  ~never in new code on virtual threads
```

> **The failure mode is silent.** Logs lose their correlation id, traces break into fragments, and
> `SecurityContextHolder.getContext()` returns an empty context instead of throwing. Nothing fails
> loudly — you find out when you need the logs. Assert context propagation in a test that runs the
> work on a *different* thread; nothing else catches it.

---

## 6. Caching — delete your `computeIfAbsent` memoizer

Design §8's 3-line memoizer is right for a bounded key space and **wrong for anything user-facing**:
no eviction, no TTL, no stats, and `computeIfAbsent` must not recurse. Caffeine 3.2.4 [JAR]:

```java
public Caffeine<K,V> maximumSize(long);
public Caffeine<K,V> expireAfterWrite(Duration);
public <K1,V1> LoadingCache<K1,V1> build(CacheLoader<? super K1, V1>);
public interface LoadingCache<K,V> extends Cache<K,V> { V get(K); }
```

```java
LoadingCache<String, Profile> profiles = Caffeine.newBuilder()
        .maximumSize(10_000)                      // the bound a ConcurrentHashMap doesn't have
        .expireAfterWrite(Duration.ofMinutes(5))
        .recordStats()
        .build(remote::fetchProfile);             // CacheLoader is a SAM -> method reference

Profile p = profiles.get("abc");                  // loads on miss, collapses concurrent loads
```

```text
Swap the hand-rolled cache the moment ANY of these holds:
  keys come from user input   -> an unbounded map is a memory-exhaustion primitive
  entries can go stale        -> a plain map has no TTL
  the loader is expensive     -> Caffeine single-flights concurrent misses for the same key
  you want hit-rate telemetry -> recordStats() + Micrometer
```

For retry/circuit-breaker/bulkhead, see §8b — that is a dependency worth adding, and the ordering
warning from design §8 applies there with money attached.

---

## 7. What do I let the compiler enforce? — most of it

Pages 1 and 2 end in review checklists. **Most of those items are machine-checkable.** These check
names were read out of the local `error_prone_core-2.50.0.jar` [JAR]:

| Check | Catches | Replaces |
|---|---|---|
| `StreamResourceLeak` | `Files.lines`/`walk` not closed | cheatsheet §15 |
| `OptionalNotPresent` | `get()` guarded by the wrong condition | cheatsheet §4 |
| `UnnecessaryOptionalGet` | `.get()` after `isPresent()` | cheatsheet §4 |
| `OptionalMapToOptional` | `map` that should be `flatMap` | cheatsheet §4 |
| `OptionalEquality` | `==` on an `Optional` | value-based class rule |
| `NullOptional` / `NullableOptional` | a null `Optional` | cheatsheet §4 |
| `CollectorShouldNotUseState` | stateful collector/lambda | cheatsheet §5 |
| `ModifySourceCollectionInStream` | mutating the source mid-pipeline | design §9d |
| `ImmutableMemberCollection` | mutable collection in an immutable type | cheatsheet §8 |
| `MixedMutabilityReturnType` | sometimes-immutable returns | design §0 |
| `UnnecessaryLambda` | a lambda that should be a constant | design §9c |
| `FunctionalInterfaceClash` | overloads ambiguous for lambda callers | design §1 |
| `ReturnValueIgnored` | dropping a pure call's result | design §9d |

Promote them to `ERROR` and delete the corresponding line from the human checklist. A checklist a
person runs is a checklist that gets skipped at 6pm on a Friday. [?] Exact plugin wiring varies by
Error Prone/JDK version — the *check names* above are verified, the Maven XML is not.

---

## 8. Dependencies: what the JDK absorbed, what it still lacks

> **Read the marking on this section carefully.** §8a and §8b are *not* gated on what happened to
> be in this machine's `~/.m2` — that reflects what these builds pulled, not what is worth
> considering. This section is written from knowledge and is `[?]` throughout: no version numbers,
> no API claims I couldn't open. **Check current release activity and API before adopting
> anything here.** What §8a asserts is the *reason* a thing became redundant, which is a claim
> about the JDK, and that part is verifiable against pages 1 and 2.

**The test a dependency has to pass:**

```text
1. Does the JDK now do this?                     -> if yes, delete the dependency (§8a)
2. Does it do something the JDK genuinely can't? -> then it's a candidate (§8b)
3. Will the team use it EVERYWHERE it applies?   -> if no, don't add it. A half-adopted
                                                    abstraction is worse than none.
```

Rule 3 is the one that actually decides. A codebase with some `Either` and some thrown exceptions
is harder to reason about than one with neither.

### 8a. Absorbed by the JDK — delete on sight

If you see these in a new file, it's a finding, not a preference.

| Don't reach for | What killed it |
|---|---|
| `com.google.common.base.{Function,Predicate,Optional}` | Java 8, fourteen years ago |
| `Guava Suppliers.memoize` | lazy `Supplier`; `StableValue` in 25 [PREVIEW] |
| StreamEx, *for* `distinctBy`/windowing/fold | **Gatherers** (Java 24) — cheatsheet §7 |
| Immutables / AutoValue / Lombok `@Value` | `record` + compact-constructor validation |
| Lombok on a record | nothing left to generate; overlapping codegen is brittle |
| derive4j and other ADT processors | `sealed` + records + record patterns — cheatsheet §8 |
| Commons Lang `Pair`/`Triple` | a two-line `record` with named components |
| Hand-rolled `ConcurrentHashMap` cache | Caffeine (§6) |
| Reactive **purely** for concurrency | virtual threads + structured concurrency (§4) |
| `ThreadLocal` request context on virtual threads | `ScopedValue` (§5) |

Guava itself is not dead — `ImmutableCollections`, `Multimap`, `Graph`, `Preconditions` are all
still worth having. It's specifically Guava's *functional* API that the JDK replaced.

### 8b. Still genuinely missing from the JDK — worth considering

| Library | Fills | Add it when |
|---|---|---|
| **Resilience4j** | retry, circuit breaker, bulkhead, rate limiter as composable decorators over `Supplier`/`Function` | you make remote calls in production. This is the least controversial item on the list. |
| **jqwik** | property-based testing — generate thousands of inputs, shrink failures | you have reducers/collectors whose **associativity** must hold. A unit test structurally cannot catch a non-associative accumulator; a property test finds it in seconds. |
| **Vavr** | `Either`, `Try`, `Option`, tuples, and **persistent collections** with structural sharing | see the note below |
| **RecordBuilder** | generated builders and **withers** for records | records with many components. The JDK gave us records and no copy syntax; this is the real gap. |
| **Eclipse Collections** | primitive collections (`IntList`), immutable collections, a much richer API | measured boxing pressure, or large primitive datasets `IntStream` can't express |
| **Failsafe** | a lighter alternative to Resilience4j, same decorator shape | you want resilience without the Micrometer/Spring surface |
| **jOOλ** | `Seq`, tuples, `Unchecked.function` for checked exceptions in lambdas | mostly superseded by Gatherers; still the smallest fix for the checked-exception problem if you don't want cheatsheet §9's adapters |

Not applicable, despite coming up: **Arrow** is Kotlin-only. **Functional Java**
(functionaljava.org) predates the modern JDK and has been quiet for a long time.

**On Vavr specifically** — it is the flagship FP library for Java and the honest answer is "it
depends", so here is the decision rather than a verdict:

```text
ADOPT Vavr when:
  - you want persistent collections with structural sharing. The JDK has NO answer here.
    List.copyOf is O(n) per update; if you do that in a loop, you need Vavr or PCollections.
  - the team commits to Either/Try as THE error model, everywhere, and will enforce it in review
  - you are writing a library or a core domain where that discipline is realistic

SKIP Vavr when:
  - you want Either/Try in a few places -> design §9 gets you a sealed Result in ~40 lines,
    with no dependency, no interop seam, and types you can name in your own domain language
  - your team is mixed-experience and will half-adopt it (rule 3 above)

BEFORE adopting: check its current release cadence and Java-version support. The 1.0 line has
been in progress for a long time and the 0.x line is what most projects run. I could not verify
its current state offline — this is the one item here where release activity should decide.
```

The same structural-sharing question applies to **PCollections** and **Eclipse Collections**'
immutable types, both smaller-scope alternatives if persistent data is *all* you want from Vavr.

---

## 9. Anti-patterns at the boundaries

| Anti-pattern | Why it breaks | Fix |
|---|---|---|
| Sealed ADT serialized without `@JsonSubTypes` | writes fine, never reads back (§1b) | explicit subtypes + round-trip test |
| Class names as JSON type ids | a refactor breaks the wire; leaks packages | stable string names (§1d) |
| `activateDefaultTyping` | deserialization RCE | an explicit closed subtype set |
| Lazy `Stream` returned from `@Transactional` | connection already closed | terminalise inside the tx (§2) |
| `@Retryable` + `@Transactional` on one method | retries inside a rollback-only tx | `TransactionTemplate` + explicit nesting (§3) |
| `parallelStream()` in a request handler | shared `commonPool`, drops MDC/SecurityContext | `mapConcurrent` / structured concurrency (§4) |
| `ThreadLocal` context across virtual threads | silently empty, never throws | `ScopedValue` (§5) |
| `@Entity` as a record | no no-arg ctor, no dirty checking | mutable entity + record projection (§2) |
| `Optional` as an entity or DTO field | not `Serializable`, breaks the JPA metamodel | nullable field + validating constructor |
| `computeIfAbsent` cache on user-supplied keys | memory-exhaustion primitive | Caffeine with `maximumSize` (§6) |
| Blocking JDBC inside a `Mono`/`Flux` | starves the event loop | `boundedElastic()`, or don't be reactive |

---

## Verification notes

**`[RUN]` — compiled `--release 25` and executed against local jars.** All of §1: record
round-tripping, compact-constructor validation raising `ValueInstantiationException`, the bare
sealed interface serializing but failing to deserialize, `@JsonTypeInfo` without `@JsonSubTypes`
producing `known type ids = []`, the fully-annotated round trip feeding an exhaustive switch, and
the unknown-type-id rejection. Also `ScopedValue.where(..).call(..)` (page 1).

**`[JAR]` — javap / jar inspection.** `TransactionTemplate.execute`, `TransactionCallback`,
`HandlerFunction`, `HandlerFilterFunction`, `RowMapper`, `Converter`, `JdbcClient.sql`,
`GenericApplicationContext.registerBean(Class, Supplier, …)` (spring-framework 7.0.9);
`spring.threads.virtual.enabled` in spring-boot-autoconfigure 4.1.1 configuration metadata;
`EmbeddableInstantiatorRecordStandard` in hibernate-core 7.4.5.Final; `Caffeine.maximumSize`/
`expireAfterWrite`/`build(CacheLoader)` and `LoadingCache.get` (3.2.4); `ContextSnapshot` and
`ThreadLocalAccessor` (context-propagation 1.2.1); every Error Prone check name in §7 (2.50.0).

**`[?]` — not verified, flagged inline.** Spring Data record projections, Hibernate
record-`@Embeddable` null-component behaviour, the `ContextSnapshotFactory` builder API, and the
Error Prone Maven wiring.

**§8 is `[?]` in its entirety and deliberately so.** It is a judgement about which dependencies
earn their place, written from knowledge rather than from what this machine happened to have on
disk — so it names no versions and quotes no APIs. What it *does* assert is why each §8a entry
became redundant, and those claims are checkable against pages 1 and 2 (Gatherers replacing
StreamEx's core use case, records replacing Immutables, `sealed` replacing ADT processors). The
§8b entries are candidates to evaluate, not endorsements: **check current release activity and
Java-version support before adopting any of them** — Vavr above all, where that check is the
deciding factor and the one thing I could not do offline.
