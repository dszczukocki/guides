# Functional Java — Daily Cheatsheet

> **Syntax and API reference** — page 1 of 3 ([index](./README.md)).
> For *design* — which problems are worth solving functionally and the patterns that obfuscate
> code — see [`functional-code-design.md`](./functional-code-design.md). For Spring, JPA, Jackson
> and library choices, see [`functional-java-interop.md`](./functional-java-interop.md).

Target: **Java 25 (LTS)**. Everything below compiles with `--release 25` unless a block is tagged
`[PREVIEW]` (needs `--enable-preview --release <your-jdk>`) — preview APIs still change between
releases, so re-check them against your JDK, not against this page.

**How to try a snippet in 3 seconds** — compact source files + instance `main` are final in 25:

```java
// scratch.java  — no class, no String[] args, no imports
import module java.base;        // JEP 511: pulls in java.util.*, java.util.function.*, java.util.stream.*

void main() {
    var names = List.of("ada", "grace", "alan");
    IO.println(names.stream().map(String::toUpperCase).toList());
}
```

```bash
java scratch.java                      # run straight from source, no javac
java --enable-preview scratch.java     # for [PREVIEW] blocks
```

**Mental model.** Java is not Haskell and pretending otherwise produces unreadable code. What
actually pays off in a Java codebase, in order of value:

```text
1. Immutable data          -> records + List.of/copyOf          (biggest win, lowest cost)
2. Total functions         -> sealed interfaces + switch        (compiler proves exhaustiveness)
3. Explicit absence        -> Optional as a RETURN type only
4. Explicit failure        -> Result/Either instead of exceptions in pipelines
5. Pipelines               -> Stream/Gatherer for transforms, NOT for side effects
6. Point-free/currying     -> rarely worth it; use where it removes real duplication
```

---

## 1. Lambdas & method references

```java
Runnable  r  = () -> System.out.println("go");
Function<String, Integer> len = s -> s.length();
BiFunction<Integer, Integer, Integer> add = (a, b) -> a + b;
Comparator<String> byLen = (a, b) -> { return Integer.compare(a.length(), b.length()); }; // block body needs return
//                       NOT (a, b) -> a.length() - b.length()  — int subtraction overflows
```

The four method-reference forms — know which one you're writing, the compiler errors are opaque:

```java
Function<String, Integer> parse   = Integer::parseInt;      // 1. static
Predicate<String>         isEmpty = ""::equals;             // 2. bound instance   (receiver fixed)
Function<String, Integer> length  = String::length;         // 3. unbound instance (receiver = arg 1)
Supplier<ArrayList<String>> fresh = ArrayList::new;         // 4. constructor
IntFunction<String[]>       array = String[]::new;          // 4b. array constructor
```

```java
// unbound form also absorbs extra args: (receiver, arg) -> receiver.method(arg)
BiFunction<String, String, Boolean> startsWith = String::startsWith;
```

**Capture rules / footguns**

```java
int counter = 0;
list.forEach(x -> counter++);            // ERROR: local must be effectively final

// Don't reach for an array/AtomicInteger to "fix" it — that's a loop wearing a lambda costume.
long n = list.stream().filter(this::matches).count();   // do this instead
```

```java
// `this` inside a lambda is the ENCLOSING instance (unlike an anonymous class).
// Method refs capture the receiver EAGERLY:
Supplier<String> s = this.name::toUpperCase;   // NPE HERE if name is null, not on s.get()
Supplier<String> t = () -> this.name.toUpperCase(); // NPE deferred to t.get()
```

```java
// Overload ambiguity: a lambda has no type of its own.
Object o = () -> {};                 // ERROR: Object is not a functional interface
var f    = (Function<Integer,Integer>) x -> x + 1;   // cast or declare the target type
```

---

## 2. The functional interface catalog

| Shape | Interface | Abstract method |
|---|---|---|
| `T -> R` | `Function<T,R>` | `apply` |
| `T -> T` | `UnaryOperator<T>` | `apply` |
| `(T,U) -> R` | `BiFunction<T,U,R>` | `apply` |
| `(T,T) -> T` | `BinaryOperator<T>` | `apply` |
| `T -> boolean` | `Predicate<T>` | `test` |
| `(T,U) -> boolean` | `BiPredicate<T,U>` | `test` |
| `T -> void` | `Consumer<T>` | `accept` |
| `(T,U) -> void` | `BiConsumer<T,U>` | `accept` |
| `() -> T` | `Supplier<T>` | `get` |
| `() -> void` | `Runnable` | `run` |
| `() -> T throws` | `Callable<T>` | `call` |

