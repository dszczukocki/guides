# Python 3 Performance

Dec 24, 2026

Measure, profile, then fix: benchmarking, the 3.15 sampling profiler, memory, data-structure costs, caching, NumPy, the JIT, free-threading, and compiled extensions. Goes deeper than Toolbox §9.

Numbers marked *measured* come from an Apple M1 Pro, CPython 3.15.3 (default GIL build, no JIT), best of 5 runs. Use them for ratios, not absolutes.

## Contents

- [1. Workflow](#1-workflow)
- [2. Timing: `perf_counter_ns` and `timeit`](#2-timing-perf_counter_ns-and-timeit)
- [3. Stable benchmarks: pyperf and pytest-benchmark](#3-stable-benchmarks-pyperf-and-pytest-benchmark)
- [4. Sampling profiler: `profiling.sampling` (3.15)](#4-sampling-profiler-profilingsampling-315)
- [5. Deterministic profiler: `profiling.tracing` (cProfile) + pstats](#5-deterministic-profiler-profilingtracing-cprofile--pstats)
- [6. Memory: `tracemalloc`, deep sizes, memray](#6-memory-tracemalloc-deep-sizes-memray)
- [7. Startup: `-X importtime` and lazy imports (3.15)](#7-startup--x-importtime-and-lazy-imports-315)
- [8. Data structure costs](#8-data-structure-costs)
- [9. `__slots__` and slotted dataclasses](#9-__slots__-and-slotted-dataclasses)
- [10. Streaming vs materializing](#10-streaming-vs-materializing)
- [11. Builtins and C-implemented code](#11-builtins-and-c-implemented-code)
- [12. Caching](#12-caching)
- [13. I/O: buffering, zero-copy `struct` / `memoryview`](#13-io-buffering-zero-copy-struct--memoryview)
- [14. NumPy vectorization](#14-numpy-vectorization)
- [15. Concurrency, free-threading, JIT](#15-concurrency-free-threading-jit)
- [16. Compiled extensions](#16-compiled-extensions)
  - [mypyc](#mypyc)
  - [Cython (pure-Python mode, still valid Python)](#cython-pure-python-mode-still-valid-python)
  - [Rust + PyO3 + maturin](#rust--pyo3--maturin)
- [17. Checklist](#17-checklist)

## 1. Workflow

| Step | Tool | Question answered |
|---|---|---|
| 1. reproduce | a script or test with realistic input sizes | is it actually slow? |
| 2. measure end-to-end | `time`, `perf_counter_ns`, pyperf | how slow, how stable? |
| 3. find the hotspot | `profiling.sampling` (3.15) | where does time go? |
| 4. drill in | `--heatmap`, line_profiler, `profiling.tracing` | which line / call count? |
| 5. memory | `tracemalloc`, memray | who allocates, what leaks? |
| 6. fix one thing | algorithm > data structure > C builtins > caching > compile | |
| 7. re-measure | same benchmark, compare | did it help, any regression? |

Rule: algorithmic changes (O(n²) → O(n log n)) beat every micro-optimization. Do not touch hot-loop micro tricks until a profile points there.

## 2. Timing: `perf_counter_ns` and `timeit`

```python
import time
from collections.abc import Callable

def timed[**P, R](fn: Callable[P, R], *args: P.args, **kwargs: P.kwargs) -> tuple[R, float]:
    start = time.perf_counter_ns()          # monotonic, highest resolution, int -> no float drift
    result = fn(*args, **kwargs)
    return result, (time.perf_counter_ns() - start) / 1e6   # ms

# time.time()         -> wall clock, can jump (NTP); never for benchmarks
# time.process_time() -> CPU time of this process only (excludes sleep / I/O wait)
```

CLI, for one-liners:

```bash
python3 -m timeit -s "import re; p = re.compile(r'\d+')" "p.findall('a1b22c333')"
# 1000000 loops, best of 5: 290 nsec per loop         (measured)

python3 -m timeit -n 10000 -r 7 -u usec "sorted(range(1000), reverse=True)"
python3 -m timeit -t 1.0 -s "import json; payload = {'id': 1, 'tags': ['a'] * 50}" "json.dumps(payload)"
# -t: auto-calibrated loop count runs >= 1 s per repeat (default 0.2 s); steadier for fast code
```

API, for comparing variants:

```python
import timeit

setup = "parts = [str(i) for i in range(10_000)]"
variants = {
    "join": "''.join(parts)",
    "+=":   "s = ''\nfor p in parts: s += p",
}
for name, stmt in variants.items():
    # min() of repeats: the least-disturbed run; mean includes OS noise
    best = min(timeit.repeat(stmt, setup, number=200, repeat=5)) / 200
    print(f"{name:>5}: {best * 1e6:8.1f} µs")

# Benchmark real functions without string code:
timeit.timeit(lambda: parse_log(lines), number=50)
timeit.timeit("parse_log(lines)", globals=globals(), number=50)
```

Pitfalls: warm caches (first call pays imports and allocation), constant folding (`"a" + "b"` is computed at compile time), unrealistic input sizes, laptop on battery / thermal throttling.

## 3. Stable benchmarks: pyperf and pytest-benchmark

```python
# bench_parse.py  (uv add --dev pyperf)
import pyperf

from logparse import parse_line

LINE = '203.0.113.7 - - [24/Dec/2026:10:00:00 +0000] "GET /api/orders HTTP/1.1" 200 512'

runner = pyperf.Runner()                       # spawns worker processes, calibrates, computes stdev
runner.bench_func("parse_line", parse_line, LINE)
```

```bash
python3 bench_parse.py -o before.json
# ... change code ...
python3 bench_parse.py -o after.json
python3 -m pyperf compare_to before.json after.json --table   # reports significance, not just delta
python3 -m pyperf system tune                                  # Linux: pin CPU freq, isolate noise (root)
```

pytest-benchmark keeps benchmarks next to tests (see Testing Guide):

```python
def test_parse_line_speed(benchmark) -> None:
    result = benchmark(parse_line, LINE)       # fixture calibrates rounds, records stats
    assert result.status == 200
```

```bash
pytest --benchmark-only --benchmark-autosave
pytest --benchmark-compare --benchmark-compare-fail=mean:10%   # CI gate on regressions
```

## 4. Sampling profiler: `profiling.sampling` (3.15)

Samples stacks from outside the process: near-zero overhead, no code changes, safe in production. Default output is pstats-style text; default rate 1 kHz.

```bash
# run a script / module under the profiler
python3 -m profiling.sampling run etl.py --input orders.parquet
python3 -m profiling.sampling run -m myapp.cli sync --since 2026-12-01

# attach to a live process (needs ptrace on Linux / root or entitlements on macOS)
python3 -m profiling.sampling attach 48211
python3 -m profiling.sampling attach -a -d 30 --sort tottime 48211   # all threads, 30 s

# one-shot stack dump of a hung process (like py-spy dump)
python3 -m profiling.sampling dump -a 48211
python3 -m profiling.sampling dump --async-aware 48211               # task stacks of an asyncio app
```

Live TUI (top-like; `q` quits, `s` cycles sort):

```bash
python3 -m profiling.sampling run --live etl.py
python3 -m profiling.sampling attach --live 48211
```

Output formats (one per run; `-o` sets the path):

| Flag | Output | Use |
|---|---|---|
| *(default)* `--pstats` | text table to stdout; binary pstats file with `-o` | quick look, `pstats` post-processing |
| `--flamegraph` | interactive HTML | first look at any hotspot |
| `--heatmap` | HTML directory, per-line sample counts | which *line* is hot |
| `--collapsed` | `stack;frames count` text | Brendan Gregg / speedscope tooling |
| `--gecko` | JSON for Firefox Profiler | timeline per thread |
| `--jsonl` | newline-delimited JSON | your own analysis scripts |
| `--binary` | compact binary (zstd) | capture now, convert later with `replay` |
| `--diff-flamegraph BASE` | HTML diff vs a `--binary` baseline | before/after comparison |

```bash
python3 -m profiling.sampling run --flamegraph -o etl.html --browser etl.py
python3 -m profiling.sampling run --heatmap -o heat etl.py               # heat/ directory
python3 -m profiling.sampling run --pstats --sort cumtime -l 25 etl.py

# capture once, render many ways
python3 -m profiling.sampling run --binary -o base.bin etl.py
python3 -m profiling.sampling replay --flamegraph -o base.html base.bin
python3 -m profiling.sampling replay --gecko -o base.json base.bin

# regression check after a change
python3 -m profiling.sampling run --diff-flamegraph base.bin -o diff.html etl.py
```

Modes and knobs:

```bash
--mode wall        # default: every sample, includes waiting on I/O / locks
--mode cpu         # only on-CPU samples -> pure compute hotspots
--mode gil         # only while holding the GIL -> who starves other threads
--mode exception   # only while an exception is active -> costly try/except paths
-r 10khz           # higher rate for short runs (default 1khz)
-a                 # all threads (default: main thread only)
--native           # show <native> frames for time in C extensions
--opcodes          # bytecode-level: shows specialized / unspecialized instructions
--subprocesses     # profile children too (multiprocessing, ProcessPoolExecutor)
--blocking         # freeze threads per sample: consistent stacks, more overhead
```

asyncio apps: plain sampling shows the event loop internals; `--async-aware` rebuilds stacks per task.

```bash
python3 -m profiling.sampling run --async-aware --flamegraph -o api.html -m myapi
python3 -m profiling.sampling attach --async-aware --async-mode all 48211   # include waiting tasks
python3 -m asyncio pstree 48211                                             # who awaits whom
```

`--async-aware` is incompatible with `--mode`. For `cpu` vs `wall`: if wall ≫ cpu, you are I/O- or lock-bound; see Async and Concurrency guide, not this one.

## 5. Deterministic profiler: `profiling.tracing` (cProfile) + pstats

Hooks every call: exact call counts, but 1.5–3× overhead that distorts tiny functions. Use when you need *how many times* something is called.

```bash
python3 -m profiling.tracing -s cumulative etl.py | head -40
python3 -m profiling.tracing -o etl.prof -m myapp.cli sync
python3 -m pstats etl.prof        # interactive: sort cumtime / stats 20 / callers parse_row
```

`cProfile` still works and is the same profiler under its old name.

```python
import pstats
from pathlib import Path

from profiling.tracing import Profile

def profile_block(out: Path) -> None:
    with Profile() as prof:
        rebuild_search_index(Path("data/products.jsonl"))
    prof.dump_stats(out)

    stats = pstats.Stats(prof).strip_dirs().sort_stats(pstats.SortKey.CUMULATIVE)
    stats.print_stats(15)                    # top 15 by cumulative time
    stats.print_callers("json.*loads")       # regex filter: who calls json.loads
```

| Column | Meaning |
|---|---|
| `ncalls` | calls (`12/3` = 12 total, 3 primitive i.e. non-recursive) |
| `tottime` | time in the function itself, excluding callees: **find hot leaves** |
| `cumtime` | including callees: **find expensive subtrees** |

Line-level: line_profiler (`uv add --dev line_profiler`), decorate with `@line_profiler.profile`, run `LINE_PROFILE=1 python3 etl.py`. The 3.15 `--heatmap` covers most of this without code changes.

## 6. Memory: `tracemalloc`, deep sizes, memray

```python
import tracemalloc
from pathlib import Path

tracemalloc.start(25)                       # keep 25 frames per allocation (default 1)

before = tracemalloc.take_snapshot()
index = build_index(Path("data/products.jsonl"))
after = tracemalloc.take_snapshot()

for stat in after.compare_to(before, "lineno")[:10]:
    print(stat)                             # file:line: size=12.3 MiB (+12.3 MiB), count=...

current, peak = tracemalloc.get_traced_memory()
print(f"current={current / 2**20:.1f} MiB peak={peak / 2**20:.1f} MiB")

# full traceback of the biggest allocator
top = after.statistics("traceback")[0]
print("\n".join(top.traceback.format()))

# ignore noise
flt = [tracemalloc.Filter(False, tracemalloc.__file__), tracemalloc.Filter(False, "<frozen importlib._bootstrap>")]
after.filter_traces(flt).statistics("filename")
```

Leak hunting in a long-running service: take a snapshot every N minutes, `compare_to` the previous one, look for lines that only grow.

`sys.getsizeof` is shallow:

```python
import sys
import tracemalloc
from collections.abc import Callable

ids = list(range(1000, 1_001_000))
sys.getsizeof(ids)            # ~8 MB: just the pointer array, not the 1M int objects

def deep_size_mb(factory: Callable[[], object]) -> float:
    tracemalloc.start()
    obj = factory()               # noqa: F841 keep alive while measuring
    current, _ = tracemalloc.get_traced_memory()
    tracemalloc.stop()
    return current / 1e6
```

| 1M values, *measured* (tracemalloc) | MB |
|---|---|
| `list` of `int` (> 256, not cached) | 40.0 |
| `list` of `float` | 32.4 |
| `array.array("q", ...)` | 8.2 |

memray: native-aware allocations, flame graphs, live view, leak reports.

```bash
memray run -o etl.bin etl.py
memray flamegraph etl.bin              # HTML, allocations by stack
memray run --live etl.py               # TUI
pytest --memray --most-allocations=10  # pytest-memray plugin; @pytest.mark.limit_memory("200 MB")
```

## 7. Startup: `-X importtime` and lazy imports (3.15)

CLI tools die by import time: `mycli --help` should not import pandas.

```bash
python3 -X importtime -c "import myapp.cli" 2> imports.log
sort -t'|' -k2 -n imports.log | tail -15            # largest cumulative (µs) at bottom
# import time: self [us] | cumulative | imported package
# import time:       331 |       5788 | json

python3 -X importtime=2 -c "import myapp.cli"        # also logs already-loaded modules
uvx tuna imports.log                                 # visual tree of the log
```

`lazy import` (module level only) defers the actual load to first attribute use:

```python
# myapp/cli.py
lazy import polars as pl
lazy import httpx
lazy from rich.console import Console

import argparse
import sys

def cmd_report(path: str) -> None:
    df = pl.read_parquet(path)              # polars imported here, on first use
    Console().print(df.describe())

def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="myapp")
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("report").add_argument("path")
    args = parser.parse_args(argv)          # --help never touches polars/httpx/rich
    match args.cmd:
        case "report":
            cmd_report(args.path)
    return 0

if __name__ == "__main__":
    sys.exit(main())
```

Behaviour (verified locally): before first use, `"json" in sys.modules` is `False` and the global is a `lazy_import` proxy; first attribute access imports and rebinds it.

```bash
python3 -X lazy_imports=all app.py        # make all eligible module-level imports lazy
PYTHON_LAZY_IMPORTS=all app.py            # same via env
```

```python
import sys

sys.get_lazy_imports()                    # "normal" (respect `lazy` keyword) or "all"

# force some imports eager even in "all" mode (e.g. modules with import-time side effects)
def eager_for_plugins(importer: str, name: str, fromlist: tuple[str, ...] | None) -> bool:
    return not name.startswith("myapp.plugins")    # False -> import eagerly

sys.set_lazy_imports_filter(eager_for_plugins)
```

Caveat: import errors surface at first use, not at startup. Keep `lazy` for heavy optional deps; test the cold path in CI.

## 8. Data structure costs

| Operation | `list` | `deque` | `set` / `dict` | sorted `list` + `bisect` |
|---|---|---|---|---|
| `x in c` | O(n) | O(n) | O(1) | O(log n) |
| append / pop at end | O(1) | O(1) | – | O(n) insert |
| insert / pop at front | O(n) | O(1) | – | O(n) |
| index `c[i]` | O(1) | O(n) middle | – | O(1) |

*Measured*, 100k elements:

| Operation | Time |
|---|---|
| `x in list` (worst case, last) | ~750 µs |
| `x in set` | ~30 ns |
| `bisect_left(sorted_list, x)` | ~140 ns |
| `list.insert(0, x)` + `pop(0)` | ~58 µs |
| `deque.appendleft(x)` + `popleft()` | ~27 ns |

```python
from collections import deque, Counter
import bisect
import heapq

# membership: build the set once, outside the loop
blocked = {row["ip"] for row in load_blocklist()}
allowed = [r for r in requests if r.client_ip not in blocked]

# sliding window / BFS queue
recent: deque[float] = deque(maxlen=1000)        # auto-evicts oldest, O(1)
recent.append(latency_ms)

# sorted lookups: price tiers, time-series windows
tiers = [0, 100, 500, 1000]                       # sorted thresholds
discounts = [0.0, 0.05, 0.10, 0.15]
def discount(total: float) -> float:
    return discounts[bisect.bisect_right(tiers, total) - 1]

bisect.insort(sorted_timestamps, ts)              # keep sorted on insert (O(n) shift, fast memmove)

# top-k without sorting everything: O(n log k)
slowest = heapq.nlargest(10, spans, key=lambda s: s.duration_ms)

# counting
status_counts = Counter(r.status for r in requests)
status_counts.most_common(3)                      # [(200, 9120), (404, 311), (500, 12)]
```

Priority queue for a scheduler:

```python
import heapq
from dataclasses import dataclass, field

@dataclass(order=True, slots=True)
class Job:
    run_at: float
    priority: int
    name: str = field(compare=False)

queue: list[Job] = []
heapq.heappush(queue, Job(1735034400.0, 1, "send-digest"))
heapq.heappush(queue, Job(1735030800.0, 0, "rotate-keys"))
next_job = heapq.heappop(queue)                   # earliest run_at, then lowest priority
```

`array` for compact homogeneous numbers (5× smaller than a list of ints, see §6):

```python
from array import array

readings = array("d")                             # C doubles, 8 bytes each
readings.extend(sensor_values)
with open("readings.bin", "wb") as f:
    readings.tofile(f)                            # raw binary, no pickling
```

## 9. `__slots__` and slotted dataclasses

```python
from dataclasses import dataclass

@dataclass
class Tick:                        # per-instance __dict__
    symbol: str
    price: float
    volume: int

@dataclass(slots=True, frozen=True)
class SlimTick:                    # fixed slots, no __dict__
    symbol: str
    price: float
    volume: int
```

*Measured*, 100k instances of a 3-float dataclass via tracemalloc: regular **10.4 MB**, `slots=True` **6.4 MB** (~40% less). Attribute access is also slightly faster.

`sys.getsizeof` lies here: regular 48 B, slotted 56 B, because it excludes the separate `__dict__`. Always measure with tracemalloc.

Slots trade-offs:

```python
from functools import cached_property

@dataclass(slots=True)
class Order:
    lines: list[float]

    @cached_property               # TypeError on access: no __dict__ to cache into
    def total(self) -> float:
        return sum(self.lines)

# fixes: compute in __post_init__ into a field, or use a plain @property, or drop slots
# also: no dynamic attributes, and weakref needs weakref_slot=True
```

## 10. Streaming vs materializing

```python
import csv
import gzip
from collections.abc import Iterator
from pathlib import Path

def rows(path: Path) -> Iterator[dict[str, str]]:
    with gzip.open(path, "rt", encoding="utf-8", newline="") as f:
        yield from csv.DictReader(f)                 # one row in memory at a time

def failed_payments(path: Path) -> Iterator[dict[str, str]]:
    return (r for r in rows(path) if r["status"] == "failed")

total = sum(float(r["amount"]) for r in failed_payments(Path("payments-2026-12.csv.gz")))
# constant memory for a 20 GB file; list(rows(...)) would load it all
```

*Measured*: `sys.getsizeof([x for x in range(1_000_000)])` ≈ 8.4 MB vs the generator expression 216 B.

Materialize when you iterate more than once, need `len()`, or random access. Batching for bulk APIs and DB inserts:

```python
from itertools import batched

for chunk in batched(failed_payments(path), 1000, strict=False):
    db.executemany(INSERT_SQL, chunk)                # 1 round trip per 1000 rows
```

## 11. Builtins and C-implemented code

Every Python bytecode costs; builtins run the loop in C.

*Measured*, 10k ints:

| Code | Time |
|---|---|
| `sum(xs)` | 28 µs |
| `for x in xs: t += x` | 128 µs |
| `[x * 2 for x in xs]` | 234 µs |
| `for ...: out.append(x * 2)` | 273 µs |
| `"".join(parts)` (10k strings) | 56 µs |
| `s += p` loop (10k strings) | 361 µs |

```python
import itertools
import operator
from collections import defaultdict

# prefer builtins / C iterators
max(orders, key=operator.attrgetter("total"))
sorted(users, key=operator.itemgetter("last", "first"))
any(line.startswith("ERROR") for line in lines)        # short-circuits
list(itertools.chain.from_iterable(pages))             # flatten
flat = [*page for page in pages]                       # 3.15 comprehension unpacking, same result
running = list(itertools.accumulate(daily_revenue))    # prefix sums
pairs = list(itertools.pairwise(timestamps))           # deltas between events

# grouping: one pass with dict, not repeated filters
by_customer: defaultdict[str, list[Order]] = defaultdict(list)
for o in orders:
    by_customer[o.customer_id].append(o)

# string building
html = "".join(f"<li>{name}</li>" for name in names)
csv_line = ",".join(map(str, values))
```

Regex: precompile in hot paths. The `re` module caches compiled patterns, but the lookup still costs (*measured*: 820 ns `re.search(pattern, s)` vs 665 ns `compiled.search(s)`).

```python
import re

ACCESS_LOG = re.compile(
    r'(?P<ip>\S+) \S+ \S+ \[(?P<ts>[^\]]+)\] "(?P<method>\w+) (?P<path>\S+)[^"]*" (?P<status>\d{3}) (?P<size>\d+|-)'
)

def parse(lines: list[str]) -> list[dict[str, str]]:
    match = ACCESS_LOG.match                 # local alias: only matters in very hot loops
    return [m.groupdict() for line in lines if (m := match(line))]
```

Hoisting attribute lookups (`append = out.append`) gives single-digit-percent gains since 3.11's specializing interpreter. Do it only when a profile shows that exact loop dominates.

## 12. Caching

```python
from functools import cache, lru_cache, cached_property
from dataclasses import dataclass
import httpx

@cache                                     # unbounded; pure functions over small key spaces
def tax_rate(country: str, category: str) -> float:
    return TAX_TABLE[country][category]

@lru_cache(maxsize=4096)                   # bounded LRU for large key spaces
def geocode(postcode: str) -> tuple[float, float]:
    r = httpx.get(f"https://geo.internal/api/{postcode}", timeout=5)
    r.raise_for_status()
    data = r.json()
    return data["lat"], data["lon"]

geocode.cache_info()     # CacheInfo(hits=..., misses=..., maxsize=4096, currsize=...)
geocode.cache_clear()

@dataclass
class Report:
    rows: list[dict[str, float]]

    @cached_property                       # computed once per instance, stored in __dict__
    def revenue(self) -> float:
        return sum(r["amount"] for r in self.rows)
```

*Measured*: naive recursive `fib(25)` 6.4 ms; with `@cache` (cold) 3.3 µs.

| Gotcha | Fix |
|---|---|
| args must be hashable | pass tuples / frozendict, not lists / dicts |
| `@lru_cache` on a method keeps `self` alive (leak) | cache a module-level function, or `cached_property` |
| returned mutable object shared across callers | return tuples / frozen dataclasses |
| no TTL | `cachetools.TTLCache`, or include a time bucket in the key |
| multi-process | each process has its own cache; use Redis for shared |

```python
# 3.15 frozendict is hashable -> usable as a cache key
@cache
def build_query(filters: frozendict[str, str]) -> str:
    return " AND ".join(f"{k} = :{k}" for k in sorted(filters))

build_query(frozendict(status="paid", region="eu"))
```

## 13. I/O: buffering, zero-copy `struct` / `memoryview`

```python
import hashlib
from pathlib import Path

# large sequential reads: iterate lines (buffered), never readlines() on big files
with Path("app.log").open(encoding="utf-8") as f:
    errors = sum(1 for line in f if " ERROR " in line)

# binary chunks
def sha256_file(path: Path) -> str:
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()    # C loop, reuses buffer

# many small writes: one buffered handle, join, or writelines
with Path("out.csv").open("w", encoding="utf-8", buffering=1 << 20) as f:
    f.writelines(f"{r.id},{r.total}\n" for r in records)

# print() in hot loops is slow (flush on tty); write to sys.stdout once with join
```

Binary records with `struct` (packet captures, sensor dumps, game saves):

```python
import struct
from collections.abc import Iterator
from dataclasses import dataclass

REC = struct.Struct("<IdH")       # little-endian: uint32 id, float64 value, uint16 flags (14 bytes)

@dataclass(slots=True)
class Reading:
    sensor_id: int
    value: float
    flags: int

def decode(buf: bytes) -> Iterator[Reading]:
    for sid, val, flags in REC.iter_unpack(buf):     # C-level loop, no slicing copies
        yield Reading(sid, val, flags)
```

`memoryview` slices without copying:

```python
def frames(payload: bytes, size: int) -> Iterator[memoryview]:
    mv = memoryview(payload)
    for off in range(0, len(mv), size):
        yield mv[off:off + size]                     # bytes[a:b] would copy each frame

# write into a preallocated buffer (socket.recv_into, file.readinto)
buf = bytearray(64 * 1024)
view = memoryview(buf)
with open("capture.bin", "rb") as f:
    while n := f.readinto(view):
        process(view[:n])

# reinterpret bytes as typed values
ints = memoryview(bytearray(16)).cast("I")           # 4 x uint32 over the same memory
ints[0] = 7
```

## 14. NumPy vectorization

Python loops pay interpreter overhead per element; NumPy runs one C loop over a contiguous buffer. Typical speedup for arithmetic over 1M+ elements: 10–100×.

```python
import numpy as np
import numpy.typing as npt

# Python: per-trade loop
def vwap_py(prices: list[float], volumes: list[int]) -> float:
    num = 0.0
    den = 0
    for p, v in zip(prices, volumes, strict=True):
        num += p * v
        den += v
    return num / den

# NumPy: one expression, no Python-level loop
def vwap_np(prices: npt.NDArray[np.float64], volumes: npt.NDArray[np.int64]) -> float:
    return float(np.dot(prices, volumes) / volumes.sum())

# rolling 20-period moving average
def sma(prices: npt.NDArray[np.float64], window: int = 20) -> npt.NDArray[np.float64]:
    c = np.cumsum(prices, dtype=np.float64)
    c[window:] = c[window:] - c[:-window]
    return c[window - 1:] / window

# conditional logic: np.where instead of if/else per element
def fees(amounts: npt.NDArray[np.float64]) -> npt.NDArray[np.float64]:
    return np.where(amounts > 1000, amounts * 0.001, 1.0)

# boolean masks instead of filtering loops
def outliers(latencies: npt.NDArray[np.float64]) -> npt.NDArray[np.float64]:
    mean, std = latencies.mean(), latencies.std()
    return latencies[np.abs(latencies - mean) > 3 * std]
```

Pitfalls: `np.vectorize` is a Python loop in disguise; converting list → array per call can cost more than the math; stay in arrays end-to-end; watch `dtype=object` (no speedup).

Tabular data (group by, joins, CSV/Parquet): use Polars or DuckDB; see the Data Processing guide.

## 15. Concurrency, free-threading, JIT

Concurrency (threads, processes, `InterpreterPoolExecutor`, free-threaded scaling) lives in the Async and Concurrency guide. Performance-relevant facts only:

| Build / flag | Effect on single-thread speed | Check |
|---|---|---|
| default GIL build | baseline | `sys._is_gil_enabled()` → `True` |
| free-threaded `python3.15t` | somewhat slower single-thread; scales CPU-bound threads across cores | `sys._is_gil_enabled()` → `False` |
| JIT (`PYTHON_JIT=1`) | only if the build includes it; gains are workload-dependent and often small | `sys._jit.is_available()` / `is_enabled()` |

```python
import sys
import sysconfig

def runtime_report() -> dict[str, object]:
    jit = getattr(sys, "_jit", None)              # private API: may change between versions
    return {
        "version": sys.version.split()[0],
        "free_threaded_build": bool(sysconfig.get_config_var("Py_GIL_DISABLED")),
        "gil_enabled": sys._is_gil_enabled(),
        "jit_available": jit.is_available() if jit else None,
        "jit_enabled": jit.is_enabled() if jit else None,
    }
```

```bash
PYTHON_JIT=1 python3 -c "import sys; print(sys._jit.is_available(), sys._jit.is_enabled())"
# Homebrew 3.15.3 on macOS (verified): False False -> built without the JIT, env var has no effect
# with a JIT-enabled build, benchmark with pyperf both ways before relying on it
```

Free-threaded caveat: C extensions without free-threading support re-enable the GIL at import (with a warning). Check with `sys._is_gil_enabled()` after importing your deps.

## 16. Compiled extensions

Order of escalation: better algorithm → NumPy/Polars → mypyc (free, typed Python) → Cython → Rust/PyO3.

| Tool | Write | Speedup on pure-Python hot loops | Best for |
|---|---|---|---|
| mypyc | normal type-hinted Python | ~2–5× | existing typed codebases (black, mypy use it) |
| Cython | Python + C types (`.pyx` or pure-Python mode) | 10–100× with typed loops | numeric kernels, wrapping C libs |
| Rust + PyO3 + maturin | Rust | 10–100×, plus real parallelism (releases GIL) | parsers, crypto, safe concurrency |

### mypyc

```python
# src/geo/distance.py  - plain typed Python, compiled as-is
from math import asin, cos, radians, sin, sqrt

def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    dlat = radians(lat2 - lat1)
    dlon = radians(lon2 - lon1)
    a = sin(dlat / 2) ** 2 + cos(radians(lat1)) * cos(radians(lat2)) * sin(dlon / 2) ** 2
    return 2 * 6371.0 * asin(sqrt(a))

def total_route_km(points: list[tuple[float, float]]) -> float:
    total = 0.0
    for i in range(1, len(points)):
        total += haversine_km(*points[i - 1], *points[i])
    return total
```

```bash
uv add --dev mypy
uv run mypyc src/geo/distance.py        # builds distance.*.so next to the source; import wins over .py
```

### Cython (pure-Python mode, still valid Python)

```python
# src/stats/ewma.py - compile with: cythonize -i src/stats/ewma.py
import cython

def ewma(values: list[float], alpha: cython.double) -> list[float]:
    out: list[float] = []
    acc: cython.double = values[0]
    v: cython.double
    for v in values:
        acc = alpha * v + (1.0 - alpha) * acc      # C double arithmetic, no boxing
        out.append(acc)
    return out
```

### Rust + PyO3 + maturin

```bash
uv tool install maturin
maturin new --bindings pyo3 fastlog                 # Cargo.toml + pyproject.toml + src/lib.rs
maturin develop --release -m fastlog/Cargo.toml     # build + install into the active venv
```

```rust
// src/lib.rs - count HTTP status codes in a log file, GIL released while scanning
use pyo3::prelude::*;
use std::collections::HashMap;

#[pyfunction]
fn status_counts(py: Python<'_>, text: &str) -> HashMap<u16, u64> {
    py.allow_threads(|| {
        let mut counts = HashMap::new();
        for line in text.lines() {
            // combined log format: ... "GET /x HTTP/1.1" 200 512
            if let Some(code) = line.rsplitn(3, ' ').nth(1).and_then(|s| s.parse::<u16>().ok()) {
                *counts.entry(code).or_insert(0) += 1;
            }
        }
        counts
    })
}

#[pymodule]
fn fastlog(m: &Bound<'_, PyModule>) -> PyResult<()> {
    m.add_function(wrap_pyfunction!(status_counts, m)?)?;
    Ok(())
}
```

```python
from pathlib import Path

import fastlog

counts: dict[int, int] = fastlog.status_counts(Path("access.log").read_text(encoding="utf-8"))
```

Ship wheels with `maturin build --release` or `PyO3/maturin-action` in CI (see Packaging guide). Newer PyO3 releases rename `allow_threads` to `detach`; match the PyO3 version you pin.

## 17. Checklist

```text
MEASURE
[ ] reproducible benchmark with production-sized input
[ ] perf_counter_ns / timeit (min of repeats) / pyperf compare_to for decisions
[ ] profile before changing code: profiling.sampling run --flamegraph
[ ] wall vs cpu mode: I/O-bound -> concurrency guide, CPU-bound -> below
[ ] prod issue: profiling.sampling attach --live PID / dump -a PID

ALGORITHM & DATA
[ ] no O(n) `in list` inside loops -> set / dict
[ ] queue ops at the front -> deque; top-k -> heapq; sorted lookups -> bisect
[ ] stream with generators; batched() for bulk I/O
[ ] large numeric data -> array / NumPy; tabular -> Polars / DuckDB

CPU
[ ] builtins and itertools over hand-written loops; "".join over +=
[ ] precompiled regex at module level
[ ] @cache / @lru_cache(maxsize=...) for pure, repeated work; check cache_info()
[ ] micro tricks (local aliases) only where the profile points

MEMORY
[ ] tracemalloc snapshot diff for growth; getsizeof is shallow
[ ] dataclass(slots=True) for many small objects (~40% less, measured)
[ ] memoryview / readinto / struct.iter_unpack for binary data

STARTUP
[ ] -X importtime; lazy import heavy deps in CLIs; test cold paths

ESCALATE
[ ] NumPy vectorization -> mypyc -> Cython -> Rust/PyO3
[ ] free-threaded 3.15t only if deps support it; JIT: verify sys._jit, benchmark both ways
[ ] re-run the same benchmark; keep it in CI (pytest-benchmark compare-fail)
```
