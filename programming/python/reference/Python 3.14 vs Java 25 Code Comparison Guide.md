# Python 3.14 vs Java 25: Code Comparison Guide

Oct 5, 2026 · @Den

## Contents

- [How the code runs: compilation vs interpretation](#how-the-code-runs-compilation-vs-interpretation)
  - [Same function, two kinds of bytecode](#same-function-two-kinds-of-bytecode)
  - [When type errors surface](#when-type-errors-surface)
  - [Pipeline side by side](#pipeline-side-by-side)
- [Run, build and inspect](#run-build-and-inspect)
- [Program structure](#program-structure)
- [Variables, types and numbers](#variables-types-and-numbers)
  - [Numbers behave differently](#numbers-behave-differently)
  - [Lazy annotations in Python 3.14](#lazy-annotations-in-python-314)
  - [Null](#null)
- [Control flow and pattern matching](#control-flow-and-pattern-matching)
  - [Loops](#loops)
  - [Matching on types and structure](#matching-on-types-and-structure)
  - [Matching sequences (Python only)](#matching-sequences-python-only)
- [Functions, methods and lambdas](#functions-methods-and-lambdas)
  - [Defaults, keywords and varargs](#defaults-keywords-and-varargs)
  - [Lambdas and function references](#lambdas-and-function-references)
  - [Closures](#closures)
- [Classes, records and interfaces](#classes-records-and-interfaces)
  - [Data carriers](#data-carriers)
  - [Inheritance](#inheritance)
  - [Protocols vs interfaces](#protocols-vs-interfaces)
- [Collections: comprehensions vs streams](#collections-comprehensions-vs-streams)
- [Strings and templates](#strings-and-templates)
  - [Formatting](#formatting)
  - [Template strings (Python 3.14, PEP 750)](#template-strings-python-314-pep-750)
  - [Multi-line strings](#multi-line-strings)
  - [Equality trap](#equality-trap)
- [Error handling](#error-handling)
- [Concurrency](#concurrency)
  - [CPU-bound work](#cpu-bound-work)
  - [I/O-bound work: 10,000 one-second waits](#io-bound-work-10000-one-second-waits)
  - [Per-request context](#per-request-context)
- [Quick reference](#quick-reference)

## How the code runs: compilation vs interpretation

Both languages compile source to bytecode first. The difference is when that happens and what the bytecode knows: Python compiles silently at run time to untyped bytecode and interprets it, while Java compiles ahead of time with `javac` to typed bytecode that the JVM then JIT-compiles to native machine code.

All examples in this guide were run on CPython 3.14.6 and Temurin OpenJDK 25+36 (Linux x64).

&#91;embedded content: execution pipeline · Python 3.14 vs Java 25\]

The highlighted boxes mark where compilation happens. The outer lines show that code which never gets hot keeps running in each interpreter.

### Same function, two kinds of bytecode

```python
def add(a, b):
    return a + b
```

```java
static int add(int a, int b) { return a + b; }
```

Python bytecode (`python -m dis`). `BINARY_OP (+)` must check at run time what `a` and `b` are:

```text
RESUME                   0
LOAD_FAST_BORROW_LOAD_FAST_BORROW 1 (a, b)
BINARY_OP                0 (+)
RETURN_VALUE
```

Java bytecode (`javap -c`). `iadd` is an integer add; the types were fixed by the compiler:

```text
0: iload_0
1: iload_1
2: iadd
3: ireturn
```

After `add(1, 2)` runs 1,000 times, CPython's adaptive interpreter rewrites `BINARY_OP` into `BINARY_OP_ADD_INT` (shown by `dis.dis(add, adaptive=True)`). That is Python learning at run time what Java's compiler already knew.

### When type errors surface

Python runs the program until the bad line executes:

```python
def total(x):
    return x + 1

print("starting")   # this prints
print(total("1"))   # TypeError: can only concatenate str (not "int") to str
```

Java refuses to run at all:

```java
void main() {
    IO.println("starting");     // never runs
    IO.println(total("1"));     // error: String cannot be converted to int
}
int total(int x) { return x + 1; }
```

Type hints plus a checker such as mypy or pyright give Python a similar check before running, but the interpreter itself ignores hints.

### Pipeline side by side

| Stage | Python 3.14 (CPython) | Java 25 (HotSpot JVM) |
| --- | --- | --- |
| Compile step | Implicit, every time a module is loaded | Explicit `javac`, or in memory with `java File.java` |
| Compiled output | Code objects; imported modules cached as `__pycache__/*.cpython-314.pyc` | `.class` files, usually packaged as a JAR |
| Bytecode | Untyped (`BINARY_OP` works on any objects) | Typed (`iadd`, `dadd`, `invokevirtual`) |
| Type errors found | When the line runs | At compile time |
| Before execution | Nothing extra | Class loading and bytecode verification |
| Execution | Bytecode interpreter with adaptive specialization | Interpreter first, then tiered JIT (C1 quick, C2 optimizing) for hot methods |
| JIT | Experimental copy-and-patch JIT, off by default; `PYTHON_JIT=1` enables it in builds that include it | Mature and on by default |
| Ahead-of-time options | Not in CPython; third-party Cython, mypyc, Nuitka | AOT cache (JEP 483, 514, 515) for faster startup; GraalVM Native Image for full native binaries |
| Portability | `.pyc` is tied to one minor version (3.14) | `.class` runs on any JVM at or above its target version |

## Run, build and inspect

Python has one step (run the source); Java has two (compile, then run), though Java 25 can hide the first step for single files.

| Task | Python 3.14 | Java 25 |
| --- | --- | --- |
| Run a source file | `python app.py` | `java App.java` (compiled in memory, not saved) |
| Run a module or class | `python -m pkg.module` | `java -cp out pkg.Main` |
| Compile only | `python -m py_compile app.py`, `python -m compileall src/` | `javac -d out src/*.java` |
| Package | Wheel via `pip`/`uv build`; `python -m zipapp` for a runnable `.pyz` | `jar --create --file app.jar --main-class Main -C out .` |
| Run the package | `python app.pyz` | `java -jar app.jar` |
| Inspect bytecode | `python -m dis app.py`, or `dis.dis(func)` | `javap -c Main` |
| Turn on the JIT | `PYTHON_JIT=1 python app.py` (experimental) | On by default |
| Remove the GIL | Run the free-threaded build: `python3.14t app.py` | Not applicable; threads always run in parallel |
| Faster startup | Not applicable | Training run `java -XX:AOTCacheOutput=app.aot -jar app.jar`, then `java -XX:AOTCache=app.aot -jar app.jar` |
| Ship a runtime | Bundle with tools such as PyInstaller | `jlink` (custom runtime), `jpackage` (installer) |

Startup on the test machine, average of three runs of a one-line "hi" program:

| Command | Time |
| --- | --- |
| `python hi.py` | \~24 ms |
| `java -cp out Hi` (precompiled class) | \~51 ms |
| `java -jar app.jar` | \~65 ms |
| `java Hi.java` (compiles first) | \~990 ms |

Source-file mode pays for running `javac` in memory on every launch, so use it for scripts and learning, not production. The AOT cache gave no visible gain on this tiny program; it targets apps that load thousands of classes.

## Program structure

Python code can live at the top level of a file; Java code traditionally lives inside a class, but Java 25's compact source files remove that ceremony for small programs.

```python
# greet.py
import sys

def main() -> None:
    name = sys.argv[1] if len(sys.argv) > 1 else "world"
    print(f"Hello, {name}!")

if __name__ == "__main__":   # run only when executed, not when imported
    main()
```

Classic Java, still required for libraries and anything in a package:

```java
// Greet.java
public class Greet {
    public static void main(String[] args) {
        String name = args.length > 0 ? args[0] : "world";
        System.out.println("Hello, " + name + "!");
    }
}
```

Java 25 compact source file (JEP 512). No class, no `static`, and every package in `java.base` is imported automatically:

```java
// Greet.java
void main(String[] args) {
    String name = args.length > 0 ? args[0] : "world";
    IO.println("Hello, " + name + "!");
    IO.println(List.of(1, 2, 3));   // no import line needed
}
```

In regular class files, Java 25's module imports (JEP 511) replace long import lists, much like `from x import *` but resolved at compile time:

```java
import module java.base;   // brings in java.util, java.nio.file, java.time, ...
```

| Concept | Python | Java |
| --- | --- | --- |
| Unit of code | Module = one `.py` file | Class = one `.java` file (public class name = file name) |
| Grouping | Package = folder with modules | Package = folder + `package` line; module = `module-info.java` |
| Entry point | Any file; `if __name__ == "__main__"` guard | `main` method |
| Blocks | Indentation | Braces `{ }` and semicolons |
| Imports | Executed at run time, can be anywhere | Compile-time name resolution only |

## Variables, types and numbers

In Python a name can point to any object and hints are documentation; in Java every variable has a fixed type checked by the compiler, even when `var` infers it.

```python
count = 10
count = "ten"          # fine: the name now points to a str
price: float = "free"  # also runs: hints are not enforced
MAX = 100              # constant by convention only (typing.Final for checkers)
```

```java
int count = 10;
// count = "ten";      // error: String cannot be converted to int
var price = 9.99;      // inferred as double, still static
final int MAX = 100;   // enforced by the compiler
```

### Numbers behave differently

| Expression | Python 3.14 | Java 25 |
| --- | --- | --- |
| Largest int + 1 | `2 ** 64` → `18446744073709551616` (ints never overflow) | `Long.MAX_VALUE + 1` → `-9223372036854775808` (wraps silently) |
| `7 / 2` | `3.5` (true division) | `3` (int division) |
| Integer division `-7` by `2` | `-7 // 2` → `-4` (floor) | `-7 / 2` → `-3` (truncation) |
| Remainder `-7` by `2` | `-7 % 2` → `1` | `-7 % 2` → `-1` |
| Python-style floor in Java |  | `Math.floorDiv(-7, 2)` → `-4`, `Math.floorMod(-7, 2)` → `1` |
| Big numbers | Built in | `java.math.BigInteger` |
| `0.1 + 0.2` | `0.30000000000000004` | `0.30000000000000004` (same IEEE 754 doubles) |

Java has eight primitive types (`int`, `long`, `double`, `boolean`, ...) that are not objects; Python has only objects. Use `Math.addExact` in Java when overflow must raise an error instead of wrapping.

### Lazy annotations in Python 3.14

Annotations are no longer evaluated when a function or class is defined (PEP 649). Forward references work without quotes, and a missing name fails only when something inspects it:

```python
class Node:
    def next(self) -> Node:          # no quotes needed in 3.14
        return self

def f(x: UndefinedName) -> None: ... # defines fine

from annotationlib import get_annotations, Format
get_annotations(f, format=Format.STRING)   # {'x': 'UndefinedName', 'return': 'None'}
f.__annotations__                          # NameError only now
```

Java has no equivalent concept: types are part of the compiled signature and are always resolved at compile time.

### Null

Python uses `None`; Java uses `null` for any reference type (never for primitives). Java's `Optional<T>` makes "maybe missing" explicit in return types, the way `T | None` does in Python hints.

## Control flow and pattern matching

Both languages now destructure data in `match`/`switch`; the key difference is that Java's compiler proves every case is covered, while Python falls through silently unless you add `case _`.

### Loops

```python
for i in range(3):
    print(i)

for name in names:          # iterate any iterable
    ...

while n < 3:
    n += 1
```

```java
for (int i = 0; i < 3; i++) {
    System.out.println(i);
}

for (String name : names) { ... }   // enhanced for

while (n < 3) n++;
```

### Matching on types and structure

```python
import math
from dataclasses import dataclass

@dataclass
class Circle:
    r: float

@dataclass
class Rect:
    w: float
    h: float

def area(shape) -> float:
    match shape:
        case Circle(r):
            return math.pi * r * r
        case Rect(w, h) if w == h:      # guard
            return w * w
        case Rect(w, h):
            return w * h
        case _:
            raise TypeError(f"unknown shape: {shape!r}")
```

```java
sealed interface Shape permits Circle, Rect {}
record Circle(double r) implements Shape {}
record Rect(double w, double h) implements Shape {}

double area(Shape shape) {
    return switch (shape) {
        case Circle(double r) -> Math.PI * r * r;
        case Rect(double w, double h) when w == h -> w * w;   // guard
        case Rect(double w, double h) -> w * h;
        // no default needed: Shape is sealed
    };
}
```

Delete the last `Rect` case and Java fails to compile with "the switch expression does not cover all possible input values". Python would only fail at run time, when an unmatched value arrives.

### Matching sequences (Python only)

Python can match lists and dicts by shape; Java patterns work only on types and records:

```python
match cmd.split():
    case ["go", direction]:
        return f"going {direction}"
    case ["take", *items]:
        return f"taking {', '.join(items)}"
    case _:
        return "unknown"
```

```java
String[] p = cmd.split(" ");
return switch (p[0]) {
    case "go" -> "going " + p[1];
    case "take" -> "taking " + String.join(", ", Arrays.copyOfRange(p, 1, p.length));
    default -> "unknown";
};
```

Java 25 also previews primitive type patterns (JEP 507), for example `case int i when i > 40`, enabled with `--enable-preview`.

## Functions, methods and lambdas

Python functions are standalone objects with default and keyword arguments; Java has only methods inside types, uses overloading instead of defaults, and lambdas must fit a functional interface.

### Defaults, keywords and varargs

```python
def greet(name, greeting="Hello", *, punct="!"):
    return f"{greeting}, {name}{punct}"

greet("Ada")                 # Hello, Ada!
greet("Ada", punct="?")      # Hello, Ada?   keyword argument

def total(*nums):
    return sum(nums)
```

```java
String greet(String name) { return greet(name, "Hello"); }   // overload = default
String greet(String name, String greeting) {
    return greeting + ", " + name + "!";
}
// no keyword arguments: use a builder or a record for many options

int total(int... nums) { return IntStream.of(nums).sum(); }
```

### Lambdas and function references

```python
square = lambda x: x * x                     # single expression only
list(map(square, [1, 2, 3]))                 # [1, 4, 9]
sorted(["pear", "fig", "apple"], key=len)    # functions are plain values
```

```java
Function<Integer, Integer> square = x -> x * x;   // typed by an interface
List.of(1, 2, 3).stream().map(square).toList();   // [1, 4, 9]
fruits.sort(Comparator.comparing(String::length)); // method reference
```

### Closures

```python
def counter():
    count = 0
    def inc():
        nonlocal count          # rebinding an outer variable is allowed
        count += 1
        return count
    return inc
```

```java
int[] count = {0};              // captured locals must be effectively final,
Supplier<Integer> inc = () -> ++count[0];   // so mutate through a holder
```

| Feature | Python | Java |
| --- | --- | --- |
| Default arguments | Yes | No, use overloads |
| Keyword arguments | Yes | No |
| Return several values | `return a, b` (tuple) | Return a record |
| Lambda body | One expression | Expression or full block |
| Function type | Any callable | A functional interface (`Function`, `Supplier`, your own) |

## Classes, records and interfaces

A frozen dataclass and a record are near twins. The bigger differences are typing style (Python protocols are structural, Java interfaces are nominal) and privacy (a naming convention in Python, a compiler rule in Java).

### Data carriers

```python
from dataclasses import dataclass

@dataclass(frozen=True)
class Point:
    x: int
    y: int

    def dist2(self) -> int:
        return self.x ** 2 + self.y ** 2

Point(3, 4)                    # Point(x=3, y=4); ==, hash, repr generated
```

```java
record Point(int x, int y) {
    int dist2() { return x * x + y * y; }
}

new Point(3, 4)                // Point[x=3, y=4]; equals, hashCode, toString generated
```

### Inheritance

```python
class Animal:
    def __init__(self, name: str):
        self.name = name

    def speak(self) -> str:
        raise NotImplementedError

class Dog(Animal):
    def __init__(self, name: str):
        if not name.strip():
            raise ValueError("name")
        super().__init__(name)

    def speak(self) -> str:
        return f"{self.name}: Woof"
```

```java
abstract class Animal {
    protected final String name;
    Animal(String name) { this.name = name; }
    abstract String speak();
}

class Dog extends Animal {
    Dog(String name) {
        if (name.isBlank()) throw new IllegalArgumentException("name");
        super(name);   // code before super() is new in Java 25 (JEP 513)
    }
    String speak() { return name + ": Woof"; }
}
```

### Protocols vs interfaces

Python's `Protocol` matches any class with the right methods (duck typing, checked by type checkers). A Java class must declare `implements`:

```python
from typing import Protocol

class Speaker(Protocol):
    def speak(self) -> str: ...

class Robot:                   # never mentions Speaker, still qualifies
    def speak(self) -> str:
        return "Beep"
```

```java
interface Speaker { String speak(); }

class Robot implements Speaker {   // must opt in by name
    public String speak() { return "Beep"; }
}
```

| Feature | Python | Java |
| --- | --- | --- |
| Inheritance | Multiple | Single class, many interfaces |
| Privacy | `_name` convention, `__name` mangling | `private`, `protected`, package-private, `public` |
| Getters | `@property` | Methods (records generate `x()` accessors) |
| Abstract types | `abc.ABC`, `Protocol` | `abstract class`, `interface`, `sealed` |
| Explicit self | `self` parameter in every method | Implicit `this` |
| Add attributes later | Yes, at run time | No, fields fixed at compile time |

## Collections: comprehensions vs streams

Python builds collections with literals and comprehensions; Java uses factory methods and the Stream API, which is more verbose but chains the same filter, map and group steps.

```python
from collections import Counter

nums = [1, 2, 3, 4, 5, 6]
evens_sq = [n * n for n in nums if n % 2 == 0]       # [4, 16, 36]
nums[0], nums[-1], nums[1:3]                         # 1, 6, [2, 3]

ages = {"ada": 36, "linus": 28}
ages["grace"] = 45
ages.get("bob", 0)                                   # 0
{k: v for k, v in ages.items() if v > 30}            # {'ada': 36, 'grace': 45}

words = "the cat and the hat and the bat".split()
Counter(words).most_common(2)                        # [('the', 3), ('and', 2)]

x, y = (3, 4)                                        # tuple unpacking
```

```java
var nums = List.of(1, 2, 3, 4, 5, 6);                // immutable
var evensSq = nums.stream()
    .filter(n -> n % 2 == 0).map(n -> n * n).toList(); // [4, 16, 36]
nums.getFirst(); nums.getLast(); nums.subList(1, 3);  // 1, 6, [2, 3]

var ages = new HashMap<String, Integer>(Map.of("ada", 36, "linus", 28));
ages.put("grace", 45);
ages.getOrDefault("bob", 0);                         // 0

var words = "the cat and the hat and the bat".split(" ");
var counts = Arrays.stream(words)
    .collect(Collectors.groupingBy(w -> w, Collectors.counting()));
var top2 = counts.entrySet().stream()
    .sorted(Map.Entry.<String, Long>comparingByValue().reversed())
    .limit(2).toList();                              // [the=3, and=2]

record Pair(int x, int y) {}
if (new Pair(3, 4) instanceof Pair(int x, int y)) { ... }   // record unpacking
```

| Python | Java | Note |
| --- | --- | --- |
| `list` | `ArrayList` / `List.of(...)` | `List.of` is immutable: `add` throws `UnsupportedOperationException` |
| `dict` | `HashMap` / `LinkedHashMap` | Python dicts keep insertion order; `HashMap` does not (printed `{grace=45, ada=36}` above) |
| `set` | `HashSet` / `TreeSet` | `TreeSet` keeps items sorted |
| `tuple` | Record | No anonymous tuples in Java |
| `collections.deque` | `ArrayDeque` |  |
| Slicing `xs[1:3]`, `xs[-1]` | `subList(1, 3)`, `getLast()` | No negative indexes in Java |
| Holds any object | Generic type, e.g. `List<Integer>` | Primitives are boxed (`int` → `Integer`); generics are erased at run time |

## Strings and templates

Python has inline interpolation (f-strings) and, new in 3.14, template strings (t-strings) that let code process each interpolated value safely. Java has no interpolation syntax: its String Templates preview (Java 21 and 22) was withdrawn, so you use `formatted`, `+` or `StringBuilder`.

### Formatting

```python
name, age = "Ada", 36
f"{name} is {age} years old, {age / 7:.1f} dog years"
f"{name=}, {age=}"            # name='Ada', age=36  (handy for debugging)
```

```java
String name = "Ada"; int age = 36;
"%s is %d years old, %.1f dog years".formatted(name, age, age / 7.0);
name + " is " + age;           // concatenation
```

### Template strings (Python 3.14, PEP 750)

A `t"..."` literal produces a `Template` object instead of a string, so a library can escape or parameterize each value:

```python
from string.templatelib import Template, Interpolation

def to_sql(t: Template) -> tuple[str, list]:
    sql, params = [], []
    for part in t:
        if isinstance(part, Interpolation):
            sql.append("?")
            params.append(part.value)
        else:
            sql.append(part)
    return "".join(sql), params

user = "x'; DROP TABLE users; --"
to_sql(t"SELECT * FROM users WHERE name = {user}")
# ('SELECT * FROM users WHERE name = ?', ["x'; DROP TABLE users; --"])
```

The Java equivalent is an API, not syntax: `PreparedStatement` with `?` placeholders.

### Multi-line strings

```python
import textwrap
doc = textwrap.dedent("""
    {
      "name": "Ada"
    }""")                       # triple quotes keep indentation; dedent strips it
```

```java
String json = """
    {
      "name": "%s"
    }""".formatted(name);       // text blocks strip common indentation automatically
```

### Equality trap

| Check | Python | Java |
| --- | --- | --- |
| Same content | `a == b` | `a.equals(b)` |
| Same object | `a is b` | `a == b` |
| Result for a built string vs literal `"hello"` | `==` → `True` | `==` → `false`, `equals` → `true` |

Both languages have immutable strings; build long strings with `"".join(parts)` in Python and `StringBuilder` in Java.

## Error handling

The structure is the same (try, catch, finally, automatic cleanup), but Java has checked exceptions that the compiler forces you to handle or declare; Python has none.

```python
def parse_port(s: str) -> int:
    try:
        port = int(s)
    except ValueError as e:
        raise ValueError(f"bad port: {s!r}") from e      # chain the cause
    if not 0 < port < 65536:
        raise ValueError(f"out of range: {port}")
    return port

try:
    parse_port(s)
except ValueError, TypeError:      # 3.14: parentheses optional without 'as' (PEP 758)
    print("rejected")

with open("config.txt") as f:      # closed automatically
    first = f.readline()
```

```java
int parsePort(String s) {
    int port;
    try {
        port = Integer.parseInt(s);
    } catch (NumberFormatException e) {
        throw new IllegalArgumentException("bad port: " + s, e);   // chain the cause
    }
    if (port <= 0 || port >= 65536) throw new IllegalArgumentException("out of range: " + port);
    return port;
}

try {
    parsePort(s);
} catch (IllegalArgumentException | NullPointerException e) {    // multi-catch
    IO.println("rejected");
}

String firstLine(Path p) throws IOException {      // checked: must declare or catch
    try (var reader = Files.newBufferedReader(p)) { // closed automatically
        return reader.readLine();
    }
}
```

Remove `throws IOException` and Java will not compile: "unreported exception IOException; must be caught or declared to be thrown".

| Feature | Python | Java |
| --- | --- | --- |
| Checked exceptions | No | Yes (`IOException`, `InterruptedException`, ...) |
| Catch several types | `except A, B:` (3.14) or `except (A, B) as e:` | `catch (A \| B e)` |
| Cleanup | `with` + context managers | try-with-resources + `AutoCloseable` |
| Exception chaining | `raise X from e` | `new X(msg, e)` |
| Several errors at once | `ExceptionGroup` + `except*` | Suppressed exceptions only |
| `return` inside `finally` | `SyntaxWarning` since 3.14 (PEP 765) | Allowed, compiler warning with `-Xlint` |
| Success-only block | `try ... else:` | No equivalent |

## Concurrency

Java threads have always run in parallel, and virtual threads make blocking code cheap at scale. Standard Python threads share one GIL, so CPU work needs processes, sub-interpreters, or the free-threaded build that 3.14 now officially supports.

### CPU-bound work

```python
from concurrent.futures import (ThreadPoolExecutor, ProcessPoolExecutor,
                                InterpreterPoolExecutor)   # last one new in 3.14

def count_primes(limit: int) -> int:
    count = 0
    for n in range(2, limit):
        if all(n % d for d in range(2, int(n ** 0.5) + 1)):
            count += 1
    return count

with ProcessPoolExecutor(max_workers=4) as ex:    # or Thread/InterpreterPoolExecutor
    results = list(ex.map(count_primes, [200_000] * 4))
```

```java
int countPrimes(int limit) {
    int count = 0;
    for (int n = 2; n < limit; n++) {
        boolean prime = true;
        for (int d = 2; d * d <= n; d++) if (n % d == 0) { prime = false; break; }
        if (prime) count++;
    }
    return count;
}

try (var ex = Executors.newFixedThreadPool(4)) {
    var futures = new ArrayList<Future<Integer>>();
    for (int i = 0; i < 4; i++) futures.add(ex.submit(() -> countPrimes(200_000)));
    for (var f : futures) f.get();
}
```

Four runs of `count_primes(200_000)` on the 2-core test machine:

| Runtime and strategy | Time |
| --- | --- |
| Python 3.14, sequential | 2.07 s |
| Python 3.14, 4 threads (GIL) | 2.03 s, no speedup |
| Python 3.14, 4 processes | 1.14 s |
| Python 3.14, 4 sub-interpreters | 1.09 s |
| Python 3.14t (free-threaded), 4 threads | 1.17 s |
| Java 25, sequential | 0.13 s |
| Java 25, 4 threads | 0.07 s |

The free-threaded build ran the sequential case about 9% slower (2.26 s), the usual single-thread cost of removing the GIL. Java's JIT makes the same loop roughly 16 times faster here.

### I/O-bound work: 10,000 one-second waits

```python
import asyncio

async def fetch(i: int) -> int:
    await asyncio.sleep(1)          # stands in for a network call
    return i

async def main() -> None:
    results = await asyncio.gather(*(fetch(i) for i in range(10_000)))

asyncio.run(main())                 # 1.16 s
```

```java
int fetch(int i) throws InterruptedException {
    Thread.sleep(1000);             // plain blocking code
    return i;
}

try (var ex = Executors.newVirtualThreadPerTaskExecutor()) {
    var futures = IntStream.range(0, 10_000)
        .mapToObj(i -> ex.submit(() -> fetch(i)))
        .toList();
    for (var f : futures) f.get();  // 1.19 s
}
```

Both finish in about one second. Python needs `async`/`await` throughout the call chain; Java keeps ordinary blocking code and lets the JVM park virtual threads.

### Per-request context

Java 25 finalizes Scoped Values (JEP 506), an immutable, bounded alternative to `ThreadLocal`. Python's closest match is `contextvars`:

```python
from contextvars import ContextVar
user: ContextVar[str] = ContextVar("user")

token = user.set("ada")
try:
    handle()                        # user.get() == "ada"
finally:
    user.reset(token)
```

```java
static final ScopedValue<String> USER = ScopedValue.newInstance();

ScopedValue.where(USER, "ada").run(this::handle);   // USER.get() == "ada" inside only
```

| Tool | Python 3.14 | Java 25 |
| --- | --- | --- |
| Parallel CPU work | Processes, `InterpreterPoolExecutor`, or threads on `python3.14t` | Platform threads, parallel streams, `ForkJoinPool` |
| Many blocking I/O tasks | `asyncio` | Virtual threads |
| Task groups | `asyncio.TaskGroup` | `StructuredTaskScope` (fifth preview) |
| Context | `contextvars` | `ScopedValue`, `ThreadLocal` |

## Quick reference

| Task | Python 3.14 | Java 25 |
| --- | --- | --- |
| Print | `print(x)` | `IO.println(x)` |
| Comment | `# text` | `// text`, `/* text */` |
| Variable | `x = 5` | `int x = 5;` or `var x = 5;` |
| Constant | `MAX = 5` (convention) | `final int MAX = 5;` |
| Boolean values | `True`, `False` | `true`, `false` |
| Logic | `and`, `or`, `not` | `&&`, `\|\|`, `!` |
| Ternary | `a if cond else b` | `cond ? a : b` |
| No value | `None` | `null` |
| Length | `len(xs)` | `xs.size()`, `arr.length`, `s.length()` |
| Range loop | `for i in range(n):` | `for (int i = 0; i < n; i++)` |
| For-each | `for x in xs:` | `for (var x : xs)` |
| Function | `def f(x): ...` | `int f(int x) { ... }` |
| Lambda | `lambda x: x * 2` | `x -> x * 2` |
| Data class | `@dataclass class P: ...` | `record P(int x, int y) {}` |
| Inherit | `class B(A):` | `class B extends A` |
| Interface | `class S(Protocol):` | `interface S {}` |
| Type check | `isinstance(o, Dog)` | `o instanceof Dog d` |
| Interpolate | `f"{x}"` | `"%s".formatted(x)` |
| String equality | `a == b` | `a.equals(b)` |
| List | `[1, 2]` | `List.of(1, 2)` |
| Map | `{"a": 1}` | `Map.of("a", 1)` |
| Raise or throw | `raise ValueError("x")` | `throw new IllegalArgumentException("x");` |
| Catch | `except ValueError as e:` | `catch (IllegalArgumentException e)` |
| Cleanup | `with open(p) as f:` | `try (var r = Files.newBufferedReader(p))` |
| Run | `python app.py` | `java App.java` or `javac` + `java` |