All live in `java.util.function` except `Runnable` (`java.lang`) and `Callable`
(`java.util.concurrent`). `UnaryOperator`/`BinaryOperator` *extend* `Function`/`BiFunction`, so they
are assignable to them but not the reverse — declare the narrower type where you can.

**Primitive specializations exist to kill boxing.** In a hot loop, `Function<Integer,Integer>` boxes
twice per element; `IntUnaryOperator` boxes zero times.

```text
IntFunction<R>    ToIntFunction<T>    IntUnaryOperator   IntBinaryOperator
IntPredicate      IntConsumer         IntSupplier        ObjIntConsumer<T>
                  ... same for Long and Double; ToIntBiFunction<T,U>, IntToDoubleFunction, etc.
```

```java
@FunctionalInterface                 // not required, but makes accidental 2nd abstract method a compile error
interface Validator<T> {
    List<String> validate(T value);
    default Validator<T> and(Validator<T> other) {
        return v -> Stream.concat(validate(v).stream(), other.validate(v).stream()).toList();
    }
}
```

---

## 3. Composition

```java
Function<String,String> trim  = String::trim;
Function<String,String> upper = String::toUpperCase;

trim.andThen(upper).apply("  ok ");   // trim FIRST  -> "OK"
upper.compose(trim).apply("  ok ");   // trim FIRST  -> "OK"   (same thing, read right-to-left)

Predicate<String> nonBlank = Predicate.not(String::isBlank);
Predicate<String> shortId  = nonBlank.and(s -> s.length() < 8).or("root"::equals);

Consumer<Order> audit = log::info;
audit.andThen(metrics::record).accept(order);    // both run, in order
```

```java
// Fold a list of predicates/functions — the generic "compose N steps" idiom
Predicate<User> allRules = rules.stream().reduce(u -> true, Predicate::and);
Function<Req,Req> pipeline = filters.stream().reduce(Function.identity(), Function::andThen);
```

**Comparator composition — the #1 source of silent sorting bugs:**

```java
// .reversed() applies to the WHOLE chain built so far, not the last key.
Comparator<Emp> wrong = comparing(Emp::dept).thenComparing(Emp::salary).reversed();
//                      -> dept DESC, salary DESC

Comparator<Emp> right = comparing(Emp::dept)
        .thenComparing(comparing(Emp::salary).reversed());   // dept ASC, salary DESC
// or:  .thenComparing(Emp::salary, Comparator.reverseOrder())

Comparator<Emp> nullSafe = comparing(Emp::manager, nullsLast(comparing(Emp::name)));
Comparator<Emp> fast     = comparingInt(Emp::age);           // no boxing
```

`Function.identity()` returns a cached singleton; `x -> x` allocates a new lambda class per call
site. Behaviourally identical — prefer `identity()` for intent, e.g. `toMap(User::id, identity())`.

---

## 4. Optional — the rules

```text
DO    return Optional<T> from a method that may legitimately find nothing
DON'T use it as a field, a parameter, a collection element, or a map value
DON'T call .get()                      (use .orElseThrow() — same thing, honest name)
DON'T call .isPresent() + .get()       (that's an if-statement with extra steps)
```

```java
Optional<User> byId(String id);

String display = byId(id)
        .map(User::name)
        .filter(Predicate.not(String::isBlank))
        .map(String::toUpperCase)
        .orElse("ANONYMOUS");

User u = byId(id).orElseThrow(() -> new NotFoundException(id));
byId(id).ifPresentOrElse(this::render, this::render404);
Optional<User> any = byId(id).or(() -> byEmail(id));          // lazy fallback, Java 9+
```

```java
// Flatten Optionals inside a stream — .stream() on Optional (Java 9+) beats filter/map
List<User> found = ids.stream().map(this::byId).flatMap(Optional::stream).toList();
```

**Footguns**

```java
opt.orElse(expensiveDefault());      // ALWAYS evaluates the argument, even when present
opt.orElseGet(this::expensiveDefault);  // lazy — use this for anything non-constant

Optional.of(maybeNull);              // NPEs immediately; you meant ofNullable
map.get(k) == null ? ... : ...       // prefer Optional.ofNullable(map.get(k)) at the boundary
```

`Optional` is **not `Serializable`** — another reason it stays out of fields and DTOs. It is also a
*value-based* class: never synchronize on one and never rely on `==`/identity.
`OptionalInt/Long/Double` exist but have no `map`/`flatMap`; only worth it in measured hot paths.

---

## 5. Streams — the shape of a pipeline

```text
SOURCE  ->  0..n INTERMEDIATE (lazy, return Stream)  ->  1 TERMINAL (eager, consumes)
A stream is single-use. Reusing one throws IllegalStateException: stream has already been operated upon.
Nothing runs until the terminal op. No terminal op = no work done.
```

