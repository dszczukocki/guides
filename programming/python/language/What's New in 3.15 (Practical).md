# Python 3.15 What's New (Practical)

Dec 24, 2026

What changed in 3.15 that a working developer will notice: new syntax, new builtins, typing additions, UTF-8 by default, the new profiler, removed APIs, with before/after code and a migration checklist for code coming from 3.12–3.14. Each section is short and links to the guide that covers the topic in depth.

Everything marked *verified* was run on CPython 3.15.3 (default GIL build, no JIT, Homebrew, macOS arm64). "From memory" marks background on 3.13/3.14 that I did not re-derive from release notes. Where a feature exists on 3.15.3 but I can't be sure it wasn't already in 3.14, the text says so.

## Contents

- [1. What am I running?](#1-what-am-i-running)
- [2. Explicit lazy imports (PEP 810)](#2-explicit-lazy-imports-pep-810)
- [3. Unpacking in comprehensions (PEP 798)](#3-unpacking-in-comprehensions-pep-798)
- [4. Built-in `frozendict` (PEP 814)](#4-built-in-frozendict-pep-814)
- [5. Built-in `sentinel`](#5-built-in-sentinel)
- [6. Typing additions](#6-typing-additions)
  - [`TypedDict(closed=True)` / `extra_items=` (PEP 728)](#typeddictclosedtrue--extra_items-pep-728)
  - [`TypeForm` (PEP 747)](#typeform-pep-747)
  - [`typing.disjoint_base`](#typingdisjoint_base)
- [7. Concurrency helpers](#7-concurrency-helpers)
  - [Thread-safe iterators in `threading`](#thread-safe-iterators-in-threading)
  - [`TaskGroup.cancel()`](#taskgroupcancel)
  - [`bytearray.take_bytes(n=None)`](#bytearraytake_bytesnnone)
- [8. UTF-8 mode on by default (PEP 686)](#8-utf-8-mode-on-by-default-pep-686)
- [9. Profiling and timing tools](#9-profiling-and-timing-tools)
  - [`profiling` package (PEP 799)](#profiling-package-pep-799)
  - [Smaller tool changes (*verified*)](#smaller-tool-changes-verified)
- [10. Smaller stdlib additions](#10-smaller-stdlib-additions)
- [11. Error messages and warnings](#11-error-messages-and-warnings)
- [12. Changed defaults](#12-changed-defaults)
- [13. Removed and deprecated](#13-removed-and-deprecated)
- [14. Already new in 3.13/3.14, still relevant](#14-already-new-in-313314-still-relevant)
- [15. Migration checklist (`requires-python = ">=3.15"`)](#15-migration-checklist-requires-python--315)
- [16. Cheat sheet](#16-cheat-sheet)

## 1. What am I running?

```python
import sys
import sysconfig

print(sys.version_info[:3])                       # (3, 15, 3)
print(sys.abi_info)                               # namespace(pointer_bits=64, free_threaded=False, debug=False, byteorder='little')
print(sys._is_gil_enabled())                      # True on the default build
print(bool(sysconfig.get_config_var("Py_GIL_DISABLED")))  # False: not a 3.15t build
print(sys._jit.is_available(), sys._jit.is_enabled())     # False False: JIT not compiled in
print(sys.flags.utf8_mode)                        # 1: UTF-8 mode is the default now (§8)
print(sys.get_lazy_imports())                     # 'normal' (§2)
```

`sys.abi_info` is new: one call instead of combining `sys.maxsize`, `sysconfig` and `sys.byteorder`. Use it in bug-report helpers and wheel-selection logic.

## 2. Explicit lazy imports (PEP 810)

The `lazy` soft keyword defers the actual import until the name is first used. It is the clean replacement for "import inside the function" hacks used to keep CLI startup fast.

```python
# Before (3.14): import inside functions to keep `--help` fast
def export_report(rows: list[dict[str, object]]) -> str:
    import json                  # paid only when called, but hidden from readers and linters
    return json.dumps(rows)
```

```python
# After (3.15): normal top-level imports, cost paid on first use
import sys

lazy import json
lazy from decimal import Decimal

print("json" in sys.modules)                 # False: nothing loaded yet
print(type(globals()["json"]).__name__)      # 'lazy_import': a proxy sits in the namespace

def export_report(rows: list[dict[str, object]]) -> str:
    return json.dumps(rows)                  # first use: import runs, proxy is replaced

print(export_report([{"total": str(Decimal("9.99"))}]))
print("json" in sys.modules, type(globals()["json"]).__name__)   # True 'module'
```

*Measured* (median of 15 runs, `python3 -I -c ...`): bare interpreter 21.8 ms; `import asyncio, json, decimal, email.message, http.client` 119 ms; the same five as `lazy import` 21.8 ms.

Rules the compiler enforces (*verified*):

```python
for src in (
    "def f():\n    lazy import json",                  # functions
    "class C:\n    lazy import json",                  # class bodies
    "try:\n    lazy import json\nexcept ImportError:\n    pass",   # try/except
    "lazy from os import *",                           # star imports
):
    try:
        compile(src, "<demo>", "exec")
    except SyntaxError as e:
        print(e.msg)
# lazy import not allowed inside functions
# lazy import not allowed inside classes
# lazy import not allowed inside try/except blocks
# lazy from ... import * is not allowed
# (module-level `if` and `with` blocks are allowed)
```

```python
lazy = 3          # `lazy` is a soft keyword: still a valid variable name
print(lazy)
```

Errors surface at first use, not at the import line. The traceback chains both locations:

```python
lazy import no_such_module_xyz

try:
    no_such_module_xyz.run()
except ImportError as e:
    print(type(e).__name__, "-", e)          # ModuleNotFoundError - No module named 'no_such_module_xyz'
    print(type(e.__cause__).__name__)        # ImportError: "lazy import of ... raised an exception during resolution",
                                             # pointing at the `lazy import` line
```

Global controls:

```python
import sys

# 1) Opt in per module without new syntax (works as a no-op list on older Pythons)
__lazy_modules__ = ["fractions"]
import fractions
print("fractions" in sys.modules)            # False: treated as lazy

# 2) A filter can force selected imports to stay eager
def keep_eager(importer: str, name: str, fromlist: tuple[str, ...] | None) -> bool:
    return name not in {"statistics"}        # True = lazy allowed, False = import now

sys.set_lazy_imports_filter(keep_eager)
lazy import statistics
print("statistics" in sys.modules)           # True: filter forced it eager
sys.set_lazy_imports_filter(None)
```

| Control | Values | Effect |
|---|---|---|
| `-X lazy_imports=` / `PYTHON_LAZY_IMPORTS` | `normal` (default), `all` | `all` makes eligible module-level imports lazy |
| `sys.set_lazy_imports(mode)` | same | runtime switch for the interpreter |
| `sys.set_lazy_imports_filter(fn)` | `fn(importer, name, fromlist) -> bool` or `None` | veto laziness per import |
| `sys.lazy_modules` | `set[str]` | names registered as lazy; the stdlib itself uses `lazy` (you'll see `warnings`, `traceback`, `locale` here) |
| `types.LazyImportType` | type | the proxy type, for `isinstance` checks in tooling |

Don't make imports lazy if the module registers plugins, patches things or sets up logging at import time: those side effects now happen later, or never. Depth: "Python 3 Performance" (filter strategies, measuring with `-X importtime`), "Python 3 Packaging and Project Setup" (CLI startup).

## 3. Unpacking in comprehensions (PEP 798)

```python
batches = [["a", "b"], ["c"], []]
overrides = [{"timeout": 5}, {"retries": 3}, {"timeout": 10}]

# Before
flat = [item for batch in batches for item in batch]
merged: dict[str, int] = {}
for d in overrides:
    merged |= d

# After
flat2 = [*batch for batch in batches]
merged2 = {**d for d in overrides}           # later keys win, like dict.update
unique = {*batch for batch in batches}
lazy_flat = list(*batch for batch in batches)  # generator form too

assert flat == flat2 and merged == merged2
print(flat2, merged2, sorted(unique))        # ['a', 'b', 'c'] {'timeout': 10, 'retries': 3} ['a', 'b', 'c']
```

```python
# Real-world: collect all tags from API pages, merge per-tenant config layers
pages = [{"items": [{"tags": ["py", "api"]}, {"tags": ["db"]}]}, {"items": [{"tags": ["py"]}]}]
tags = {*item["tags"] for page in pages for item in page["items"]}
print(sorted(tags))                          # ['api', 'db', 'py']

layers = [{"region": "eu"}, {"debug": False}, {"debug": True}]
config = {**layer for layer in layers}
print(config)                                # {'region': 'eu', 'debug': True}
```

Compiles to `DICT_UPDATE` / `LIST_EXTEND` inside the comprehension loop: no nested loop, no temporary lists.

## 4. Built-in `frozendict` (PEP 814)

An immutable, hashable mapping. Before 3.15 you used `types.MappingProxyType` (read-only view, not hashable, the underlying dict can still change) or a third-party package.

```python
from collections.abc import Hashable, Mapping

limits = frozendict(rps=100, burst=20)

print(isinstance(limits, Mapping), isinstance(limits, Hashable))  # True True
print(isinstance(limits, dict))              # False: not a dict subclass
print(limits == {"rps": 100, "burst": 20})   # True: compares equal to a dict
print({limits: "tier-1"}[frozendict(burst=20, rps=100)])          # usable as a key

try:
    limits["rps"] = 1                        # type: ignore[index]
except TypeError as e:
    print(e)                                 # 'frozendict' object does not support item assignment
```

`|` keeps the type of the left operand; `|=` rebinds:

```python
base = frozendict(region="eu", debug=False)

print(type(base | {"debug": True}).__name__)   # frozendict
print(type({"debug": True} | base).__name__)   # dict
cfg = base
cfg |= {"debug": True}                         # new object
print(cfg is base, base["debug"])              # False False
```

Hashability depends on the values, like tuples:

```python
fd = frozendict(tags=["a"])                  # construction is fine
try:
    hash(fd)
except TypeError as e:
    print(e)                                 # unhashable type: 'list'
```

Typical uses: defaults that must not be mutated, `@cache` arguments, fields in frozen dataclasses.

```python
import json
import pickle
from dataclasses import dataclass, field
from functools import cache

@dataclass(frozen=True, slots=True)
class Endpoint:
    url: str
    headers: frozendict[str, str] = field(default_factory=frozendict)

@cache
def build_request(ep: Endpoint) -> str:      # hashable -> cacheable
    return f"GET {ep.url} {dict(ep.headers)}"

ep = Endpoint("https://api.example.com/v1/users", frozendict(accept="application/json"))
print(build_request(ep))
print(json.dumps(ep.headers))                # {"accept": "application/json"}
print(pickle.loads(pickle.dumps(ep)) == ep)  # True
```

Methods: `copy get items keys values fromkeys`. No `pop`, `update`, `setdefault`. Code that does `isinstance(x, dict)` will reject it: check `Mapping` instead. Depth: "Python 3 Type Hints Guide".

## 5. Built-in `sentinel`

A builtin for "no value given" markers that is distinct from `None` and has a readable repr. *Verified* on 3.15.3; I believe this is PEP 661 (from memory).

```python
# Before: anonymous object(), ugly repr in signatures and docs
_MISSING = object()
print(repr(_MISSING))                        # <object object at 0x...>
```

```python
import copy
import pickle

MISSING = sentinel("MISSING")

def get_setting(key: str, default: object = MISSING) -> object:
    settings = {"timeout": 5}
    if key in settings:
        return settings[key]
    if default is MISSING:
        raise KeyError(key)
    return default

print(get_setting("retries", None))          # None is a real value now
print(repr(MISSING), int | MISSING)          # MISSING int | MISSING
print(copy.deepcopy(MISSING) is MISSING)     # True
print(pickle.loads(pickle.dumps(MISSING)) is MISSING)  # True: pickled by module + name
print(sentinel("MISSING") is MISSING)        # False: each call creates a new one
```

Signature (*verified*): `sentinel(name, /, *, repr=None)`. Not subclassable. Define sentinels at module level so pickling can find them.

## 6. Typing additions

### `TypedDict(closed=True)` / `extra_items=` (PEP 728)

```python
from typing import NotRequired, TypedDict

class Event(TypedDict, closed=True):         # no keys beyond these
    id: str
    kind: str

class Labels(TypedDict, extra_items=str):    # any extra key must be str-valued
    env: str
    team: NotRequired[str]

e: Event = {"id": "e1", "kind": "push"}
labels: Labels = {"env": "prod", "commit": "a1b2c3"}       # OK: extra value is str
# labels2: Labels = {"env": "prod", "replicas": 3}        # type checker error

print(Event.__closed__, Event.__extra_items__)    # True NoExtraItems
print(Labels.__closed__, Labels.__extra_items__)  # None <class 'str'>
```

Runtime doesn't validate (it's still a plain `dict`); the gain is precise checking of JSON payloads and `**kwargs: Unpack[...]`.

### `TypeForm` (PEP 747)

Annotates parameters that accept a type expression (`int | None`, `list[str]`), not just a class.

```python
from typing import TypeForm, cast

def parse_as[T](tp: TypeForm[T], raw: object) -> T:
    # real code: validate with pydantic/msgspec/cattrs using `tp`
    return cast(T, raw)

port = parse_as(int | None, 8080)            # checker infers int | None
print(TypeForm[int])                         # typing.TypeForm[int]
```

### `typing.disjoint_base`

Decorator telling type checkers that a class can't be combined with other disjoint bases in multiple inheritance (helps narrowing and unreachable-code detection). Present on 3.15.3; PEP 800 from memory.

```python
from typing import disjoint_base

@disjoint_base
class Record: ...

@disjoint_base
class Stream: ...

# class Both(Record, Stream): ...           # type checker error, runtime allows it
print(Record.__disjoint_base__)              # True
```

Depth: "Python 3 Type Hints Guide".

## 7. Concurrency helpers

### Thread-safe iterators in `threading`

Generators and most `itertools` objects aren't safe to share between threads: concurrent `next()` on one generator can raise `ValueError: generator already executing`, and on 3.15t `itertools` iterators give no consistency guarantees. Three new helpers:

```python
import itertools
import threading

# serialize_iterator: wrap one iterator with a lock around __next__
job_ids = threading.serialize_iterator(itertools.count(1))
seen: list[int] = []

def worker() -> None:
    for _ in range(1_000):
        seen.append(next(job_ids))

threads = [threading.Thread(target=worker) for _ in range(4)]
for t in threads:
    t.start()
for t in threads:
    t.join()
print(len(seen) == len(set(seen)) == 4_000)  # True: no duplicates

# synchronized_iterator: decorate a generator function / iterator factory
@threading.synchronized_iterator
def read_lines(path: str):
    with open(path, encoding="utf-8") as f:
        yield from f

# concurrent_tee: thread-safe itertools.tee
a, b = threading.concurrent_tee(iter(range(3)))
print(list(a), list(b))                      # [0, 1, 2] [0, 1, 2]
```

### `TaskGroup.cancel()`

Stop a whole task group from inside, without raising `CancelledError` out of the `async with`.

```python
import asyncio

# Before: raise a private exception and catch it outside the group
class _Stop(Exception): ...

# After
async def first_responder(hosts: list[str]) -> str | None:
    winner: str | None = None

    async def probe(host: str, delay: float) -> None:
        nonlocal winner
        await asyncio.sleep(delay)           # stand-in for a network call
        winner = winner or host
        tg.cancel()                          # cancels siblings and the body

    async with asyncio.TaskGroup() as tg:
        for i, host in enumerate(hosts):
            tg.create_task(probe(host, 0.01 * (i + 1)))
    return winner                            # reached normally after cancel()

print(asyncio.run(first_responder(["eu-1", "us-1", "ap-1"])))   # eu-1
```

`cancel()` is idempotent and can be called before entering the group. Depth: "Python 3 Async and Concurrency", "Python 3 GIL".

### `bytearray.take_bytes(n=None)`

Remove and return the first `n` bytes as `bytes`, the common "consume from buffer" step in protocol parsers.

```python
buf = bytearray(b"HDR1payload-bytes")

# Before: two steps, an extra copy
header, buf2 = bytes(buf[:4]), buf[4:]

# After
header = buf.take_bytes(4)
print(header, buf)                           # b'HDR1' bytearray(b'payload-bytes')
print(buf.take_bytes(), buf)                 # b'payload-bytes' bytearray(b'')
```

Depth: "Python 3 Networking and Protocols".

## 8. UTF-8 mode on by default (PEP 686)

`open()` without `encoding=`, `subprocess` text mode, `sys.stdin/stdout` and `os.fsencode` use UTF-8 regardless of locale.

```python
import io
import locale
import sys

print(sys.flags.utf8_mode)                   # 1
print(locale.getpreferredencoding(False))    # 'utf-8' (was the locale's, e.g. 'cp1252' on Windows)
print(io.text_encoding(None))                # 'utf-8' (was 'locale')
print(locale.getencoding())                  # the real locale encoding, still available
```

*Verified* under `LC_ALL=C`: default mode gives `utf-8` everywhere while `locale.getencoding()` reports `US-ASCII`. With `-X utf8=0` the same run gives `ascii`/`US-ASCII`.

| Situation | 3.14 | 3.15 |
|---|---|---|
| `open("f.txt")` on Windows | locale code page (cp1252...) | UTF-8 |
| `open("f.txt")` under `LC_ALL=C` / `POSIX` | UTF-8 already (C locale auto-enabled UTF-8 mode since 3.7, PEP 540) | UTF-8 |
| `open("f.txt")` under e.g. `LANG=pl_PL.ISO8859-2` | that locale's encoding | UTF-8 |
| Reading legacy files written in the locale encoding | worked by accident | pass `encoding=locale.getencoding()` |
| Opt out | n/a | `-X utf8=0` or `PYTHONUTF8=0` |

Keep writing `encoding="utf-8"` explicitly: it documents intent and keeps code correct on older Pythons. `-X warn_default_encoding` still emits `EncodingWarning` for missing `encoding=`. Depth: "Python 3 Text, Unicode and Time", "Python 3 Common Pitfalls".

## 9. Profiling and timing tools

### `profiling` package (PEP 799)

| Module | What | CLI |
|---|---|---|
| `profiling.sampling` | statistical sampler (calls itself "Tachyon"), near-zero overhead, can attach to a live process | `python -m profiling.sampling {run,attach,dump,replay}` |
| `profiling.tracing` | deterministic tracer; `profiling.tracing.Profile is cProfile.Profile` | `python -m profiling.tracing -s tottime script.py` |

```bash
python -m profiling.sampling run --flamegraph -o flame.html app.py   # also: --pstats --collapsed --gecko --heatmap --jsonl --binary
python -m profiling.sampling run -m mypkg.cli --live                 # top-like TUI
python -m profiling.sampling attach --mode cpu -a -d 30 12345        # cpu | wall | gil | exception
python -m profiling.sampling run --async-aware --async-mode all app.py
python -m profiling.sampling dump 12345                              # one-shot stack of every thread
python -m profiling.sampling replay --flamegraph -o f.html run.bin   # convert a --binary capture
python -m profiling.sampling run --diff-flamegraph base.bin app.py   # compare against a baseline
```

On macOS sampling needs elevated permissions (*verified*: the tool exits asking for `sudo -E`). `profiling.tracing` runs without them. `cProfile` still imports; new code should spell it `profiling.tracing`. Depth: "Python 3 Performance".

### Smaller tool changes (*verified*)

```bash
python -m timeit -n 0 -t 0.5 "sum(range(1000))"   # -n 0 + --target-time: auto-calibrate to >= 0.5 s
python -X importtime=2 -c "import json"           # =2 also logs already-cached imports ("cached")
python -m json --json-lines --compact events.jsonl
python -m asyncio ps 12345                         # pending tasks of a running process (3.14+)
python -m pdb -p 12345                             # attach debugger to a running process (3.14+)
```

## 10. Smaller stdlib additions

Exist on 3.15.3 and, to my knowledge, not in 3.14. All examples *verified*.

| API | Use |
|---|---|
| `math.integer` (`gcd lcm isqrt comb perm factorial`) | integer-only functions grouped in a submodule; the `math.*` names still work |
| `math.isnormal`, `issubnormal`, `signbit`, `fmax`, `fmin` | IEEE 754 predicates; `fmax`/`fmin` ignore NaN |
| `re.prefixmatch` / `Pattern.prefixmatch` | clearer name for `re.match` (anchored at start) |
| `tomllib` TOML 1.1 | multi-line inline tables, trailing commas, `\e`, `\xHH`, times without seconds |
| `json.loads(..., array_hook=)` | build tuples/custom types for JSON arrays |
| `base64.b64encode(padded=, wrapcol=)`, `b64decode(padded=, canonical=)` | unpadded base64 (JWT-style) without manual `=` juggling |
| `pprint(..., expand=True)` | one item per line, trailing commas, JSON-like layout |
| `unicodedata.iter_graphemes`, `block`, `isxidstart`... (Unicode 17.0) | user-perceived characters, no third-party `regex` needed |
| `os.path.realpath(strict=os.path.ALL_BUT_LAST)` | resolve a target path whose parent must exist |
| `string.templatelib.Template.values`, `convert` | t-string helpers |
| `hashlib.sha256(data=...)` | `string=` keyword deprecated (removal 3.19 per the warning) |

```python
import base64
import json
import math
import os
import pprint
import re
import tomllib
import unicodedata

print(math.integer.isqrt(17), math.integer.comb(5, 2))     # 4 10
print(math.fmax(1.0, float("nan")), math.signbit(-0.0))     # 1.0 True
print(math.issubnormal(1e-310))                             # True

print(re.prefixmatch(r"\d+", "42abc"), re.prefixmatch(r"\d+", "a42"))  # <Match '42'> None

cfg = tomllib.loads('db = { host = "localhost",\n        port = 5432, }\nbanner = "\\e[1mhi"\nat = 12:30\n')
print(cfg)              # {'db': {'host': 'localhost', 'port': 5432}, 'banner': '\x1b[1mhi', 'at': datetime.time(12, 30)}

print(json.loads("[1, [2, 3]]", array_hook=tuple))          # (1, (2, 3))

# before: base64.b64encode(b"ab").rstrip(b"=") and re-padding with "=" * (-len(s) % 4) on decode
print(base64.b64encode(b"ab", padded=False), base64.b64decode(b"YWI", padded=False))  # b'YWI' b'ab'

pprint.pprint({"user": {"id": 1, "roles": ["admin"]}, "ok": True}, width=30, indent=4, expand=True)

text = "e\u0301👍🏽🇵🇱"
print(len(text), [str(g) for g in unicodedata.iter_graphemes(text)], unicodedata.block("Ł"))
# 6 ['é', '👍🏽', '🇵🇱'] Latin Extended-A   (6 code points, 3 graphemes)
print(os.path.realpath("/tmp/new-dir", strict=os.path.ALL_BUT_LAST))   # parent must exist
```

Depth: "Python 3 Text, Unicode and Time" (graphemes), "Python 3 Data Processing" (json/tomllib).

## 11. Error messages and warnings

Observed on 3.15.3 (some of these already appeared in 3.13/3.14):

```python
import traceback
from dataclasses import dataclass

@dataclass
class Address:
    city: str

@dataclass
class User:
    name: str
    address: Address

def last_line(fn) -> str:
    try:
        fn()
    except Exception as e:
        return traceback.format_exception_only(e)[-1].strip()
    return "no error"

u = User("ann", Address("Paris"))
print(last_line(lambda: u.city))
# AttributeError: 'User' object has no attribute 'city'. Did you mean '.address.city' instead of '.city'?
print(last_line(lambda: [].push(1)))
# AttributeError: 'list' object has no attribute 'push'. Did you mean '.append'?
print(last_line(lambda: sorted([1], reversed=True)))
# TypeError: sort() got an unexpected keyword argument 'reversed'. Did you mean 'reverse'?
print(last_line(lambda: User(nme="a", address=None)))
# TypeError: User.__init__() got an unexpected keyword argument 'nme'. Did you mean 'name'?
print(last_line(lambda: exec("import asyncio.taskz")))
# ModuleNotFoundError: No module named 'asyncio.taskz'. Did you mean: 'asyncio.tasks'?
```

Nested-attribute hints (`.address.city`) and cross-language method hints (`push` -> `append`) are the new kind; they show up in plain tracebacks too.

```python
import warnings

for src in (
    "def f():\n    try:\n        return 1\n    finally:\n        return 2",   # PEP 765 (3.14)
    "assert (x, 'msg')",
    "x = [1, 2](3)",
    "path = 'C:\\d'",
):
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter("always")
        compile(src, "<demo>", "exec")
    print(caught[0].message)
# 'return' in a 'finally' block
# assertion is always true, perhaps remove parentheses?
# 'list' object is not callable; perhaps you missed a comma?
# "\d" is an invalid escape sequence. Such sequences will not work in the future. ...
```

Depth: "Python 3 Debugging".

## 12. Changed defaults

| Change | *Verified* behaviour | Action |
|---|---|---|
| UTF-8 mode | `sys.flags.utf8_mode == 1` | §8 |
| `argparse.ArgumentParser(suggest_on_error=True, color=True)` | both default to `True` | snapshot tests of `--help`/error output: set `color=False` or `PYTHON_COLORS=0` |
| `timeit` CLI | argparse-based, new `-t/--target-time` | none |
| `-X importtime=2` | logs cached imports too | tooling that parses importtime output must accept `cached` rows |
| `-X lazy_imports` | `normal` default | `all` is opt-in |
| `-X context_aware_warnings`, `-X thread_inherit_context` | off on GIL build, on for 3.15t | matters when testing on both builds |

```python
import argparse

parser = argparse.ArgumentParser(prog="deploy")
parser.add_argument("--env", choices=["staging", "production"])
print(parser.suggest_on_error, parser.color)     # True True
try:
    parser.parse_args(["--env", "productoin"])
except SystemExit:
    pass
# stderr: deploy: error: argument --env: invalid choice: 'productoin', maybe you meant 'production'?
#         (choose from 'staging', 'production')
# 'prod' gets no hint: too far from any choice for the fuzzy match
```

## 13. Removed and deprecated

*Verified absent* on 3.15.3 (`AttributeError`/`ModuleNotFoundError`/`TypeError`). Which release removed each one is from memory; the first group was scheduled for 3.15.

| Gone | Replacement |
|---|---|
| `http.server.CGIHTTPRequestHandler` | a real WSGI/ASGI server |
| `platform.java_ver()` | none |
| `sre_compile`, `sre_parse`, `sre_constants` modules | `re` (internals are `re._compiler` etc., private) |
| `typing.no_type_check_decorator` | `typing.no_type_check` |
| `typing.NamedTuple("P", x=int)`, `TypedDict("P", x=int)`, `TypedDict("P", None)` | class syntax or `NamedTuple("P", [("x", int)])` |
| `PurePath.is_reserved()` | `os.path.isreserved()` (Windows only, from memory) |
| `code.co_lnotab` | `code.co_lines()` |
| `ctypes.SetPointerType` | define the struct first, then `POINTER(T)` |
| `threading.RLock(*args)` | `RLock()` takes no arguments |
| `wave.Wave_read.getmarkers()` & co | none |
| `zipimporter.load_module()` | `exec_module()` |
| `glob.glob0`, `glob.glob1` | `glob.glob(..., root_dir=)` |
| `pkgutil.find_loader/get_loader`, `ast.Num/Str/...`, `sqlite3.version`, `unittest.makeSuite`, `importlib.abc.ResourceReader`, `pty.master_open` | removed in 3.13/3.14 (from memory) |

```python
import importlib

def exists(dotted: str) -> bool:
    mod, _, attr = dotted.partition(":")
    try:
        m = importlib.import_module(mod)
        return not attr or hasattr(m, attr)
    except ImportError:
        return False

for name in ("http.server:CGIHTTPRequestHandler", "platform:java_ver", "sre_parse",
             "typing:no_type_check_decorator", "glob:glob1", "locale:getdefaultlocale"):
    print(f"{name:40} {exists(name)}")
# all False except locale:getdefaultlocale (still present, no warning)
```

Also a hard error now (3.14, *verified*): `bool(NotImplemented)` raises `TypeError`; `int()` no longer falls back to `__trunc__`; sqlite3 named placeholders with a sequence raise `ProgrammingError`.

Deprecated, still working (*verified* via `-W error`):

| API | Warning says |
|---|---|
| `asyncio.get_event_loop_policy`, `*EventLoopPolicy`, `asyncio.iscoroutinefunction` | removal in 3.16; use `asyncio.Runner(loop_factory=)`, `inspect.iscoroutinefunction` |
| `collections.abc.ByteString`, `typing.ByteString` | removal in 3.17; use `collections.abc.Buffer` or `bytes \| bytearray` |
| `hashlib.*(string=...)` | deprecated since 3.15, removal 3.19; use positional or `data=` |
| `os.path.commonprefix()` | use `os.path.commonpath()` (commonprefix is character-based, not path-based) |
| `codecs.open()` | use `open(..., encoding=)` |
| `datetime.utcnow()`, `utcfromtimestamp()` | `datetime.now(UTC)`, `fromtimestamp(ts, UTC)` |
| `complex(1j, 1j)` (complex `real` arg) | build from real numbers |
| `calendar.January` etc. | `calendar.JANUARY` |

```python
import os

# Before: character-based, wrong for paths
print(os.path.commonpath(["/srv/app-v1/log", "/srv/app-v2/log"]))    # /srv
# os.path.commonprefix(...) would give '/srv/app-v' and now warns
```

## 14. Already new in 3.13/3.14, still relevant

Background from memory; each row *verified to work* on 3.15.3.

| Feature | Since | 3.15.3 check |
|---|---|---|
| Template strings `t"..."`, `string.templatelib` (PEP 750) | 3.14 | `t"hi {user!r:>6}"` gives `Template` with `.strings`, `.interpolations`, `.values` |
| Deferred annotations, `annotationlib` (PEP 649/749) | 3.14 | forward refs need no quotes; `get_annotations(f, format=Format.FORWARDREF)` |
| `except A, B:` without parentheses (PEP 758) | 3.14 | compiles and catches both |
| `compression.zstd`, `zipfile.ZIP_ZSTANDARD` | 3.14 | round-trip OK |
| `concurrent.interpreters`, `InterpreterPoolExecutor` (PEP 734) | 3.14 | importable; depth in "Python 3 GIL" |
| Free-threaded build `python3.15t` | 3.13 exp., 3.14 supported | not installed here; `sys.abi_info.free_threaded` tells you |
| `python -m asyncio ps/pstree`, `asyncio.capture_call_graph` | 3.14 | CLI present |
| `python -m pdb -p PID`, `sys.remote_exec` | 3.14 | CLI present; attach blocked by sandbox |
| `uuid.uuid7()`, `heapq.*_max`, `functools.Placeholder`, `Path.copy/move` | 3.14 | work |
| `unittest` `assertStartsWith`, `assertHasAttr`, `assertIsSubclass`... | 3.14 | present |
| `warnings.deprecated`, `copy.replace` | 3.13 | present |
| New REPL (colour, multiline edit, paste mode) | 3.13 | not exercised here (non-interactive) |

```python
from string.templatelib import Interpolation, Template

def sql(t: Template) -> tuple[str, list[object]]:
    parts: list[str] = []
    params: list[object] = []
    for item in t:
        if isinstance(item, Interpolation):
            parts.append("?")
            params.append(item.value)
        else:
            parts.append(item)
    return "".join(parts), params

user_id, status = 42, "active"
print(sql(t"SELECT * FROM users WHERE id = {user_id} AND status = {status}"))
# ('SELECT * FROM users WHERE id = ? AND status = ?', [42, 'active'])

try:
    int("x")
except ValueError, TypeError:                # 3.14+ syntax
    print("caught")

def area(shape: Shape) -> float:             # no quotes: annotations are lazy
    return shape.w * shape.h

class Shape:
    w: float = 2.0
    h: float = 3.0

print(area(Shape()))                         # 6.0
```

Depth: "Python 3 Secure Coding" (t-strings for SQL/HTML), "Python 3 Databases and SQL", "Python 3 Internals and Data Model".

## 15. Migration checklist (`requires-python = ">=3.15"`)

What may break:

- [ ] Code that reads/writes files without `encoding=` and relied on a non-UTF-8 locale (Windows cp125x, `LC_ALL=C` containers). Grep `open(`, `read_text(`, `subprocess.run(..., text=True)`; add `encoding=` or use `locale.getencoding()` for legacy data.
- [ ] Imports of removed APIs from §13 (`sre_*`, `CGIHTTPRequestHandler`, `glob.glob1`, `co_lnotab`, `NamedTuple`/`TypedDict` keyword forms, `RLock(args)`).
- [ ] `isinstance(x, dict)` checks that should now accept `frozendict`: switch to `collections.abc.Mapping`.
- [ ] Snapshot tests of argparse output: colour and "maybe you meant" text are on by default.
- [ ] Parsers of `-X importtime` output: `=2` adds `cached` rows.
- [ ] Run tests with `-W error::DeprecationWarning` to catch asyncio policy APIs (gone in 3.16), `ByteString` (3.17), `hashlib(string=)`.

What to adopt:

- [ ] `lazy import` for heavy, side-effect-free modules in CLIs and serverless handlers; measure with `-X importtime`.
- [ ] Replace `MappingProxyType` / `dict` constants with `frozendict`; replace `_MISSING = object()` with `sentinel("MISSING")`.
- [ ] Flatten with `[*xs for xs in ...]` and merge with `{**d for d in ...}`.
- [ ] `TypedDict(closed=True)` for API payloads; `TypeForm` for validators that take type expressions.
- [ ] `TaskGroup.cancel()` instead of custom stop exceptions; `threading.serialize_iterator` for generators shared between threads (needed on 3.15t).
- [ ] `profiling.sampling` for production hot spots, `profiling.tracing` instead of `cProfile` in new code.
- [ ] Update tooling: ruff/mypy/pyright versions that parse `lazy import` and comprehension unpacking; `target-version = "py315"`.

```toml
[project]
requires-python = ">=3.15"

[tool.ruff]
target-version = "py315"

[tool.mypy]
python_version = "3.15"
```

Libraries that still support 3.14 can use `__lazy_modules__ = [...]` (plain list, ignored before 3.15) instead of the `lazy` keyword, which is a syntax error there. Depth: "Python 3 Packaging and Project Setup".

## 16. Cheat sheet

```text
lazy import json / lazy from x import y     module level only: not in def, class or try; no `*`
__lazy_modules__ = ["json"]                 opt-in without syntax (works as no-op on <3.15)
-X lazy_imports=all | PYTHON_LAZY_IMPORTS   global; sys.set_lazy_imports_filter(fn) to veto
[*xs for xs in xss]  {**d for d in ds}      unpacking in comprehensions
frozendict(a=1)                             hashable Mapping, not a dict; fd | {} -> frozendict
MISSING = sentinel("MISSING")               unique marker, nice repr, picklable
class T(TypedDict, closed=True)             no extra keys; extra_items=str for typed extras
def f[T](tp: TypeForm[T]) -> T              accept type expressions
@typing.disjoint_base                       multiple-inheritance hint for checkers
threading.serialize_iterator(it)            share one iterator across threads
tg.cancel()                                 stop an asyncio.TaskGroup cleanly
buf.take_bytes(n)                           pop n bytes from a bytearray
sys.abi_info                                pointer_bits, free_threaded, debug, byteorder
sys.flags.utf8_mode == 1                    open() defaults to UTF-8; -X utf8=0 to opt out
python -m profiling.sampling run|attach|dump|replay   --flamegraph --live --mode cpu|gil
python -m profiling.tracing                 == cProfile
python -m timeit -n 0 -t 0.5 STMT           auto-calibrate to target time
python -X importtime=2                      include cached imports
math.integer.isqrt / re.prefixmatch / json.loads(array_hook=) / b64decode(padded=False)
unicodedata.iter_graphemes(s)               grapheme clusters (Unicode 17.0)
```
