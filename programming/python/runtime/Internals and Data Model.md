# Python 3 Internals and Data Model

Dec 24, 2026

How CPython actually runs your code: names and objects, reference counting and the cycle collector, bytecode and the specializing interpreter, frames, scopes, attribute lookup, class creation, imports and memory, each backed by an experiment.

Outputs shown in comments are *measured* on CPython 3.15.3 (default GIL build, no JIT, macOS arm64), run with `python3 -I`. Addresses, sizes and counts are implementation details: use them to understand the mechanism, never in program logic.

## Contents

- [1. Mental model](#1-mental-model)
- [2. Names, objects, identity](#2-names-objects-identity)
- [3. Mutability and argument passing](#3-mutability-and-argument-passing)
- [4. Copying](#4-copying)
- [5. Everything is an object](#5-everything-is-an-object)
- [6. Reference counting](#6-reference-counting)
- [7. Cyclic garbage collector](#7-cyclic-garbage-collector)
- [8. Immortal objects and interning](#8-immortal-objects-and-interning)
- [9. Source → AST → bytecode](#9-source--ast--bytecode)
- [10. The eval loop and the specializing interpreter](#10-the-eval-loop-and-the-specializing-interpreter)
- [11. Frames and tracebacks](#11-frames-and-tracebacks)
- [12. Scopes and closures](#12-scopes-and-closures)
- [13. Attribute lookup and descriptors](#13-attribute-lookup-and-descriptors)
- [14. MRO and `super()`](#14-mro-and-super)
- [15. Class creation](#15-class-creation)
- [16. The import system](#16-the-import-system)
  - [3.15 `lazy import` (PEP 810)](#315-lazy-import-pep-810)
- [17. Memory allocator](#17-memory-allocator)
- [18. Interpreter startup](#18-interpreter-startup)
- [19. Cheat sheet](#19-cheat-sheet)

## 1. Mental model

| Fact | Consequence |
|---|---|
| A variable is a name bound to an object; objects have no names | assignment never copies, it binds another name |
| Every object has identity (`id`), type, value | `is` compares identity, `==` calls `__eq__` |
| Objects are freed when their refcount hits 0 | deterministic cleanup for acyclic data |
| Cycles need the cyclic GC | `__del__`/finalizers on cycles run "later" |
| Source → AST → code object (bytecode) → eval loop | `dis` shows what really executes |
| Hot bytecode is rewritten in place to specialized forms (PEP 659) | type-stable code is faster |
| Attribute access is a protocol (`__getattribute__`, descriptors, MRO) | methods, `property`, `__slots__` are all descriptors |
| Classes are objects created by calling a metaclass | `type(name, bases, ns)` is what `class` does |
| `import` = find spec → create module → put in `sys.modules` → exec | circular imports see half-initialized modules |

The GIL (who runs bytecode when) is covered in the "Python 3 GIL" guide; it's not repeated here.

## 2. Names, objects, identity

```python
order = {"id": 42, "items": ["sku-1"]}
alias = order                 # second name, same object
print(alias is order)         # True
alias["id"] = 43
print(order["id"])            # 43: one object, two names

order = {"id": 42, "items": ["sku-1"]}   # rebinding: `order` now points elsewhere
print(alias is order, alias == order)    # False False (alias still has id 43)
print(dict(alias) == alias, dict(alias) is alias)   # True False; id() is the address in CPython
```

Use `is` only for singletons (`None`, `True`, `False`, `...`, sentinels) and explicit identity checks. `x is "paid"` sometimes "works" because of caching (§8); the compiler emits `SyntaxWarning: "is" with 'str' literal. Did you mean "=="?`.

## 3. Mutability and argument passing

Python passes references to objects ("call by sharing"). Mutating the argument is visible to the caller; rebinding the parameter isn't.

```python
def add_tag(tags: list[str], tag: str) -> None:
    tags.append(tag)          # mutates the caller's list

def reset(tags: list[str]) -> None:
    tags = []                 # rebinds local name only

labels = ["urgent"]
add_tag(labels, "billing")
reset(labels)
print(labels)                 # ['urgent', 'billing']
```

`+=` dispatches to `__iadd__` when it exists (in-place for lists), else falls back to `__add__` (new object, so `n += 1` on an int parameter never affects the caller):

```python
row = [1, 2]
same = row
row += [3]                    # list.__iadd__: mutates in place
print(same)                   # [1, 2, 3]

point = (1, 2)
before = point
point += (3,)                 # tuple has no __iadd__: new tuple
print(before, point)          # (1, 2) (1, 2, 3)

cell = ([1],)
try:
    cell[0] += [2]            # list mutated, THEN tuple item assignment fails
except TypeError as e:
    print(e, cell)            # 'tuple' object does not support item assignment ([1, 2],)
```

Mutable default arguments are evaluated once at `def` time and live in `func.__defaults__` (see "Python 3 Common Pitfalls").

## 4. Copying

```python
import copy
from dataclasses import dataclass, field

cart = {"user": "ana", "items": [{"sku": "A1", "qty": 1}]}

shallow = copy.copy(cart)                 # new outer dict, shared inner objects
deep = copy.deepcopy(cart)                # recursive copy (memo handles cycles)
shallow["items"][0]["qty"] = 5
print(cart["items"][0]["qty"], deep["items"][0]["qty"])   # 5 1

@dataclass(frozen=True, slots=True)
class Invoice:
    number: str
    total: int
    lines: tuple[str, ...] = field(default=())

inv = Invoice("INV-1", 100)
paid = copy.replace(inv, total=0)         # 3.13+: calls __replace__ (dataclasses, namedtuples, datetime...)
print(paid, inv is not paid)              # Invoice(number='INV-1', total=0, lines=()) True
```

| Operation | Outer | Inner |
|---|---|---|
| `b = a` | shared | shared |
| `a.copy()`, `list(a)`, `a[:]`, `copy.copy(a)` | new | shared |
| `copy.deepcopy(a)` | new | new (recursively; immutables reused) |
| `copy.replace(obj, **changes)` | new | shared |

Customize with `__copy__`, `__deepcopy__(memo)`, `__replace__(**changes)`.

## 5. Everything is an object

```python
import sys

def handler() -> None: ...

print([type(obj).__name__ for obj in (42, "sku", handler, int, sys, type, None)])
# ['int', 'str', 'function', 'type', 'module', 'type', 'NoneType']
print(type(type) is type)                 # True: type is its own metaclass
print(type.__mro__)                       # (<class 'type'>, <class 'object'>)
print(isinstance(type, object), isinstance(object, type))   # True True
```

Object sizes (header + payload; `getsizeof` doesn't follow references):

```python
import sys

for value in (0, 2**30, 2**64, 1.0, None, "", "a" * 10, "é" * 10, "€" * 10, "😀" * 10, (), [], [1, 2, 3], {}, set()):
    print(f"{value!r:.24} {sys.getsizeof(value)}")
```

| *Measured* `sys.getsizeof` | bytes | note |
|---|---|---|
| `0`, `1` | 28 | 30-bit digits; `2**30` → 32, `2**64` → 36 |
| `1.0` | 24 | |
| `None` | 16 | bare header: refcount + type pointer |
| `""` | 41 | |
| 10 × `"a"` / `"é"` / `"€"` / `"😀"` | 51 / 67 / 78 / 100 | PEP 393: 1, 1, 2, 4 bytes per char, set by the widest char in the string |
| `()` / `[]` / `[1, 2, 3]` | 48 / 56 / 88 | list counts its pointer array, not the items |
| `{}` / `set()` | 64 / 216 | |

Instances store attributes in `__dict__` unless the class declares `__slots__`, which turns each slot into a descriptor on the class:

```python
import sys
import tracemalloc
from dataclasses import dataclass

class PointDict:
    def __init__(self, x: float, y: float) -> None:
        self.x, self.y = x, y

@dataclass(slots=True)
class PointSlots:
    x: float
    y: float

def kib_for(cls: type, n: int = 100_000) -> float:
    tracemalloc.start()
    keep = [cls(1.0, 2.0) for _ in range(n)]
    size, _ = tracemalloc.get_traced_memory()
    tracemalloc.stop()
    return size / 1024

print(type(PointSlots.__dict__["x"]).__name__)       # member_descriptor
print(hasattr(PointSlots(1, 2), "__dict__"))         # False
print(f"{kib_for(PointDict):.0f} vs {kib_for(PointSlots):.0f} KiB")
try:
    PointSlots(1, 2).z = 3
except AttributeError as e:
    print(e)      # 'PointSlots' object has no attribute 'z' and no __dict__ for setting new attributes
```

Slots also drop `__weakref__` unless you add it (`@dataclass(slots=True, weakref_slot=True)`). Memory tuning details are in "Python 3 Performance".

## 6. Reference counting

Each object has a counter. `INCREF` on every new reference, `DECREF` when one goes away; at zero the object is freed immediately.

```python
import sys

payload = [1, 2, 3]
print(sys.getrefcount(payload))   # 2: `payload` + getrefcount's argument
batch = [payload, payload]
print(sys.getrefcount(payload))   # 4
del batch                         # del removes a NAME; the list dies -> its refs go away
print(sys.getrefcount(payload))   # 2
```

`del x` unbinds a name. The object goes away only when no references remain. `__del__` and `weakref.finalize` show the timing:

```python
import weakref

class Connection:
    def __init__(self, dsn: str) -> None:
        self.dsn = dsn
    def __del__(self) -> None:
        print(f"__del__ {self.dsn}")

conn = Connection("pg://primary")
other = conn
del conn
print("still alive")              # printed first: `other` keeps it alive
del other                         # __del__ pg://primary  (refcount hit 0)

class Session:
    def __init__(self, user: str) -> None:
        self.user = user

s = Session("ana")
ref = weakref.ref(s)                                  # doesn't increase refcount
fin = weakref.finalize(s, print, "finalize: release", "ana")   # must not reference s itself
print(ref() is s, fin.alive)      # True True
del s                             # finalize: release ana
print(ref(), fin.alive)           # None False
```

| | `__del__` | `weakref.finalize` |
|---|---|---|
| Runs at interpreter exit | not guaranteed | yes (`atexit` by default) |
| Can resurrect the object | yes (footgun) | no, holds no reference to it |
| Call it early | no | `fin()` runs once, idempotent |
| Recommended | rarely | yes, or better: a context manager |

`weakref.WeakValueDictionary` / `WeakKeyDictionary` / `WeakSet` drop entries when the referent dies: registries and caches that must not keep objects alive.

## 7. Cyclic garbage collector

Refcounting can't free cycles. The `gc` module tracks container objects and periodically finds groups only reachable from each other.

```python
import gc

class Node:
    def __init__(self, name: str) -> None:
        self.name = name
        self.peer: Node | None = None
    def __del__(self) -> None:
        print(f"freed {self.name}")

gc.collect()
gc.disable()
a, b = Node("a"), Node("b")
a.peer, b.peer = b, a             # cycle
del a, b                          # refcounts stay at 1: nothing printed
print("collecting")
print(gc.collect())               # freed a / freed b / 2
gc.enable()
```

Current settings on this build:

```python
import gc

print(gc.get_threshold())         # (2000, 10, 10)
print(gc.get_count())             # (n, m, k): allocations / gen0 runs / gen1 runs since last collection
print(len(gc.get_stats()))        # 3 generations
print(gc.get_stats()[0].keys())   # dict_keys(['collections', 'collected', 'uncollectable', 'candidates', 'duration'])
print(gc.is_tracked(1), gc.is_tracked("sku"), gc.is_tracked([]))      # False False True
```

*Measured*: 3.15.3 reports three generations with threshold `(2000, 10, 10)`: gen 0 runs after 2000 net container allocations, gen 1 every 10 gen-0 runs, gen 2 every 10 gen-1 runs. Only containers (objects that can reference others) are tracked; ints and strings never are.

`gc.callbacks` gives GC pause metrics; 3.15's `info` already carries `duration`:

```python
import gc

def on_gc(phase: str, info: dict[str, int | float]) -> None:
    if phase == "stop" and info["collected"]:
        print(f"gen{info['generation']} collected={info['collected']} in {info['duration'] * 1e3:.2f} ms")

gc.callbacks.append(on_gc)
for _ in range(10_000):
    loop: list[object] = []
    loop.append(loop)             # self-cycle garbage
gc.callbacks.remove(on_gc)
# gen0 collected=2011 in 0.08 ms   (4 such lines: one gen-0 run per ~2000 new cycles)
```

| Tool | Use |
|---|---|
| `gc.collect(gen)` | force a collection, returns number of unreachable objects found |
| `gc.disable()` | batch jobs that make no cycles (refcounting still frees everything else) |
| `gc.set_threshold(...)` | fewer gen-0 runs for allocation-heavy code |
| `gc.freeze()` | move all current objects to a permanent generation: call before `os.fork()` in pre-fork servers so collections don't touch (and copy) shared pages |
| `gc.get_referrers(obj)` | who keeps this alive (slow, debugging only) |
| `gc.set_debug(gc.DEBUG_SAVEALL)` | keep garbage in `gc.garbage` for inspection |
| `gc.get_freeze_count()` | objects in the permanent generation (`gc.unfreeze()` returns them) |

## 8. Immortal objects and interning

PEP 683 (3.12+): some objects are immortal; their refcount is never written, so sharing them across threads or forked processes doesn't dirty their memory.

```python
import sys

print(sys.getrefcount(None))                  # 3221225472: immortal marker, not a real count
print(sys._is_immortal(None), sys._is_immortal(True))   # True True
print(sys._is_immortal(int("1024")), sys._is_immortal(int("1025")))  # True False
print(sys._is_immortal([]))                   # False
```

Small int cache: CPython preallocates ints. *Measured* range on 3.15.3: **-5..1024** (older docs and answers say -5..256).

```python
def cached(n: int) -> bool:
    return int(str(n)) is int(str(n))         # two separately computed ints

print(cached(-5), cached(-6), cached(256), cached(1024), cached(1025))
# True False True True False
```

String interning: identifiers, attribute names and short identifier-like literals are interned; runtime-built strings aren't. `sys.intern` makes dict lookups on repeated keys compare by pointer.

```python
import sys

field = "".join(["order", "_id"])
literal = "order_id"
print(field == literal, field is literal)        # True False
print(sys.intern(field) is literal)              # True
print(sys._is_immortal(literal), sys._is_immortal(field))   # False False (*measured*, run as a script): interned != immortal

# good use: repeated keys/values parsed from a large file share one object each
lines = ["eu-west-1,acme", "eu-west-1,globex"]
regions = [sys.intern(line.split(",")[0]) for line in lines]
print(regions[0] is regions[1])                  # True (without intern: False)
```

## 9. Source → AST → bytecode

```python
import ast

tree = ast.parse("total = price * qty")
print(ast.dump(tree))
# Module(body=[Assign(targets=[Name(id='total', ctx=Store())], value=BinOp(left=Name(id='price'), op=Mult(), right=Name(id='qty')))])
```

AST transforms are how linters and tools rewrite code. A guard that rejects anything but arithmetic before `eval` (allow-list, not a sandbox for hostile input; see "Python 3 Secure Coding"):

```python
import ast
import operator

OPS = {ast.Add: operator.add, ast.Sub: operator.sub, ast.Mult: operator.mul, ast.Div: operator.truediv}

def evaluate(expr: str, env: dict[str, float]) -> float:
    def walk(node: ast.AST) -> float:
        match node:
            case ast.Expression(body=body):
                return walk(body)
            case ast.Constant(value=int() | float() as v):
                return v
            case ast.Name(id=name) if name in env:
                return env[name]
            case ast.BinOp(left=l, op=op, right=r) if type(op) in OPS:
                return OPS[type(op)](walk(l), walk(r))
            case _:
                raise ValueError(f"not allowed: {ast.dump(node)}")
    return walk(ast.parse(expr, mode="eval"))

print(evaluate("price * qty * (1 - discount)", {"price": 10.0, "qty": 3, "discount": 0.1}))  # 27.0
try:
    evaluate("__import__('os')", {})
except ValueError as e:
    print(e)          # not allowed: Call(func=Name(id='__import__'), args=[Constant(value='os')])
```

`compile` produces a code object: bytecode plus the tables it indexes into.

```python
import dis

def line_total(price: float, qty: int) -> float:
    discount = 0.1
    return price * qty * (1 - discount)

code = line_total.__code__
print(code.co_varnames)       # ('price', 'qty', 'discount')
print(code.co_consts)         # (0.1,)   small ints use LOAD_SMALL_INT, no constant needed
print(code.co_argcount, code.co_stacksize, code.co_qualname)   # 2 3 line_total
dis.dis(line_total)           # listing in §10 (left column)
dis.dis(compile("total = price * qty", "<cart>", "exec"))   # LOAD_NAME price / LOAD_NAME qty / BINARY_OP 5 (*) / STORE_NAME total
```

Module-level code uses `LOAD_NAME`/`STORE_NAME` (dict lookups); function locals use `LOAD_FAST` (array index). That's why the same loop runs faster inside a function. `.pyc` files are these code objects serialized with `marshal`.

## 10. The eval loop and the specializing interpreter

The interpreter is a loop over instructions operating on a value stack in the current frame. Since 3.11 (PEP 659) it is *adaptive*: after a few executions an instruction is rewritten in place to a version specialized for the types it saw, guarded by a cheap check that falls back if types change.

```python
import dis

def line_total(price: float, qty: int) -> float:
    discount = 0.1
    return price * qty * (1 - discount)

for _ in range(1000):
    line_total(2.0, 3)            # warm up with float * int
dis.dis(line_total, adaptive=True)
# dis.dis(line_total)                      adaptive=True after warm-up
# RESUME          0                        RESUME_CHECK             0
# LOAD_CONST      0 (0.1)                  LOAD_CONST               0 (0.1)
# STORE_FAST      2 (discount)             STORE_FAST               2 (discount)
# LOAD_FAST_BORROW_LOAD_FAST_BORROW 1 (price, qty)   (same)
# BINARY_OP       5 (*)                    BINARY_OP_EXTEND         5 (*)   float * int
# LOAD_SMALL_INT  1                        LOAD_SMALL_INT           1
# LOAD_FAST_BORROW 2 (discount)            LOAD_FAST_BORROW         2 (discount)
# BINARY_OP      10 (-)                    BINARY_OP_EXTEND        10 (-)   int - float
# BINARY_OP       5 (*)                    BINARY_OP_MULTIPLY_FLOAT 5 (*)   float * float
# RETURN_VALUE                             RETURN_VALUE
```

Attribute access specializes by object layout:

```python
import dis
from dataclasses import dataclass

@dataclass
class Order:
    total: int

@dataclass(slots=True)
class SlimOrder:
    total: int

def get_total(o: Order) -> int:
    return o.total

def get_total_slim(o: SlimOrder) -> int:
    return o.total

for _ in range(1000):
    get_total(Order(1))
    get_total_slim(SlimOrder(1))
dis.dis(get_total, adaptive=True)        # LOAD_ATTR_INSTANCE_VALUE 0 (total)
dis.dis(get_total_slim, adaptive=True)   # LOAD_ATTR_SLOT 0 (total)
```

Takeaway: monomorphic code (same types at a given line) stays specialized. A call site that sees many unrelated types keeps deoptimizing. No JIT on this build (the experimental JIT is a build option layered on top of this specializing interpreter).

## 11. Frames and tracebacks

Each call gets a frame: code object, locals, value stack, instruction pointer, link to the caller.

```python
import sys

def current_request_id() -> str:
    frame = sys._getframe(1)              # caller's frame (CPython-specific; inspect.currentframe() is the portable spelling)
    return f"{frame.f_code.co_name}:{frame.f_lineno} rid={frame.f_locals['request_id']}"

def handle() -> str:
    request_id = "r-42"
    return current_request_id()

print(handle())                            # handle:9 rid=r-42
```

PEP 667 (3.13): `frame.f_locals` on a function frame is a write-through `FrameLocalsProxy`; `locals()` returns a fresh snapshot.

```python
import sys

def demo() -> tuple[int, int, str]:
    retries = 1
    snapshot = locals()
    snapshot["retries"] = 5                       # no effect on the real variable
    proxy = sys._getframe().f_locals
    proxy["retries"] = 99                         # writes through (debuggers rely on this)
    return retries, snapshot["retries"], type(proxy).__name__

print(demo())                                     # (99, 5, 'FrameLocalsProxy')
```

Tracebacks are linked lists of frames; holding one keeps every frame's locals alive:

```python
import traceback

def parse_amount(raw: str) -> int:
    return int(raw)

def import_row(row: dict[str, str]) -> int:
    return parse_amount(row["amount"])

try:
    import_row({"amount": "12,50"})
except ValueError as exc:
    tb = exc.__traceback__
    while tb.tb_next:                             # walk to the innermost frame
        tb = tb.tb_next
    print(tb.tb_frame.f_code.co_name, tb.tb_frame.f_locals)   # parse_amount {'raw': '12,50'}
    print([f.name for f in traceback.extract_tb(exc.__traceback__)])   # ['<module>', 'import_row', 'parse_amount']
```

That's why `except ... as exc` deletes `exc` at the end of the block: `exc → traceback → frame → exc` is a cycle.

## 12. Scopes and closures

LEGB: Local → Enclosing → Global → Builtins. The compiler decides the scope of each name at compile time; any assignment in a function makes the name local for the whole function.

```python
rate = 0.2

def apply_tax(amount: float) -> float:
    if amount > 1000:
        rate = 0.25                       # makes `rate` local in the whole function
    return amount * (1 + rate)            # global rate is never consulted

try:
    apply_tax(100)
except UnboundLocalError as e:
    print(e)    # cannot access local variable 'rate' where it is not associated with a value
```

Closures capture variables (cells), not values:

```python
def make_rate_limiter(limit: int):
    used = 0
    def allow() -> bool:
        nonlocal used                     # rebinding an enclosing name needs nonlocal
        used += 1
        return used <= limit
    return allow

allow = make_rate_limiter(2)
print([allow() for _ in range(3)])        # [True, True, False]
print(allow.__code__.co_freevars)         # ('limit', 'used'): same names as co_cellvars of the outer function
print({name: cell.cell_contents for name, cell in zip(allow.__code__.co_freevars, allow.__closure__)})
# {'limit': 2, 'used': 3}
```

Late binding: the cell is read when the closure runs.

```python
handlers = [lambda: f"worker-{i}" for i in range(3)]
print([h() for h in handlers])            # ['worker-2', 'worker-2', 'worker-2']

handlers = [lambda i=i: f"worker-{i}" for i in range(3)]   # bind now via default
print([h() for h in handlers])            # ['worker-0', 'worker-1', 'worker-2']
```

Comprehensions have their own scope, but since PEP 709 (3.12) they are inlined into the enclosing function (no hidden function call); the loop variable is saved and restored:

```python
import dis

def doubled(xs: list[int]) -> list[int]:
    return [x * 2 for x in xs]

ops = {i.opname for i in dis.get_instructions(doubled)}
print("LOAD_FAST_AND_CLEAR" in ops, "MAKE_FUNCTION" in ops)   # True False

x = "outer"
squares = [x * x for x in range(3)]
print(x)                                  # outer: no leak

batches = [[1, 2], [3]]
print([*batch for batch in batches])      # [1, 2, 3]  (3.15 comprehension unpacking)
```

## 13. Attribute lookup and descriptors

`obj.attr` calls `type(obj).__getattribute__(obj, "attr")`. For normal objects (`object.__getattribute__`):

1. Find `attr` on the type via the MRO. If it's a **data descriptor** (defines `__set__` or `__delete__`), call its `__get__`. Done.
2. Else look in `obj.__dict__`. Found → return it.
3. Else if the class attribute is a **non-data descriptor** (only `__get__`), call `__get__`; plain class attribute → return it.
4. Else `AttributeError` → `type(obj).__getattr__(obj, "attr")` if defined.

```python
from functools import cached_property

class Positive:                                   # data descriptor
    def __set_name__(self, owner: type, name: str) -> None:
        self.private = f"_{name}"
    def __get__(self, obj: object | None, owner: type) -> object:
        return self if obj is None else getattr(obj, self.private)
    def __set__(self, obj: object, value: int) -> None:
        if value <= 0:
            raise ValueError(f"{self.private[1:]} must be > 0")
        setattr(obj, self.private, value)

class LineItem:
    qty = Positive()
    def __init__(self, sku: str, qty: int, price: int) -> None:
        self.sku, self.qty, self.price = sku, qty, price
    @cached_property                              # non-data descriptor
    def total(self) -> int:
        print("computing")
        return self.qty * self.price

item = LineItem("A1", 2, 50)
item.__dict__["qty"] = -1                         # instance dict can't shadow a data descriptor
print(item.qty)                                   # 2
print(item.total, item.total)                     # computing / 100 100  (2nd read hits __dict__)
print(item.__dict__)                              # {'sku': 'A1', '_qty': 2, 'price': 50, 'qty': -1, 'total': 100}
try:
    item.qty = 0
except ValueError as e:
    print(e)                                      # qty must be > 0
```

Methods are functions, and functions are non-data descriptors. `__get__` produces a bound method:

```python
class Invoice:
    def __init__(self, total: int) -> None:
        self.total = total
    def with_vat(self, rate: float = 0.2) -> float:
        return self.total * (1 + rate)

inv = Invoice(100)
bound = Invoice.__dict__["with_vat"].__get__(inv, Invoice)   # what inv.with_vat does
print(bound(), bound.__self__ is inv, bound.__func__ is Invoice.with_vat)   # 120.0 True True
print(inv.with_vat == inv.with_vat, inv.with_vat is inv.with_vat)          # True False: new object per access
print(type(Invoice.__dict__["with_vat"]).__name__)        # function
```

`staticmethod`, `classmethod` and `property` are descriptors too. `__getattribute__` intercepts every lookup (easy to recurse; call `super().__getattribute__`); `__getattr__` only runs on misses:

```python
class Settings:
    def __init__(self, values: dict[str, str]) -> None:
        self._values = values
    def __getattr__(self, name: str) -> str:      # only for missing attributes
        try:
            return self._values[name.upper()]
        except KeyError:
            raise AttributeError(name) from None

cfg = Settings({"DATABASE_URL": "postgres://db", "REGION": "eu-west-1"})
print(cfg.database_url, cfg.region)               # postgres://db eu-west-1
print(hasattr(cfg, "missing"))                    # False: AttributeError keeps hasattr/getattr defaults working
```

## 14. MRO and `super()`

The MRO is the C3 linearization: children before parents, left-to-right base order kept, each class once. `super()` means "next class in the MRO of `type(self)`", not "my parent".

```python
class Handler:
    def handle(self, req: dict) -> list[str]:
        return ["handler"]

class Auth(Handler):
    def handle(self, req: dict) -> list[str]:
        return ["auth", *super().handle(req)]

class Metrics(Handler):
    def handle(self, req: dict) -> list[str]:
        return ["metrics", *super().handle(req)]

class Endpoint(Auth, Metrics):
    def handle(self, req: dict) -> list[str]:
        return ["endpoint", *super().handle(req)]

print([c.__name__ for c in Endpoint.__mro__])  # ['Endpoint', 'Auth', 'Metrics', 'Handler', 'object']
print(Endpoint().handle({}))                    # ['endpoint', 'auth', 'metrics', 'handler']: Auth's super() is Metrics

try:
    class Broken(Handler, Auth): ...           # base before its subclass: no consistent order
except TypeError as e:
    print(e)    # Cannot create a consistent method resolution order (MRO) for bases Handler, Auth
```

Zero-arg `super()` works through the hidden `__class__` cell the compiler creates for methods that use `super` or `__class__`.

## 15. Class creation

A `class` statement runs the body as code in a fresh namespace, then calls the metaclass: `type(name, bases, namespace)`.

```python
def describe(self) -> str:
    return f"{type(self).__name__}({self.code})"

Currency = type("Currency", (), {"code": "EUR", "describe": describe, "__slots__": ()})
print(Currency().describe(), type(Currency))     # Currency(EUR) <class 'type'>
```

Full hook order, observed:

```python
class Meta(type):
    @classmethod
    def __prepare__(mcls, name, bases, **kw):
        print("1 __prepare__", name, kw)
        return {}
    def __new__(mcls, name, bases, ns, **kw):
        print("3 Meta.__new__", name)
        return super().__new__(mcls, name, bases, ns, **kw)   # forwards kw to __init_subclass__
    def __init__(cls, name, bases, ns, **kw):
        print("6 Meta.__init__", name)
        super().__init__(name, bases, ns, **kw)
    def __call__(cls, *args, **kwargs):
        print("7 Meta.__call__")
        return super().__call__(*args, **kwargs)

class Column:
    def __set_name__(self, owner: type, name: str) -> None:
        print("4 __set_name__", owner.__name__, name)

class Model(metaclass=Meta):
    def __init_subclass__(cls, table: str = "", **kw) -> None:
        super().__init_subclass__(**kw)
        print("5 __init_subclass__", cls.__name__, table)
        cls.table = table

print("--- define")
class Customer(Model, table="customers"):
    print("2 body runs")
    email = Column()
    def __init__(self) -> None:
        print("8 __init__")

print("--- instantiate")
Customer()
# --- define
# 1 __prepare__ Customer {'table': 'customers'}   class keywords reach every hook
# 2 body runs
# 3 Meta.__new__ Customer
# 4 __set_name__ Customer email                    both run inside type.__new__
# 5 __init_subclass__ Customer customers
# 6 Meta.__init__ Customer
# --- instantiate
# 7 Meta.__call__                                  type.__call__ -> cls.__new__ -> cls.__init__
# 8 __init__
```

`__init_subclass__` + `__set_name__` cover most metaclass use cases (registries, field collection; see "Python 3 Idioms and Design Patterns"). Remaining reasons for a metaclass: `__prepare__`, customizing `__call__`, or class-level operators.

## 16. The import system

`import billing`:

1. Check `sys.modules["billing"]`. Present → bind and stop.
2. Ask each finder in `sys.meta_path` for a spec (`BuiltinImporter`, `FrozenImporter`, `PathFinder` searching `sys.path`).
3. Create the module, **insert into `sys.modules`**, then execute its code (from `__pycache__/*.pyc` if fresh).
4. Bind the name.

```python
import importlib.util
import sys

print([f.__name__ for f in sys.meta_path])   # ['BuiltinImporter', 'FrozenImporter', 'PathFinder']
spec = importlib.util.find_spec("json")
print(type(spec.loader).__name__, spec.origin.endswith("json/__init__.py"))   # SourceFileLoader True
print(spec.cached.endswith("__init__.cpython-315.pyc"))                     # True
print(importlib.util.find_spec("sys").origin, importlib.util.find_spec("os").origin)   # built-in frozen
print(importlib.util.find_spec("no_such_pkg"))                               # None
print(importlib.util.cache_from_source("/srv/app/billing.py"))  # /srv/app/__pycache__/billing.cpython-315.pyc
```

`.pyc` validity is checked against source mtime+size by default; `python -m compileall --invalidation-mode checked-hash` (the default when `SOURCE_DATE_EPOCH` is set) gives reproducible builds. `python -X importtime app.py` prints a per-module tree to stderr (self µs | cumulative µs | name):

```text
$ python3 -I -X importtime -c "import json"
import time:       289 |       3399 |     re
import time:       305 |       4499 |   json.decoder
import time:       247 |       4969 | json
```

Circular imports: the module object exists in `sys.modules` before its body finishes, so the second import gets a half-initialized module.

```python
import subprocess
import sys
import tempfile
from pathlib import Path

with tempfile.TemporaryDirectory() as tmp:
    pkg = Path(tmp) / "shop"
    pkg.mkdir()
    (pkg / "__init__.py").write_text("")
    (pkg / "orders.py").write_text("from shop.customers import Customer\nclass Order: ...\n")
    (pkg / "customers.py").write_text("from shop.orders import Order\nclass Customer: ...\n")
    result = subprocess.run([sys.executable, "-c", "import shop.orders"], cwd=tmp, capture_output=True, text=True)
    print(result.stderr.strip().splitlines()[-1])
# ImportError: cannot import name 'Order' from partially initialized module 'shop.orders'
#   (most likely due to a circular import) (/.../shop/orders.py)
```

`shop.orders` is in `sys.modules` but stopped at line 1, so `Order` doesn't exist yet. Fixes: move shared types into a third module, import the module (`from shop import orders`, use `orders.Order` at call time), or `lazy from shop.orders import Order`.

### 3.15 `lazy import` (PEP 810)

`lazy import X` / `lazy from X import y` binds a proxy at module level; the import runs on first use of the name, and the proxy in the module's globals is replaced by the real object. Only allowed at module scope.

```python
import sys
import types

lazy import tomllib
lazy from decimal import Decimal

print("tomllib" in sys.modules)                              # False: not imported yet
print(type(globals()["tomllib"]).__name__)                    # lazy_import
print(isinstance(globals()["Decimal"], types.LazyImportType)) # True

print(Decimal("19.99") * 2)                                   # 39.98  (first use triggers import)
print(type(globals()["Decimal"]).__name__)                    # type: proxy replaced in globals
print(sys.get_lazy_imports())                                 # normal
```

```text
lazy import missing_mod      -> no error at this line
missing_mod.x                -> ModuleNotFoundError: No module named 'missing_mod'  (raised at first use)
def f(): lazy import json    -> SyntaxError: lazy import not allowed inside functions
class C: lazy import json    -> SyntaxError: lazy import not allowed inside classes
python3 -X lazy_imports=all  -> sys.get_lazy_imports() == 'all': eligible module-level imports become lazy
```

Startup-time usage (what to make lazy, measuring) is in "Python 3 Performance".

## 17. Memory allocator

Objects ≤ 512 bytes come from pymalloc: 1 MiB **arenas** split into 16 KiB **pools**, each pool serving one size class (multiples of 16 bytes). Larger requests go to the system `malloc`.

```python
import sys

sys._debugmallocstats()           # writes to stderr
```

```text
Small block threshold = 512, in 32 size classes.
class   size   num pools   blocks in use  avail blocks
    0     16           1              26           995
    3     64          24            6056            64
...
2 arenas * 1048576 bytes/arena     =            2,097,152
22 unused pools * 16384 bytes      =              360,448
```

Consequences:

- Freed small objects return to their pool, not to the OS. An arena is released only when *all* its pools are empty, so RSS often stays high after a peak (fragmentation).
- Many types keep free lists (floats, tuples, lists, dicts) for faster reuse.
- `PYTHONMALLOC=malloc` bypasses pymalloc (for Valgrind/ASan); `PYTHONMALLOC=debug` adds guard bytes and use-after-free checks; `-X dev` enables the debug hooks.
- `tracemalloc` attributes allocations to source lines ("Python 3 Performance").

## 18. Interpreter startup

```python
import subprocess
import sys

def run(*flags: str) -> str:
    code = "import sys; print(len(sys.modules), sys.flags.isolated, sys.flags.no_site, 'site' in sys.modules)"
    return subprocess.run([sys.executable, *flags, "-c", code], capture_output=True, text=True).stdout.strip()

print(run("-I"))         # 34 1 0 True
print(run("-I", "-S"))   # 21 1 1 False: no site, no site-packages on sys.path
```

| Startup step | Control |
|---|---|
| Init runtime, builtins, `sys` | |
| Core modules (`os`, `codecs`, ...) from **frozen** bytecode in the binary: `os.__spec__.loader` is `FrozenImporter` | `-X frozen_modules=off` loads `.py` files instead (when patching stdlib) |
| Compute `sys.path`; script dir (or cwd) goes first | `-P` or `-I` drops it (no shadowing by a local `json.py`) |
| `import site`: site-packages, `.pth` files, `sitecustomize`/`usercustomize` | `-S` skips; `-s` skips user site |
| Read `PYTHON*` env vars | `-E` ignores them |
| Run `__main__` (`-m pkg` → `pkg/__main__.py` via `runpy`) | |

`-I` = `-E -P -s` (checked: `sys.flags.ignore_environment`, `safe_path`, `no_user_site` all set): use it for scripts in CI and cron. UTF-8 mode is on by default in 3.15 (`sys.flags.utf8_mode == 1`); `-X dev` adds extra warnings, asyncio debug and malloc debug hooks.

## 19. Cheat sheet

```text
OBJECTS
a is b                    identity; only for None/True/False/sentinels
copy.copy / deepcopy      shallow / recursive; copy.replace(obj, **kw) (3.13+)
call by sharing           mutate arg -> caller sees it; rebind param -> caller doesn't
sys.getsizeof(x)          shallow size; __slots__ = no __dict__, less memory

LIFETIME
sys.getrefcount(x)        +1 for the argument; 3221225472 = immortal
del name                  unbinds; object dies at refcount 0
weakref.ref / finalize    non-owning refs / reliable cleanup callback
gc.collect() / freeze()   frees cycles / park objects before fork; threshold (2000, 10, 10)
small ints -5..1024       cached on 3.15; sys.intern for repeated strings

EXECUTION
ast.parse / dis.dis       source -> tree -> bytecode; dis(f, adaptive=True) after warm-up
f.__code__.co_*           consts, varnames, freevars, cellvars
sys._getframe(n).f_locals write-through proxy; locals() = snapshot (3.13+)
scopes                    LEGB fixed at compile time; nonlocal/global to rebind; lambda i=i: ...

ATTRIBUTES & CLASSES
data descriptor > instance __dict__ > non-data descriptor / class attr > __getattr__
functions are descriptors -> bound methods; super() = next in type(self).__mro__
__prepare__ -> body -> Meta.__new__ (__set_name__, __init_subclass__) -> Meta.__init__
instance: Meta.__call__ -> __new__ -> __init__

IMPORTS, STARTUP, MEMORY
sys.modules -> meta_path finders -> spec -> module in sys.modules -> exec
importlib.util.find_spec(name) / python -X importtime
lazy import x             module-level only (3.15); import on first use
python -I                 isolated: -E -P -s; -X frozen_modules=off loads stdlib .py
pymalloc                  <=512 B, 16 KiB pools, 1 MiB arenas; PYTHONMALLOC=debug|malloc
```