**Sources**

```java
coll.stream();                     Arrays.stream(arr);            Stream.of(a, b, c);
Stream.empty();                    Stream.ofNullable(maybeNull);  // 0 or 1 element
IntStream.range(0, n);             IntStream.rangeClosed(1, n);
Stream.iterate(1, x -> x * 2);                       // INFINITE — must be limited
Stream.iterate(1, x -> x < 100, x -> x * 2);         // 3-arg, self-terminating (Java 9+)
Stream.generate(Math::random).limit(10);
"abc".chars();                     Pattern.compile(",").splitAsStream(csv);
map.entrySet().stream();           random.ints(10, 0, 100);
```

```java
// Files.lines holds an OS handle — ALWAYS in try-with-resources
try (Stream<String> lines = Files.lines(path)) {
    return lines.filter(l -> l.startsWith("ERROR")).count();
}
```

**Intermediate**

```java
.map(f) .mapToInt(f) .boxed() .asLongStream()
.filter(p) .distinct() .sorted() .sorted(cmp) .limit(n) .skip(n)
.flatMap(x -> subStream)          // 1 -> many, allocates a Stream per element
.mapMulti((x, sink) -> ...)       // 1 -> many without allocating (Java 16+), for fan-out hot paths
.takeWhile(p) .dropWhile(p)       // prefix-based; STOP at first false / START at first false
.peek(action)                     // debugging only — see footgun below
```

**Terminal**

```java
.toList()                         // immutable, null-tolerant, Java 16+ — the default choice
.collect(toCollection(ArrayList::new))   // when you need a specific mutable type
.forEach(c) .forEachOrdered(c) .count() .toArray(String[]::new)
.reduce(id, op) .reduce(op)       // returns Optional when no identity
.min(cmp) .max(cmp) .findFirst() .findAny()
.anyMatch(p) .allMatch(p) .noneMatch(p)    // short-circuit; allMatch/noneMatch are TRUE on empty
```

**Footguns**

```java
// 1. peek may never run: the JDK elides it when the terminal op can short-circuit or skip elements.
list.stream().peek(log::debug).count();     // count() may skip the whole pipeline

// 2. sorted()/distinct() on an infinite stream never terminates. limit() BEFORE sorted().
Stream.iterate(1, x -> x + 1).sorted();     // hangs

// 3. takeWhile != filter. takeWhile stops at the first mismatch:
Stream.of(1, 2, 9, 3).takeWhile(x -> x < 5).toList();   // [1, 2]   NOT [1, 2, 3]

// 4. Stateful lambdas are undefined behaviour, silently wrong under parallel:
var seen = new HashSet<String>();
list.stream().filter(seen::add).toList();   // works sequentially, corrupts in parallel -> use distinct()

// 5. reduce's accumulator must be associative and side-effect free; the identity must be a true
//    identity (op(id, x) == x), or parallel results drift.
```

---

## 6. Collectors

```java
import static java.util.stream.Collectors.*;

Map<Dept, List<Emp>>    byDept   = emps.stream().collect(groupingBy(Emp::dept));
Map<Dept, Long>         headcount= emps.stream().collect(groupingBy(Emp::dept, counting()));
Map<Dept, Set<String>>  names    = emps.stream().collect(groupingBy(Emp::dept, mapping(Emp::name, toSet())));
Map<Boolean, List<Emp>> split    = emps.stream().collect(partitioningBy(e -> e.salary() > 100_000));
String                  csv      = emps.stream().map(Emp::name).collect(joining(", ", "[", "]"));
```

```java
// Ordered/sorted result: supply the map factory explicitly. groupingBy returns a HashMap.
Map<Dept, List<Emp>> sorted = emps.stream()
        .collect(groupingBy(Emp::dept, TreeMap::new, toList()));
```

```java
// Downstream shaping
groupingBy(Emp::dept, filtering(e -> e.active(), toList()));     // filter AFTER grouping: keeps empty groups
groupingBy(Emp::dept, flatMapping(e -> e.skills().stream(), toSet()));
groupingBy(Emp::dept, summingInt(Emp::salary));
groupingBy(Emp::dept, summarizingInt(Emp::salary));              // count/sum/min/avg/max in one pass
groupingBy(Emp::dept, collectingAndThen(maxBy(comparingInt(Emp::salary)), Optional::orElseThrow));
```

```java
// teeing: two collectors, one pass (Java 12+)
record Stats(long count, int total) {}
Stats s = emps.stream().collect(teeing(counting(), summingInt(Emp::salary),
                                       (c, t) -> new Stats(c, t)));
```

