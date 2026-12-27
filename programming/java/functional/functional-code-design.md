# Functional Code Design — Daily Cheatsheet

Page 2 of 3 ([index](./README.md)). [`functional-java-cheatsheet.md`](./functional-java-cheatsheet.md)
is the *syntax and API* reference; [`functional-java-interop.md`](./functional-java-interop.md)
covers frameworks and libraries. This one is the **design** reference: which real problems are
actually better solved with functional interfaces and method references, how to structure them so
they stay readable at year three — and the patterns that look clever in the PR and cost you a
morning in production.

Target **Java 25 (LTS)**. Every snippet here was compiled with `--release 25` and run; the outputs
quoted in comments are real (see [Verification notes](#verification-notes)).

---

## 0. The one rule

> **A lambda is a value. An interface is a name. Give domain concepts names.**

`Function<Money, Money>` tells a reader nothing. `PricingRule` tells them everything. The moment a
function type appears in more than one signature, in a field, or in a public API — it has earned a
name.

```text
USE A LAMBDA when          the behaviour is anonymous, local, and obvious at the call site
NAME AN INTERFACE when     the behaviour is a domain concept, reused, or crosses a module boundary
USE sealed + switch when   the set of cases is CLOSED and you own all of them
USE A REGISTRY when        the set of cases is OPEN and third parties extend it
USE A CLASS when           the behaviour has state, lifecycle, or more than ~3 collaborators
```

The fastest way to decide whether you've over-functionalised something: **read the type out loud.**
If you can't say it in English, it's the wrong type.

```java
Function<Order, Function<Discount, Function<Clock, Optional<Money>>>>   // unsayable. Stop.
```

---

## 1. Strategy → a *named* functional interface

**Problem.** Pricing rules change per campaign. The classic answer is an interface plus eight
implementation classes, or a `switch` that every team edits and nobody can extend.

**Bad — raw `Function` as the domain type**

```java
// What is a Function<Money,Money>? Tax? Discount? Currency conversion? Nobody knows.
Map<String, Function<Money, Money>> rules = Map.of(
        "SUMMER10", m -> new Money(Math.round(m.cents() * 0.9)),
        "FLAT5",    m -> new Money(m.cents() - 500));

Money price = rules.getOrDefault(code, Function.identity()).apply(base);
// No way to compose two rules. No way to make one conditional. No discoverable API.
```

**Good — a named interface that owns its own combinators**

```java
@FunctionalInterface
interface PricingRule {
    Money applyTo(Money base);

    /** Sequential composition: this rule, then the next. */
    default PricingRule then(PricingRule next) { return m -> next.applyTo(applyTo(m)); }

    // Static factories live WITH the concept — one import, discoverable by autocomplete.
    static PricingRule none()                   { return m -> m; }
    static PricingRule percentOff(int pct)      { return m -> m.times((100 - pct) / 100.0); }
    static PricingRule flatOff(Money amount)    { return m -> m.minus(amount); }

    static PricingRule when(Predicate<Money> cond, PricingRule rule) {
        return m -> cond.test(m) ? rule.applyTo(m) : m;
    }
    static PricingRule all(List<PricingRule> rules) {
        return rules.stream().reduce(none(), PricingRule::then);
    }
}
```

```java
PricingRule campaign = PricingRule.all(List.of(
        PricingRule.percentOff(10),
        PricingRule.when(m -> m.isOver(Money.of(5_000)), PricingRule.flatOff(Money.of(500)))));

campaign.applyTo(Money.of(10_000));   // Money[cents=8500]   <- 10% off, then 500 off
```

**Why this wins**

```text
+ The type is the documentation. `PricingRule` needs no comment.
+ none() is a real identity -> reduce() works, empty campaigns need no null check.
+ Combinators (then/when/all) are discoverable; a Map<String,Function> has none.
+ Adding a rule = adding a static method. No class, no file, no registration.
+ Still a @FunctionalInterface: any lambda or method ref fits where PricingRule is expected.
```

> **Prefer a bespoke SAM over extending `UnaryOperator<Money>`.** Extending drags `andThen`,
> `compose` and `identity` into your domain API with the wrong return types, and a caller can
> silently pass your `PricingRule` anywhere a `Function` is wanted. Declare `Money applyTo(Money)`
> and stay closed.

---

## 2. Extensible processing: closed set vs open set

This is the decision people get wrong most often. **Both answers below are correct — for different
problems.**

```text
CLOSED set (you own every case, they change together)  -> sealed interface + exhaustive switch
OPEN   set (plugins, modules, third parties add cases) -> registry of functions
```

### 2a. Closed set — `sealed` + `switch` (the compiler is your registry)

```java
sealed interface DomainEvent permits OrderPlaced, OrderCancelled, OrderRefunded {}

static Projection project(Projection state, DomainEvent event) {
    return switch (event) {                                    // no default branch, deliberately
        case OrderPlaced(var id)            -> state.withOpen(id);
        case OrderCancelled(var id, var why)-> state.withClosed(id, why);
        case OrderRefunded(var id, var amt) -> state.withRefund(id, amt);
    };
}
```

Adding a fourth event **breaks the build at every site that must change**. That is the entire
point — it is a feature, not friction. Never add a `default` branch to a sealed switch; it converts
a compile error into a silent production bug.

### 2b. Open set — a registry of handlers

**Problem.** Modules register handlers for events they care about; the core must not know them.

**Bad — the `instanceof` ladder that every team edits**

```java
void dispatch(DomainEvent e) {
    if (e instanceof OrderPlaced p)          { audit(p); email(p); index(p); }
    else if (e instanceof OrderCancelled c)  { audit(c); refund(c); }
    else if (e instanceof OrderRefunded r)   { ledger(r); }
    // merge conflicts forever; adding a listener means editing the core class
}
```

**Good — a type-safe registry**

```java
final class HandlerRegistry {
    private final Map<Class<? extends DomainEvent>, List<Consumer<DomainEvent>>> byType =
            new LinkedHashMap<>();

    <E extends DomainEvent> HandlerRegistry on(Class<E> type, Consumer<? super E> handler) {
        byType.computeIfAbsent(type, t -> new ArrayList<>())
              .add(e -> handler.accept(type.cast(e)));    // cast is CHECKED, confined to one line
        return this;
    }

    void dispatch(DomainEvent event) {
        byType.getOrDefault(event.getClass(), List.of()).forEach(h -> h.accept(event));
    }
}
```

```java
var registry = new HandlerRegistry()
        .on(OrderPlaced.class,    audit::record)        // method refs from any module
        .on(OrderCancelled.class, refunds::start)
        .on(OrderPlaced.class,    search::index);       // many handlers per type, in order

registry.dispatch(new OrderPlaced("o-1"));
// placed o-1
// audit o-1                                            <- registration order preserved
```

```text
The three things that make this safe, and that hand-rolled registries usually miss:
1. `type.cast(e)` not `(E) e`     -> a real ClassCastException at the boundary, not deep in a lambda
2. LinkedHashMap + List           -> deterministic, reproducible handler order
3. getOrDefault(.., List.of())    -> an unhandled event is a no-op, not an NPE
```

> **Footgun:** `event.getClass()` is an *exact* match — a subclass of `OrderPlaced` will not find
> the `OrderPlaced` handler. If you need polymorphic lookup, walk the type hierarchy explicitly, and
> then ask yourself whether you actually wanted §2a.

---

## 3. Cross-cutting concerns: middleware as `UnaryOperator<Handler>`

**Problem.** Logging, timing, auth, retries, tenancy — you want them around *every* request handler,
composable, testable, and in a controlled order.

**Bad — the same five lines pasted into forty methods**

```java
Response handleOrders(Request req) {
    long t0 = System.nanoTime();
    log.info("--> {}", req.path());
    if (req.user() == null) return new Response(401, "unauthorized");
    try {
        return doHandleOrders(req);
    } finally {
        log.info("<-- {}ms", (System.nanoTime() - t0) / 1_000_000);
    }
}
```

**Good — a handler is a function; middleware is a function *of* handlers**

```java
@FunctionalInterface interface Handler    { Response handle(Request request); }
@FunctionalInterface interface Middleware extends UnaryOperator<Handler> {

    /** Wrap `inner` with this one. `this` ends up OUTERMOST. */
    default Middleware then(Middleware inner) { return h -> this.apply(inner.apply(h)); }

    static Middleware identity() { return h -> h; }

    static Middleware logging(Consumer<String> log) {
        return next -> req -> {
            log.accept("--> " + req.path());
            Response res = next.handle(req);
            log.accept("<-- " + res.status());
            return res;
        };
    }

    static Middleware timing(BiConsumer<String, Duration> sink) {
        return next -> req -> {
            long t0 = System.nanoTime();
            try { return next.handle(req); }
            finally { sink.accept(req.path(), Duration.ofNanos(System.nanoTime() - t0)); }
        };
    }

    static Middleware requireUser() {
        return next -> req -> req.user() == null
                ? new Response(401, "unauthorized")
                : next.handle(req);
    }

    static Middleware chain(List<Middleware> all) {
        return all.stream().reduce(identity(), Middleware::then);
    }
}
```

```java
Handler core = req -> new Response(200, "hello " + req.user());

Handler app = Middleware.chain(List.of(
        Middleware.logging(log::info),      // outermost — sees everything, including 401s
        Middleware.timing(metrics::record),
        Middleware.requireUser()            // innermost — short-circuits before `core`
)).apply(core);

app.handle(new Request("/orders", "ada"));   // 200 hello ada
app.handle(new Request("/orders", null));    // 401 — logging and timing STILL ran
```

```text
Read the list top-to-bottom = outermost-to-innermost = the order a request traverses.
`next -> req -> ...` is the shape to memorise: take the next handler, return a new handler.
A middleware that forgets to call next.handle(req) silently swallows the request. Test each one
in isolation against a stub `Handler`— that is the main reason to build it this way.
```

> **Footgun — composition direction.** `reduce(identity(), Middleware::then)` only reads correctly
> because `then` puts `this` on the outside. If you write it with `Function::andThen` instead, the
> list reverses and your auth check ends up *outside* your logging. Whichever you pick, pin it with
> a test that asserts the observable order, not just the final status.

---

## 4. Template method → higher-order function ("the `with` pattern")

**Problem.** Every repository method opens a transaction, commits, rolls back on failure. Every
remote call needs a retry. Inheritance makes this a rigid hierarchy; functions make it a toolbox.

**Bad — an abstract base class nobody can combine**

```java
abstract class TransactionalOperation<T> {       // now you can't ALSO be RetryableOperation<T>
    protected abstract T execute(Connection c);
    public final T run() { /* begin / commit / rollback */ }
}
```

**Good — pass the body in**

```java
static <T> T withTransaction(Supplier<Tx> begin, Function<Tx, T> work) {
    Tx tx = begin.get();
    try {
        T result = work.apply(tx);
        tx.commit();
        return result;
    } catch (RuntimeException e) {
        tx.rollback();
        throw e;
    }
}

static <T> T withRetry(int attempts, Duration backoff, Supplier<T> work) {
    RuntimeException last = null;
    for (int i = 0; i < attempts; i++) {
        try { return work.get(); }
        catch (RuntimeException e) {
            last = e;
            if (i < attempts - 1) sleep(backoff.multipliedBy(1L << i));  // exponential
        }
    }
    throw last;
}
```

```java
// They compose because they are just functions — no class hierarchy to reconcile:
Order order = withRetry(3, Duration.ofMillis(50),
        () -> withTransaction(db::begin, tx -> repo.load(tx, id)));
```

> **Order matters and is a design decision, not a detail.** Retry *outside* transaction = a fresh
> transaction per attempt (usually right). Retry *inside* = retrying within a transaction that may
> already be marked rollback-only (usually a bug). Make the nesting explicit at the call site
> instead of hiding it in an annotation.

**The loan pattern** — same idea for anything that must be closed:

```java
static <R, T extends AutoCloseable> R using(Supplier<T> open, Function<T, R> use) {
    try (T resource = open.get()) { return use.apply(resource); }
    catch (Exception e) { throw new IllegalStateException(e); }
}
```

---

## 5. Validation: accumulate failures instead of throwing on the first

**Problem.** A form has six bad fields. Throwing on the first means the user fixes one, resubmits,
and discovers the next — six round trips.

**Bad — fail fast, lose information**

```java
void validate(Order o) {
    if (o.id().isBlank())        throw new IllegalArgumentException("id blank");
    if (o.total().cents() <= 0)  throw new IllegalArgumentException("total <= 0");
    if (o.tags().size() > 3)     throw new IllegalArgumentException("too many tags");
    // caller sees exactly one problem, as a string, with no field name to bind to the UI
}
```

**Good — a validator is a function from value to violations**

```java
@FunctionalInterface
interface Validator<T> {
    List<Violation> validate(T value);

    default Validator<T> and(Validator<T> other) {
        return v -> Stream.concat(validate(v).stream(), other.validate(v).stream()).toList();
    }

    static <T> Validator<T> ok() { return v -> List.of(); }

    static <T> Validator<T> rule(Predicate<T> ok, String field, String message) {
        return v -> ok.test(v) ? List.of() : List.of(new Violation(field, message));
    }

    /** Zoom into a component and validate THAT — the composition that makes this scale. */
    static <T, R> Validator<T> on(Function<T, R> getter, Validator<R> inner) {
        return v -> inner.validate(getter.apply(v));
    }

    static <T> Validator<T> all(List<Validator<T>> rules) {
        return rules.stream().reduce(ok(), Validator::and);
    }
}
```

```java
Validator<Order> orderRules = Validator.all(List.of(
        Validator.rule(o -> !o.id().isBlank(),      "id",    "must not be blank"),
        Validator.rule(o -> o.total().cents() > 0,  "total", "must be positive"),
        Validator.on(Order::tags, Validator.rule(t -> t.size() <= 3, "tags", "max 3"))));

orderRules.validate(badOrder);
// [Violation[field=id, message=must not be blank],
//  Violation[field=total, message=must be positive],
//  Violation[field=tags, message=max 3]]            <- all three, structured, bindable to a form
```

```text
+ Rules are values: store them per tenant, per API version, per feature flag.
+ `on(getter, inner)` composes nested objects without a single new class.
+ Testing a rule needs no framework — call it with a value, assert the list.
+ Empty list = valid. No nulls, no booleans-plus-out-params, no exceptions for expected input.
```

Pair this with the `Result` type from the companion page: `violations.isEmpty() ? Result.ok(o) :
Result.err(violations)`.

---

## 6. Injecting behaviour instead of collaborators

**Problem.** A service needs the clock, a customer lookup, and an event publisher. Three interfaces,
three mock classes, a DI module, and a test that spends 20 lines on setup.

**Bad — static calls and mock frameworks**

```java
class OrderService {
    String place(Order o) {
        var c = CustomerRepository.find(o.customerId());    // static: untestable
        EventBus.publish(new OrderPlaced(o.id()));          // static: unobservable
        return o.id() + "@" + Instant.now();                // untestable clock
    }
}
```

**Good — take the behaviour you need, as functions**

```java
record OrderService(Clock clock,
                    Function<String, Optional<Customer>> customers,
                    Consumer<DomainEvent> publish) {

    Optional<String> place(Order order) {
        return customers.apply(order.customerId())
                .map(c -> {
                    publish.accept(new OrderPlaced(order.id()));
                    return order.id() + "@" + clock.instant();
                });
    }
}
```

```java
// The whole test fixture. No Mockito, no DI container, no @SpringBootTest.
var events = new ArrayList<DomainEvent>();
var service = new OrderService(
        Clock.fixed(Instant.EPOCH, ZoneOffset.UTC),
        id -> Optional.of(new Customer(id, true)),
        events::add);

service.place(order);        // Optional[o-9@1970-01-01T00:00:00Z]
assertEquals(1, events.size());
```

In production you wire it with method references — `repo::findById`, `bus::publish` — so the
production path is just as explicit as the test path.

> **Where this stops working.** Past ~3–4 injected functions the constructor becomes an
> undifferentiated bag of lambdas and callers start passing them in the wrong order (two
> `Function<String, Optional<X>>` parameters are indistinguishable to the compiler). At that point
> go back to a named interface — or a small record of named functions. `Clock` above is already the
> JDK making exactly that call.

---

## 7. Optional configuration: `Consumer<Builder>`

**Problem.** Telescoping constructors, or a builder the caller can forget to `build()`.

```java
record HttpConfig(Duration timeout, int retries, boolean followRedirects) {
    static final class Builder { /* fluent setters, sensible defaults */ }

    static HttpConfig of(Consumer<Builder> spec) {
        var b = new Builder();
        spec.accept(b);
        return b.build();                    // the caller CANNOT forget to build
    }
}
```

```java
HttpConfig cfg = HttpConfig.of(c -> c.timeout(Duration.ofSeconds(2)).retries(3));
// HttpConfig[timeout=PT2S, retries=3, followRedirects=true]
```

```text
+ Defaults live in one place; the caller names only what differs.
+ The builder never escapes the factory -> it cannot be mutated after build, or leaked, or reused.
+ Adding an option is source-compatible for every existing call site.
-  Don't use it for REQUIRED fields. Required goes in the canonical constructor where the compiler
   enforces it; `Consumer<Builder>` is for the optional tail.
```

---

## 8. Decorators: retry, cache and metrics as function wrappers

**Problem.** You want a cached, retried, instrumented lookup — in different combinations per call
site — without three subclasses per combination.

```java
static <T, R> Function<T, R> cached(Function<T, R> f) {
    Map<T, R> store = new ConcurrentHashMap<>();
    return t -> store.computeIfAbsent(t, f);
}

static <T, R> Function<T, R> retrying(int attempts, Function<T, R> f) {
    return t -> withRetry(attempts, Duration.ofMillis(50), () -> f.apply(t));
}

static <T, R> Function<T, R> instrumented(String name, BiConsumer<String, Long> sink, Function<T, R> f) {
    return t -> {
        long t0 = System.nanoTime();
        try { return f.apply(t); }
        finally { sink.accept(name, System.nanoTime() - t0); }
    };
}
```

```java
Function<String, Profile> lookup =
        instrumented("profile", metrics::timing,     // measures the CACHE-INCLUSIVE latency
            cached(                                  // cache outside retry: failures aren't cached
                retrying(3, remote::fetchProfile)));

lookup.apply("abc");    // miss -> remote call
lookup.apply("abc");    // hit  -> no remote call, no retry, still measured
```

> **The ordering is the whole design.** `cached(retrying(f))` caches only successes — a transient
> failure retries and the eventual success is stored. `retrying(cached(f))` retries *the cache*,
> which does nothing useful, and a cached failure is permanent. Write the intended order in a test.

**Cache footguns you own the moment you write `cached`:** unbounded growth (no eviction — use
Caffeine for anything long-lived), no TTL, and `computeIfAbsent` must not recurse into the same map
(see §10 of the companion page). A 3-line memoizer is right for a bounded key space and wrong for
user-supplied keys, where it is a memory-exhaustion primitive.

---

## 9. The obfuscation gallery — patterns that make code worse

Each of these has shipped in a real codebase. The fix is always "say it plainly".

### 9a. Currying hell

```java
// BAD — three levels of Function to avoid one small record
Function<Clock, Function<TaxTable, Function<Order, Money>>> calc =
        clock -> table -> order -> ...;
calc.apply(clock).apply(table).apply(order);
```

```java
// GOOD — a plain method, or a record if the first two arguments are really fixed together
record TaxCalculator(Clock clock, TaxTable table) {
    Money of(Order order) { ... }
}
```
Java has no partial-application syntax. Every currying level costs a type parameter, a lambda
allocation, and a reader.

### 9b. The lambda pyramid

```java
// BAD — a 20-line lambda inlined into a pipeline. The stream is now a method body in disguise.
orders.stream()
      .map(o -> {
          var c = customers.get(o.customerId());
          if (c == null) { log.warn("missing"); return null; }
          var d = discounts.stream().filter(x -> x.appliesTo(o)).findFirst().orElse(NONE);
          ... 14 more lines ...
      })
      .filter(Objects::nonNull)
      .toList();
```

```java
// GOOD — extract and name it. The pipeline becomes readable; the logic becomes testable.
orders.stream().map(this::priceFor).flatMap(Optional::stream).toList();
```
**Heuristic:** a lambda longer than 3 lines wants a name. A lambda with a branch *and* a loop wants
a method. `filter(Objects::nonNull)` after a `map` is a smell — the map should return `Optional`.

### 9c. Method-reference golf

```java
// BAD — point-free for its own sake
var f = ((Function<String, String>) String::trim)
        .andThen(String::toLowerCase)
        .andThen(s -> s.replace(' ', '-'))
        .andThen(String::intern);
var slug = f.apply(title);
```

```java
// GOOD — it was always just four statements
String slug = title.trim().toLowerCase().replace(' ', '-').intern();
```
Composition earns its keep when the composed value is **stored, passed, or reused**. Building one
inline and immediately applying it is a more expensive way to write a method chain.

### 9d. Streams for side effects

```java
// BAD — a for-loop with extra allocation, and it silently breaks under parallel()
var errors = new ArrayList<String>();
rows.stream().forEach(r -> { if (!save(r)) errors.add(r.id()); });
```

```java
// GOOD — either a plain loop, or a real reduction
List<String> errors = rows.stream().filter(r -> !save(r)).map(Row::id).toList();

for (Row r : rows) { if (!save(r)) errors.add(r.id()); }   // also fine — and honest
```
If the lambda body's purpose is mutation, a `for` loop is the clearer tool. Streams are for
*deriving values*.

### 9e. `Optional` as control flow

```java
// BAD — an if-statement wearing a monad costume
Optional.ofNullable(user)
        .map(User::address)
        .map(Address::city)
        .ifPresentOrElse(c -> render(c), () -> render("unknown"));
```

```java
// GOOD when the source is an Optional-returning API:
String city = findUser(id).map(User::address).map(Address::city).orElse("unknown");

// GOOD when you just have a nullable local:
String city = user != null && user.address() != null ? user.address().city() : "unknown";
```
`Optional.ofNullable(x).map(...).orElse(...)` on a plain local allocates to express `if`. Use
`Optional` where a *method signature* hands you one.

### 9f. A dispatch map where `sealed` + `switch` belongs

```java
// BAD — for a closed set you own, this trades compile-time exhaustiveness for a runtime NPE
Map<Status, Runnable> actions = Map.of(OPEN, this::onOpen, CLOSED, this::onClosed);
actions.get(status).run();      // new enum constant -> NullPointerException in production
```

```java
// GOOD
switch (status) {
    case OPEN   -> onOpen();
    case CLOSED -> onClosed();
    // adding PENDING breaks the BUILD, which is what you wanted
}
```
Use a registry (§2b) only when the case set is genuinely open. For an enum or a sealed hierarchy,
`switch` is strictly better.

### 9g. `reduce` gymnastics

```java
// BAD — what does this compute? (It's a sum. It took you four seconds.)
int total = items.stream().reduce(0, (a, i) -> a + i.qty() * i.price(), Integer::sum);
```

```java
// GOOD
int total = items.stream().mapToInt(i -> i.qty() * i.price()).sum();
```
Three-arg `reduce` is for *parallel* reductions where the accumulator and combiner differ. In a
sequential stream the third argument is dead weight that reviewers must still verify.

### 9h. Exception smuggling

```java
// BAD — sneaky-throw a checked exception through a Function
static <T extends Throwable> void sneak(Throwable t) throws T { throw (T) t; }
list.stream().map(x -> { try { return parse(x); } catch (Exception e) { sneak(e); return null; } });
```
The checked exception now escapes a method that doesn't declare it. Callers can't catch what they
can't see. Use the `lifted`/`unchecked` adapters from §9 of the companion page — they are explicit
about which one you chose.

### 9i. Premature genericity

```java
// BAD — six type parameters serving exactly one call site
static <T, R, C extends Collection<R>, E extends Exception, S, K>
       C transformAll(Collection<T> in, ThrowingFunction<T, R, E> f, Supplier<C> out, ...) { }
```
Write the concrete version. Generalise on the **third** use, when you can see what actually varies.

### 9j. Ambient state in a "pure" function

```java
// BAD — looks functional, isn't. Breaks under parallel(), unrepeatable in tests.
Function<Order, Money> price = o -> o.total().times(CurrentRates.get(o.currency()));
```
A lambda that reads a static, a `ThreadLocal`, or `Instant.now()` is not a function of its
arguments. Pass the dependency in (§6), or use `ScopedValue` and document the binding.

---

## 10. Smell → fix lookup table

| Smell in review | What it usually means | Fix |
|---|---|---|
| `Function<A,B>` in a field or public signature | a domain concept has no name | named `@FunctionalInterface` (§1) |
| `if/else instanceof` ladder | closed set modelled as open | `sealed` + exhaustive `switch` (§2a) |
| `default` branch on a sealed switch | exhaustiveness thrown away | delete the default, handle the cases |
| core class edited for every new listener | open set modelled as closed | handler registry (§2b) |
| same 5 lines at the top of 40 methods | missing cross-cutting layer | middleware (§3) |
| `abstract class XOperation` | template method | higher-order `withX(...)` (§4) |
| validation throws on first error | fail-fast where accumulation is wanted | `Validator<T>` (§5) |
| `@SpringBootTest` to assert one branch | collaborators instead of behaviour | inject functions (§6) |
| lambda > 3 lines, or with a branch + loop | inlined method | extract and name it (§9b) |
| `.filter(Objects::nonNull)` after `.map` | null used as "absent" | make the mapper return `Optional` |
| `forEach` that mutates a captured collection | loop in disguise | `toList()`, or a real `for` (§9d) |
| `Map<Enum, Runnable>` dispatch | runtime NPE instead of compile error | `switch` (§9f) |
| 3-arg `reduce` in a sequential stream | ceremony | `mapToInt(..).sum()` (§9g) |
| `Function<A,Function<B,C>>` | currying without a reason | record or plain method (§9a) |
| lambda reads a static/`now()`/`ThreadLocal` | hidden input | pass it in (§9j) |

---

## 11. Design review checklist

```text
[ ] Every function type in a public signature or field has a domain name, not Function<A,B>
[ ] Named SAMs declare their own method; they don't extend Function/UnaryOperator
[ ] Combinators (then/and/all) come with an IDENTITY, so reduce() and the empty case work
[ ] Closed case sets use sealed + switch with NO default branch
[ ] Open case sets use a registry with checked casts and deterministic ordering
[ ] Middleware/decorator ORDER is asserted by a test, not assumed
[ ] Retry sits outside the transaction, not inside
[ ] Caches built on computeIfAbsent are bounded, or the key space provably is
[ ] No lambda longer than ~3 lines lives inline in a pipeline
[ ] No lambda reads mutable statics, ThreadLocals, or the wall clock
[ ] Injected-function count per constructor is <= ~3; beyond that, a named interface
[ ] Validation returns violations as values; exceptions are for bugs, not bad input
```

---

## 12. Inference gotchas that bite these patterns

These are compiler behaviours, not style opinions — all three were hit while writing this page.

```java
// 1. A generic method's return type cannot be inferred through an overloaded call.
System.out.println(withTransaction(db::begin, tx -> "done"));
// error: reference to println is ambiguous  (char[] vs String)
String result = withTransaction(db::begin, tx -> "done");   // assign first
System.out.println(result);
```

```java
// 2. A generic method in RECEIVER position gets no target type.
lifted(Integer::parseInt).apply(s)                            // cannot infer T,R,X
Function<String, Result<Integer, Exception>> parse = lifted(Integer::parseInt);   // fine
```

```java
// 3. Stream.of(<bare lambdas>) has nothing to infer FROM — the varargs element type lands on Object.
Stream.of(s -> s.trim(), s -> s.toUpperCase()).reduce(identity(), Function::andThen);
// error: cannot infer type-variable(s) T  (varargs mismatch; Object is not a functional interface)

Stream.<Function<String,String>>of(s -> s.trim(), s -> s.toUpperCase())   // witness on Stream.of
       .reduce(identity(), Function::andThen);

// Already-typed elements are fine — no witness needed:
Function<String,String> f = String::trim, g = String::toUpperCase;
Stream.of(f, g).reduce(identity(), Function::andThen);            // OK
rules.stream().reduce(identity(), Function::andThen);             // OK — List<Function<..>> is typed
```

---

## Verification notes

Every pattern on this page was compiled with `javac --release 25` (Temurin JDK 26.0.2) and executed:
`PricingRule` composition, the `HandlerRegistry`, the full middleware chain (including the 401
short-circuit path), `withTransaction`/`withRetry`, the `Validator` combinators, `OrderService` with
injected functions, `HttpConfig.of(Consumer<Builder>)`, and the `instrumented(cached(retrying(f)))`
decorator stack. The output shown in comments is that run's actual output.

The "bad" examples are illustrative and were **not** compiled — several are deliberately broken or
depend on types that don't exist here.