**toMap footguns — these bite in production, not in tests:**

```java
// 1. Duplicate key -> IllegalStateException. Always pass a merge function when keys aren't proven unique.
emps.stream().collect(toMap(Emp::email, identity()));                  // throws on dupes
emps.stream().collect(toMap(Emp::email, identity(), (a, b) -> b));     // last-wins, explicit

// 2. A NULL VALUE throws NPE (HashMap.merge), even though HashMap allows nulls:
emps.stream().collect(toMap(Emp::id, Emp::manager));                   // NPE if any manager is null
emps.stream().collect(HashMap::new, (m,e) -> m.put(e.id(), e.manager()), HashMap::putAll);  // workaround

// 3. Need insertion order? Fourth arg.
emps.stream().collect(toMap(Emp::id, identity(), (a,b) -> a, LinkedHashMap::new));
```

`toUnmodifiableList/Set/Map` reject nulls outright — a useful assertion, and the right default for
anything returned across a module boundary.

---

## 7. Gatherers — custom intermediate ops (final since Java 24)

`Collector` was the extension point for *terminal* ops. `Gatherer` is the one for *intermediate* ops.
Before this, "group consecutive runs" or "sliding window" meant dropping out of the stream entirely.

**Built-ins** (`java.util.stream.Gatherers`) — the output comments below are actual run output,
not sketched:

```java
var words = List.of("ant", "bee", "cow", "ape", "bat");

words.stream().gather(Gatherers.windowFixed(2)).toList();
// [[ant, bee], [cow, ape], [bat]]              last window is short, not padded

words.stream().gather(Gatherers.windowSliding(2)).toList();
// [[ant, bee], [bee, cow], [cow, ape], [ape, bat]]

words.stream().gather(Gatherers.fold(() -> "", (acc, w) -> acc + w)).toList();
// [antbeecowapebat]                            fold emits ONE element (a stream, not a value)

words.stream().gather(Gatherers.scan(() -> 0, (n, w) -> n + w.length())).toList();
// [3, 6, 9, 12, 15]                            running totals — emits one per input

words.stream().gather(Gatherers.mapConcurrent(4, this::httpLookup)).toList();
// ordered results, <=4 in flight, each task on a VIRTUAL THREAD — the practical way to
// parallelise blocking IO in a stream. Do NOT use parallel() for IO (see §13).
```

**Writing one.** `Gatherer.ofSequential(initializer, integrator)` covers ~90% of real cases.
The integrator returns `true` to keep consuming, `false` to short-circuit the upstream.

```java
// Stateful: deduplicate by an extracted key (there is no distinctBy in the JDK)
static <T, K> Gatherer<T, Set<K>, T> distinctBy(Function<? super T, ? extends K> key) {
    return Gatherer.ofSequential(
            HashSet::new,
            Gatherer.Integrator.ofGreedy(
                    (seen, item, down) -> !seen.add(key.apply(item)) || down.push(item)));
}
```

```java
// Short-circuiting: takeWhile that KEEPS the element that matched
static <T> Gatherer<T, Void, T> takeUntilInclusive(Predicate<? super T> stop) {
    return Gatherer.ofSequential(
            () -> null,
            (state, item, down) -> down.push(item) && !stop.test(item));
}

words.stream().gather(takeUntilInclusive("cow"::equals)).toList();  // [ant, bee, cow]
```

```text
ofGreedy(..)  = "I never short-circuit" -> lets the JDK optimise; use it unless you return false.
down.push(x)  returns false when the DOWNSTREAM is done (e.g. a later .limit()). Honour it.
Gatherer.of(initializer, integrator, combiner, finisher) = the parallel-capable full form.
Gatherers compose: .gather(a).gather(b) fuses into one pass — no intermediate collection.
```

**Footgun:** a gatherer built with `ofSequential` forces that segment of a parallel stream to run
sequentially. That's usually what you want for stateful logic — but don't be surprised when
`parallel()` stops helping.

---

## 8. Algebraic data types: sealed + records + pattern matching

This is the highest-leverage "functional" feature in modern Java. A `sealed` hierarchy of `record`s
is a sum-of-products type, and `switch` over it is checked for exhaustiveness by the compiler.

```java
sealed interface Shape permits Circle, Rect, Group {}

record Circle(double radius)            implements Shape {}
record Rect(double w, double h)         implements Shape {}
record Group(List<Shape> children)      implements Shape {}
```

```java
final class Shapes {
    static double area(Shape s) {
        return switch (s) {                           // no default: adding a 4th Shape breaks the BUILD
            case Circle(double r)         -> Math.PI * r * r;
            case Rect(double w, double h) -> w * h;
            case Group(List<Shape> kids)  -> kids.stream().mapToDouble(Shapes::area).sum();
        };
    }
}
```

```java
// Guards, nesting, and var in patterns
static String describe(Shape s) {
    return switch (s) {
        case Circle c when c.radius() <= 0 -> "degenerate";
        case Circle(var r)                 -> "circle r=" + r;
        case Rect(var w, var h) when w == h-> "square " + w;
        case Rect r                        -> "rect " + r.w() + "x" + r.h();
        case Group(var kids)               -> "group of " + kids.size();
    };
}
```

```java
// null in switch: without a `case null`, switch throws NPE (as it always has).
switch (shape) {
    case null      -> handleMissing();
    case Circle c  -> ...;
    default        -> ...;
}
```

**Why this beats the visitor pattern and beats `instanceof` chains:** exhaustiveness is enforced,
the data stays dumb, and adding a case is a compile error at every site that must change — which is
exactly the refactoring signal you want.

**Records: the canonical/compact constructor is your validation + defensive-copy seam.**

```java
record Order(String id, List<Item> items) {
    Order {                                        // compact constructor — no parameter list
        Objects.requireNonNull(id);
        items = List.copyOf(items);                // defensive copy; also rejects nulls
        if (id.isBlank()) throw new IllegalArgumentException("blank id");
    }
    // "wither" — records have no copy syntax, write the ones you need
    Order withItems(List<Item> newItems) { return new Order(id, newItems); }
}
```

> Without `List.copyOf`, a record is **not** immutable — the caller keeps a live reference to the
> list you stored. This is a real trust-boundary bug, not a style point.

---

## 9. Errors as values: Result / Either

Exceptions are a side channel that streams and `CompletableFuture` handle badly. For domain failures
(validation, parsing, lookup) model the failure in the type. Reserve exceptions for bugs and for
genuinely exceptional IO.

```java
sealed interface Result<T, E> permits Ok, Err {
    static <T, E> Result<T, E> ok(T v)  { return new Ok<>(v); }
    static <T, E> Result<T, E> err(E e) { return new Err<>(e); }

    default <R> Result<R, E> map(Function<? super T, ? extends R> f) {
        return switch (this) {
            case Ok<T, E>(T v)  -> ok(f.apply(v));
            case Err<T, E>(E e) -> err(e);
        };
    }
    default <R> Result<R, E> flatMap(Function<? super T, ? extends Result<R, E>> f) {
        return switch (this) {
            case Ok<T, E>(T v)  -> f.apply(v);
            case Err<T, E>(E e) -> err(e);
        };
    }
    default <R> R fold(Function<? super T, ? extends R> onOk,
                       Function<? super E, ? extends R> onErr) {
        return switch (this) {
            case Ok<T, E>(T v)  -> onOk.apply(v);
            case Err<T, E>(E e) -> onErr.apply(e);
        };
    }
    default Optional<T> toOptional() { return fold(Optional::of, e -> Optional.empty()); }
}
record Ok<T, E>(T value)  implements Result<T, E> {}
record Err<T, E>(E error) implements Result<T, E> {}
```

```java
// map    = transform the success value            (T -> R)
// flatMap= chain another fallible step            (T -> Result<R,E>)   <- short-circuits on Err
// fold   = leave the Result world, exhaustively   (both branches forced by the compiler)
```

**Checked exceptions in lambdas.** `Function` can't throw checked exceptions. Two honest options:

```java
@FunctionalInterface
interface ThrowingFunction<T, R, X extends Exception> { R apply(T t) throws X; }

// (a) LIFT into a Result — preferred; failure stays a value
static <T, R, X extends Exception> Function<T, Result<R, X>> lifted(ThrowingFunction<T, R, X> f) {
    return t -> {
        try { return Result.ok(f.apply(t)); }
        catch (Exception e) { @SuppressWarnings("unchecked") X x = (X) e; return Result.err(x); }
    };
}

// (b) WRAP and rethrow — for the boundary where you really do want to blow up
static <T, R> Function<T, R> unchecked(ThrowingFunction<T, R, ?> f) {
    return t -> {
        try { return f.apply(t); }
        catch (RuntimeException e) { throw e; }
        catch (Exception e)        { throw new CompletionException(e); }
    };
}
```

```java
// Usage: keep only the values that parsed, drop the rest
List<Integer> parsed = Stream.of("1", "2", "x")
        .map(lifted(Integer::parseInt))
        .flatMap(r -> r.toOptional().stream())
        .toList();                                    // [1, 2]
```

> **Inference footgun (verified):** `lifted(Integer::parseInt).apply(s)` inside a lambda fails to
> infer — a generic method in *receiver* position gets no target type. Assign it first:
> `Function<String, Result<Integer, Exception>> parse = lifted(Integer::parseInt);`

**Don't hand-roll this if you already have a library.** Vavr (`Either`, `Try`, persistent
collections) and jOOL are mature. The 40 lines above exist so you don't add a dependency for one
use site — not as a replacement for a real FP library in a codebase that leans on it.

---

## 10. Laziness, memoization, and caching

```java
// Memoize a pure function. ConcurrentHashMap gives you atomic compute + visibility for free.
static <T, R> Function<T, R> memoize(Function<T, R> f) {
    Map<T, R> cache = new ConcurrentHashMap<>();
    return t -> cache.computeIfAbsent(t, f);
}
```

> **Hard footgun:** the mapping function passed to `computeIfAbsent` must **not** touch the same
> map. A recursive memoized function (fib, graph walk) will throw `IllegalStateException:
> Recursive update` or deadlock the bin. For recursion, compute into a local then `putIfAbsent`,
> or use an explicit two-step `get`/`put`.

```java
// Lazy singleton supplier — the classic
static <T> Supplier<T> lazy(Supplier<T> init) {
    return new Supplier<>() {
        private T value;
        private boolean done;
        public synchronized T get() {
            if (!done) { value = init.get(); done = true; }
            return value;
        }
    };
}
```

```java
// [PREVIEW in 25 — JEP 502] StableValue: a lazily-computed, JIT-constant-foldable final.
// Replaces the double-checked-locking/holder idiom, and unlike the Supplier above it costs
// nothing after the first read because the JIT treats it as constant.
private static final StableValue<Config> CONFIG = StableValue.of();
Config cfg = CONFIG.orElseSet(() -> Config.load());
```

---

## 11. Higher-order functions, currying, partial application

```java
static <A, B, C> Function<A, Function<B, C>> curry(BiFunction<A, B, C> f) {
    return a -> b -> f.apply(a, b);
}

Function<Integer, Integer> add5 = curry((Integer a, Integer b) -> a + b).apply(5);
add5.apply(3);                                   // 8
```

```java
// Partial application is usually clearer written by hand:
Function<String, Report> forTenant(TenantId id) { return name -> build(id, name); }
```

```java
// Functions as strategy / dependency — replaces a 1-method interface + 3 impl classes
record Pricing(UnaryOperator<Money> discount, Predicate<Order> eligible) {}

static final Pricing BLACK_FRIDAY = new Pricing(m -> m.times(0.7), o -> o.total().isOver(50));
```

**When NOT to curry.** If the curried form reads worse than the two-arg call, it's cargo cult.
Java has no partial-application syntax and no auto-currying; every level costs a lambda allocation
and a type parameter in the signature.

---

## 12. Immutability toolkit

```java
List.of(a, b, c)          Set.of(...)        Map.of(k, v, ...)    Map.ofEntries(entry(k,v), ...)
List.copyOf(mutable)      // defensive snapshot; no-op if already immutable
Collections.unmodifiableList(l)   // a VIEW — the backing list can still change under you
stream.toList()           // immutable, allows nulls
stream.collect(toUnmodifiableList())   // immutable, REJECTS nulls
```

```text
List.of(..)                 : rejects null elements AND null probes — list.contains(null) THROWS NPE
Set.of/Map.of               : iteration order is UNSPECIFIED and deliberately varies between JVM runs.
                              Never build a stable hash/signature by iterating one.
Collections.unmodifiable..  : NOT a copy. Caller holding the original can mutate it. Rarely what you want.
Arrays.asList(arr)          : fixed-size VIEW over the array. set() works, add() throws. Backed by arr.
```

```java
// Persistent update of an immutable map without a library
Map<K, V> next = Stream.concat(current.entrySet().stream(), Stream.of(Map.entry(k, v)))
        .collect(toUnmodifiableMap(Map.Entry::getKey, Map.Entry::getValue, (a, b) -> b));
// O(n) per update. If you do this in a loop, you want Vavr/PCollections, not a stream.
```

---

## 13. Parallelism: `parallel()` vs `mapConcurrent` vs structured concurrency

```text
parallel()              CPU-bound, big N, splittable source. Runs on the SHARED ForkJoinPool.commonPool.
Gatherers.mapConcurrent IO-bound / blocking calls. Virtual threads, bounded concurrency, ORDER PRESERVED.
StructuredTaskScope     A fixed set of heterogeneous subtasks with a shared lifetime + cancellation.
CompletableFuture       Non-blocking composition across callbacks/reactive libs.
```

**`parallel()` pays off only when all of these hold:**

```text
[ ] source splits cheaply    -> ArrayList, arrays, IntStream.range   (NOT LinkedList, Files.lines, iterators)
[ ] N is large               -> thousands+, not dozens
[ ] per-element work is real -> not just a field read
[ ] no shared mutable state, no locks, no IO
[ ] the reduction is associative and the collector is cheap to merge
```

> **The production footgun:** `parallel()` uses `ForkJoinPool.commonPool()`, which is shared by the
> whole JVM and sized to `cores - 1`. One slow parallel stream in a request handler stalls every
> other parallel stream in the process. Never call `parallel()` on a request thread over
> caller-controlled data — an attacker-sized input becomes a process-wide stall. If you must,
> submit to a dedicated `ForkJoinPool`:
>
> ```java
> var pool = new ForkJoinPool(4);
> try { pool.submit(() -> data.parallelStream().map(this::work).toList()).join(); }
> finally { pool.shutdown(); }
> ```
> (This works because a parallel stream runs in the FJP that started it — it is an implementation
> detail, not a specified guarantee.)

```java
// Blocking IO in a pipeline: this is the right tool, not parallel()
List<Response> responses = urls.stream()
        .gather(Gatherers.mapConcurrent(16, this::httpGet))   // <=16 in flight, virtual threads
        .toList();
```

```java
// [PREVIEW in 25 — JEP 505] Structured concurrency: fan out, join, propagate cancellation.
record Profile(String name, List<String> orders) {}

Profile load(UserId id) throws Exception {
    try (var scope = StructuredTaskScope.open()) {          // default: all must succeed
        var name   = scope.fork(() -> userService.name(id));
        var orders = scope.fork(() -> orderService.forUser(id));
        scope.join();                                        // throws if either failed; cancels the other
        return new Profile(name.get(), orders.get());
    }
}

// first-success wins, losers are cancelled
try (var scope = StructuredTaskScope.open(StructuredTaskScope.Joiner.<String>anySuccessfulOrThrow())) {
    scope.fork(() -> mirrorA.fetch());
    scope.fork(() -> mirrorB.fetch());
    return scope.join();
}
```

```text
Joiners: allSuccessfulOrThrow()  -> Joiner<T, List<T>>
         anySuccessfulOrThrow()  -> Joiner<T, T>
         awaitAllSuccessfulOrThrow() / awaitAll() -> Joiner<T, Void>
         allUntil(Predicate<Subtask<T>>)          -> Joiner<T, List<Subtask<T>>>
```
This API changed shape in every preview round (`ShutdownOnFailure` is gone). Pin your JDK and
re-check `javap java.util.concurrent.StructuredTaskScope$Joiner` after any upgrade.

**Immutable context instead of `ThreadLocal`** — `ScopedValue` is final in 25 and is the correct
carrier for request context across virtual threads:

```java
static final ScopedValue<Principal> CALLER = ScopedValue.newInstance();

ScopedValue.where(CALLER, principal).run(() -> handle(request));   // bound for this dynamic scope only
// deep inside: CALLER.get()  — immutable, auto-unbound on exit, inherited by forked subtasks
```

---

## 14. `CompletableFuture` as the async monad

```java
CompletableFuture<Invoice> f = CompletableFuture
        .supplyAsync(() -> loadOrder(id), executor)      // ALWAYS pass your own executor
        .thenApply(Order::normalize)                     // map       : T -> R
        .thenCompose(o -> priceAsync(o))                 // flatMap   : T -> CF<R>
        .thenCombine(taxAsync(id), Invoice::new)         // zip       : (T,U) -> R
        .exceptionally(t -> Invoice.failed(t))           // recover
        .orTimeout(2, TimeUnit.SECONDS);

CompletableFuture.allOf(a, b, c).thenApply(v -> List.of(a.join(), b.join(), c.join()));
```

```text
thenApply  vs thenApplyAsync : non-Async may run on the COMPLETING thread (could be an IO thread).
join()     vs get()          : join throws unchecked CompletionException; get throws checked.
exceptionally                : sees CompletionException-wrapped causes — unwrap with t.getCause().
handle / whenComplete        : handle transforms both paths; whenComplete observes without changing.
allOf(...)                   : returns CF<Void>; you still need join() per future to read values.
```
Default `*Async` with no executor uses `ForkJoinPool.commonPool()` — same shared-pool hazard as §13.

---

## 15. Security footguns in functional Java

These are the ones that actually show up in reviews and pentests, not theory.

```java
// 1. Unbounded laziness on untrusted input = memory DoS
Stream.iterate(seed, f)                  // infinite; a missing limit() is an OOM
request.lines().collect(toList());       // bound it: .limit(MAX_LINES) BEFORE collecting
```

```java
// 2. Resource leak -> fd exhaustion. Every stream over IO must be closed.
Files.walk(root).filter(...).toList();   // LEAKS. Wrap in try-with-resources.
// Files.walk on a symlinked tree also escapes the root unless you check the real path.
```

```java
// 3. Regex in a stream is still a regex. splitAsStream/matches on attacker input = ReDoS.
Pattern.compile(userSuppliedPattern);    // never compile untrusted patterns
```

```java
// 4. Records leak mutable internals. getClass()-based equals is fine, but arrays are not:
record Token(byte[] bytes) {}            // equals/hashCode use ARRAY IDENTITY, and the
                                         // accessor hands out the live array. Wrap or copy.
```

```java
// 5. Exceptions inside a parallel stream surface as an arbitrary one of N failures; the rest are
//    suppressed and silently lost. Collect failures as values (§9) when you must audit them.
```

```java
// 6. Lambdas ARE serializable if the target interface is (java.io.Serializable). A serialized
//    lambda carries a method handle to arbitrary code — never deserialize one from a peer.
```

```java
// 7. Don't log the whole object in a peek/Consumer. Records' generated toString() prints EVERY
//    component, including the password field someone added last sprint.
record Credentials(String user, String password) {
    @Override public String toString() { return "Credentials[user=" + user + ", password=***]"; }
}
```

---

## 16. Review checklist

```text
[ ] Optional used only as a return type; no .get(); orElseGet for anything non-constant
[ ] toMap has a merge function, or duplicate keys are structurally impossible
[ ] No null values fed into toMap/groupingBy downstream collectors
[ ] Comparator .reversed() placement verified against a test with >=3 elements
[ ] No stateful/side-effecting lambdas in map/filter; no shared mutable accumulator
[ ] Every Files.* / IO stream inside try-with-resources
[ ] parallel() justified by a benchmark, not a vibe; never on caller-sized untrusted input
[ ] Blocking IO uses Gatherers.mapConcurrent or structured concurrency, not parallel()
[ ] Records defensively copy collections/arrays in the compact constructor
[ ] sealed + exhaustive switch instead of instanceof chains or a default branch
[ ] Domain failures are Result values; exceptions reserved for bugs and real IO faults
[ ] No preview API (StableValue, StructuredTaskScope) in a module you can't pin to a JDK
```

---

## 17. One-liners you reach for weekly

```java
// frequency count
Map<String, Long> freq = words.stream().collect(groupingBy(identity(), counting()));

// top N by score
List<Item> top = items.stream().sorted(comparingInt(Item::score).reversed()).limit(10).toList();

// index a list by id
Map<Id, Item> byId = items.stream().collect(toMap(Item::id, identity()));

// invert a map
Map<V, K> inverted = m.entrySet().stream().collect(toMap(Map.Entry::getValue, Map.Entry::getKey));

// flatten nested collections
List<Skill> all = emps.stream().flatMap(e -> e.skills().stream()).distinct().toList();

// partition into batches of 100
List<List<Row>> batches = rows.stream().gather(Gatherers.windowFixed(100)).toList();

// first match or throw
Item it = items.stream().filter(p).findFirst().orElseThrow(() -> new NotFound(p));

// sum a field without boxing
long total = orders.stream().mapToLong(Order::cents).sum();

// zip two lists (no built-in zip; index over the shorter one)
var zipped = IntStream.range(0, Math.min(a.size(), b.size()))
        .mapToObj(i -> Map.entry(a.get(i), b.get(i))).toList();

// dedupe by key, keeping first
List<User> unique = users.stream().gather(distinctBy(User::email)).toList();

// null-safe stream over a possibly-null collection
Stream<T> s = Optional.ofNullable(maybeNull).stream().flatMap(Collection::stream);

// join with a separator, skipping blanks
String csv = parts.stream().filter(Predicate.not(String::isBlank)).collect(joining(","));
```

---

## Verification notes

All non-preview snippets were compiled and run with `javac --release 25` on Temurin JDK 26.0.2 —
including the gatherers (output shown inline in §7), the `Result` type, the `lifted`/`unchecked`
adapters, `memoize`, `curry`, and `ScopedValue`.

The two `[PREVIEW]` blocks were checked against **JDK 26's** preview API (`--enable-preview`), not
JDK 25's, since only 26 was installed here. `StructuredTaskScope.open(...)` / `Joiner` and
`StableValue` are previews in 25 as well, but **treat their exact signatures as unverified for 25**
and confirm against your own JDK before relying on them.



