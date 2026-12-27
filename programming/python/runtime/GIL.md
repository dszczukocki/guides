# Python 3 GIL

Dec 24, 2026

What the Global Interpreter Lock is, how threads take turns, when it's released, why it doesn't make your code thread-safe, and how to get real parallelism on 3.15 (processes, subinterpreters, free-threading, native code). Complements the Async and Concurrency guide.

Numbers marked *measured* come from CPython 3.15.3 (default GIL build) on a 10-core Apple Silicon Mac. Use them for ratios, not absolutes.

## Contents

- [1. Mental model](#1-mental-model)
- [2. Why it exists](#2-why-it-exists)
- [3. How threads take turns](#3-how-threads-take-turns)
- [4. Experiment: what threads speed up](#4-experiment-what-threads-speed-up)
- [5. Who releases the GIL](#5-who-releases-the-gil)
- [6. The GIL is not thread safety](#6-the-gil-is-not-thread-safety)
- [7. Getting parallelism: pick by workload](#7-getting-parallelism-pick-by-workload)
- [8. Native code that releases the GIL](#8-native-code-that-releases-the-gil)
- [9. Free-threaded Python (3.15t)](#9-free-threaded-python-315t)
- [10. Diagnosing GIL contention](#10-diagnosing-gil-contention)
- [11. Myths](#11-myths)
- [12. Cheat sheet](#12-cheat-sheet)

## 1. Mental model

| Fact | Consequence |
|---|---|
| One lock per interpreter; a thread must hold it to run Python bytecode | Python code in threads runs **one at a time**, never in parallel |
| Threads release it while blocked (sleep, socket, file I/O) | I/O-bound threads **do** overlap |
| C code may release it around long work (hashlib, zlib, NumPy) | those calls **do** run in parallel |
| The holder is asked to let go every 5 ms (`sys.getswitchinterval()`) | CPU-bound threads interleave, and add latency for everyone else |
| It protects the interpreter's internals (refcounts, allocator), not your data | **GIL ≠ thread safety** for your invariants |
| Each subinterpreter has its own GIL (3.12+) | subinterpreters run Python in parallel in one process |
| Free-threaded build `python3.15t` has no GIL | threads run Python in parallel; you need locks everywhere |

```python
import sys
import sysconfig

print(sys._is_gil_enabled())                               # True on the default build
print(bool(sysconfig.get_config_var("Py_GIL_DISABLED")))   # False: not a free-threaded build
print(sys.getswitchinterval())                             # 0.005 seconds
```

## 2. Why it exists

Every object carries a reference count that changes on almost every bytecode. Making each increment atomic, or locking each object, costs single-thread speed. One big lock keeps the interpreter simple and fast, and it made C extensions easy to write: they can assume nobody else touches Python objects while they run.

```python
import sys

order = {"id": 42}
print(sys.getrefcount(order))   # 2: the variable + the call argument
items = [order, order]
print(sys.getrefcount(order))   # 4: every reference is a counter update
```

Two threads doing `Py_INCREF` / `Py_DECREF` on the same object without a lock would corrupt the count, freeing live objects or leaking dead ones. The GIL prevents exactly that class of bug (memory corruption in the interpreter). It doesn't prevent logic races in your code (§6).

## 3. How threads take turns

- A thread that wants the GIL waits up to the switch interval (5 ms).
- If it hasn't got the GIL by then, it sets a "drop request".
- The running thread checks for that request only at specific points: function entry (`RESUME`) and loop back-edges (`JUMP_BACKWARD`). When it sees the request, it releases the GIL, and the waiting thread takes it.
- Blocking calls release the GIL immediately, without waiting for a request.

```python
import dis

class Account:
    def __init__(self) -> None:
        self.balance = 0

def deposit(acct: Account) -> None:
    acct.balance += 1

dis.dis(deposit)
#  RESUME          <- GIL hand-off can happen here (function entry)
#  LOAD_ATTR       balance
#  BINARY_OP       +=
#  STORE_ATTR      balance   <- no hand-off point between load and store
#  RETURN_VALUE
```

Cost of the 5 ms interval: a thread that just woke up (from I/O or a timer) waits for a CPU-bound thread to reach a check point.

```python
import statistics
import sys
import threading
import time

def spin(stop: threading.Event) -> None:
    x = 0
    while not stop.is_set():
        x += 1

def sleep_overshoot_ms(switch: float, samples: int = 200) -> float:
    sys.setswitchinterval(switch)
    stop = threading.Event()
    hog = threading.Thread(target=spin, args=(stop,))
    hog.start()
    lat = []
    for _ in range(samples):
        t0 = time.perf_counter()
        time.sleep(0.001)                                   # ask to wake after 1 ms
        lat.append((time.perf_counter() - t0 - 0.001) * 1000)
    stop.set()
    hog.join()
    sys.setswitchinterval(0.005)
    return statistics.median(lat)

print(sleep_overshoot_ms(0.005), sleep_overshoot_ms(0.0005))
```

| *Measured*: `sleep(1 ms)` overshoot, median | ms |
|---|---|
| no other thread | 0.26 |
| CPU-bound thread running, switch interval 5 ms (default) | 6.55 |
| CPU-bound thread running, switch interval 0.5 ms | 0.92 |

A lower interval gives better latency for I/O threads, but more switching overhead for CPU threads. The real fix is to keep CPU-bound work out of latency-sensitive processes (§7).

## 4. Experiment: what threads speed up

```python
import hashlib
import os
import time
import zlib
from collections.abc import Callable
from concurrent.futures import InterpreterPoolExecutor, ThreadPoolExecutor

def cpu_work(n: int) -> int:                 # pure Python: holds the GIL
    total = 0
    for i in range(n):
        total += i * i
    return total

def io_work(_: int) -> None:                 # blocking wait: releases the GIL
    time.sleep(0.5)

DATA = os.urandom(64 * 1024 * 1024)

def hash_work(_: int) -> str:                # C code that releases the GIL
    return hashlib.sha256(DATA).hexdigest()

def zlib_work(_: int) -> int:
    return len(zlib.compress(DATA[: 16 * 1024 * 1024], 6))

def timed(label: str, run: Callable[[], object]) -> None:
    start = time.perf_counter()
    run()
    print(f"{label:<32} {time.perf_counter() - start:5.2f} s")

def compare(label: str, fn: Callable[[int], object], arg: int) -> None:
    timed(f"{label} sequential x4", lambda: [fn(arg) for _ in range(4)])
    with ThreadPoolExecutor(4) as ex:
        timed(f"{label} 4 threads", lambda: list(ex.map(fn, [arg] * 4)))

if __name__ == "__main__":
    compare("cpu", cpu_work, 10_000_000)
    with InterpreterPoolExecutor(4) as ex:
        timed("cpu 4 subinterpreters", lambda: list(ex.map(cpu_work, [10_000_000] * 4)))
    compare("sleep", io_work, 0)
    compare("sha256 64 MiB", hash_work, 0)
    compare("zlib 16 MiB", zlib_work, 0)
```

| *Measured* (4 tasks) | sequential | 4 threads | speedup |
|---|---|---|---|
| pure-Python loop | 1.97 s | 2.00 s | **1.0×** (GIL-bound) |
| pure-Python loop, 4 subinterpreters | 1.97 s | 0.55 s | **3.6×** (one GIL each) |
| `time.sleep(0.5)` | 2.01 s | 0.51 s | **3.9×** (GIL released while waiting) |
| `hashlib.sha256` on 64 MiB | 0.14 s | 0.03 s | **4.7×** (GIL released in C) |
| `zlib.compress` on 16 MiB | 1.14 s | 0.30 s | **3.8×** (GIL released in C) |

`ProcessPoolExecutor` scales the pure-Python loop like subinterpreters, at the cost of process startup and pickling. It isn't measured here because the sandbox this ran in blocks process pools.

## 5. Who releases the GIL

| Releases it (parallel in threads) | Holds it (serialized) |
|---|---|
| `time.sleep`, `select`, `socket` send/recv/connect, file `read`/`write` | any pure-Python code |
| `subprocess` waits, `Queue.get`/`Lock.acquire` while blocked | `json`, `re`, `csv`, `struct` (C, but don't release) |
| `hashlib` on buffers ≥ 2048 bytes, `zlib`, `bz2`, `lzma` | `hashlib` on small buffers |
| `sqlite3` while SQLite executes | dict/list/str operations |
| many NumPy ops on large arrays, Polars, DuckDB, PyTorch kernels | NumPy on tiny arrays / `dtype=object` |
| `ctypes.CDLL` foreign calls | `ctypes.PyDLL` foreign calls |

The small-buffer case, *measured*: 300k × `sha256(1 KiB)` takes 0.80 s sequential and 0.80 s on 4 threads. The work is too small for the C code to release the GIL, so there is no speedup.

```python
import hashlib
import os
from concurrent.futures import ThreadPoolExecutor

SMALL = os.urandom(1024)

def small_hashes(_: int) -> None:
    for _ in range(300_000):
        hashlib.sha256(SMALL).digest()       # < 2048 bytes: GIL held for the whole call

with ThreadPoolExecutor(4) as ex:            # no faster than a plain loop
    list(ex.map(small_hashes, range(4)))
```

Rule: batch work into large chunks before handing it to C code, so the GIL release pays off.

## 6. The GIL is not thread safety

Read-modify-write sequences can interleave whenever a hand-off point (§3) or a blocking call falls between the read and the write.

```python
import threading
import time

def run(n_threads: int, target) -> None:
    threads = [threading.Thread(target=target) for _ in range(n_threads)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()

# 1. plain attribute: no hand-off point inside `+=` -> happens to work on the GIL build
class Plain:
    def __init__(self) -> None:
        self.balance = 0

plain = Plain()

def deposit_plain() -> None:
    for _ in range(200_000):
        plain.balance += 1

run(8, deposit_plain)

# 2. same `+=` through a property: Python-level calls add RESUME hand-off points
class Audited:
    def __init__(self) -> None:
        self._balance = 0

    @property
    def balance(self) -> int:
        return self._balance

    @balance.setter
    def balance(self, value: int) -> None:
        self._balance = value

audited = Audited()

def deposit() -> None:
    for _ in range(200_000):
        audited.balance += 1

run(8, deposit)

# 3. explicit gap between read and write
stock = {"sku-1": 0}

def restock() -> None:
    for _ in range(20_000):
        current = stock["sku-1"]
        time.sleep(0)                  # any blocking call, log line, or DB query
        stock["sku-1"] = current + 1

run(8, restock)
print(plain.balance, audited.balance, stock["sku-1"])
```

| *Measured* (8 threads, two runs) | expected | got |
|---|---|---|
| `obj.balance += 1`, plain attribute | 1,600,000 | 1,600,000 both runs (luck of where hand-off points are) |
| `obj.balance += 1`, via a property | 1,600,000 | 962,717 / 1,057,039 (~35–40% lost, varies) |
| read, `sleep(0)`, write | 160,000 | 20,044 / 20,000 (~87% lost) |

Case 1 working is an implementation detail. It breaks if the class gains a property or `__setattr__`, under a different CPython version, and on the free-threaded build (§9). Protect every invariant that spans more than one operation:

```python
import threading

class Inventory:
    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._stock: dict[str, int] = {}

    def restock(self, sku: str, qty: int) -> None:
        with self._lock:                                   # read + write as one unit
            self._stock[sku] = self._stock.get(sku, 0) + qty

    def reserve(self, sku: str, qty: int) -> bool:
        with self._lock:                                   # check-then-act as one unit
            if self._stock.get(sku, 0) < qty:
                return False
            self._stock[sku] -= qty
            return True
```

*Measured*: the read/`sleep(0)`/write loop with `with lock:` around it gives 160,000 / 160,000.

What is safe to share without your own lock, on both builds:

| Operation | Why |
|---|---|
| single `list.append`, `dict[k] = v`, `deque.append`/`popleft`, `set.add` | one internally synchronized operation |
| `queue.Queue`, `asyncio.Queue` (within its loop), `threading.Event` | designed for cross-thread use |
| reading an immutable object (`str`, `tuple`, `frozendict`, frozen dataclass) | nothing changes |

*Measured*: 8 threads × 100k `list.append` give 800,000 items. Anything of the form "if X then change X" needs a lock, a queue, or a single atomic operation.

## 7. Getting parallelism: pick by workload

| Workload | Tool | GIL story |
|---|---|---|
| many network/disk waits | `asyncio` or threads | waits release the GIL; one core is enough |
| blocking SDKs (boto3, `requests`, DB drivers) | `ThreadPoolExecutor` / `asyncio.to_thread` | released during I/O |
| CPU-bound pure Python, robust isolation | `ProcessPoolExecutor` | one GIL per process; pickling cost |
| CPU-bound pure Python, lighter than processes | `InterpreterPoolExecutor` (3.14+) | one GIL per interpreter; args/results are pickled |
| CPU-bound numeric | NumPy / Polars / DuckDB | C/Rust code releases the GIL and is vectorized |
| CPU-bound, shared mutable state in threads | free-threaded `python3.15t` | no GIL; deps must support it |
| hot loop you own | Rust/PyO3, Cython, C extension releasing the GIL | release around pure native work |

```python
# subinterpreters: same API as other executors; function must be importable (module level)
from concurrent.futures import InterpreterPoolExecutor

def score(doc: str) -> int:
    return sum(len(w) for w in doc.split() if w.isalpha())

if __name__ == "__main__":
    docs = ["the quick brown fox " * 50_000] * 8
    with InterpreterPoolExecutor(max_workers=8) as pool:
        print(sum(pool.map(score, docs)))
```

```python
# low-level API (3.14+): one isolated interpreter, explicit calls
from concurrent import interpreters

interp = interpreters.create()
interp.exec("import math; print(math.factorial(20))")   # runs inside the subinterpreter
print(interp.call(pow, 2, 10))                          # 1024
interp.close()
```

```python
# processes: the classic route; shares nothing, survives a crashing worker
# (score and docs as in the subinterpreter example above)
from concurrent.futures import ProcessPoolExecutor
import multiprocessing as mp

if __name__ == "__main__":
    with ProcessPoolExecutor(mp_context=mp.get_context("spawn")) as pool:
        print(sum(pool.map(score, docs, chunksize=2)))
```

Subinterpreters vs processes: subinterpreters start faster and use less memory. But many C extensions can't be imported into a subinterpreter yet, and globals aren't shared (each interpreter imports modules separately). Processes work with everything.

## 8. Native code that releases the GIL

C extension: release the GIL around work that doesn't touch Python objects.

```c
static PyObject *
checksum(PyObject *self, PyObject *arg)
{
    Py_buffer view;
    if (PyObject_GetBuffer(arg, &view, PyBUF_SIMPLE) < 0)
        return NULL;
    uint64_t h;
    Py_BEGIN_ALLOW_THREADS                    /* other threads run Python now */
    h = fnv1a(view.buf, view.len);            /* pure C: no Python API calls here */
    Py_END_ALLOW_THREADS                      /* re-acquire before touching objects */
    PyBuffer_Release(&view);
    return PyLong_FromUnsignedLongLong(h);
}
```

- Rust/PyO3: wrap pure-Rust work in `py.allow_threads(|| ...)` (renamed `py.detach` in newer PyO3). Example in the Performance guide §16.
- Cython: `with nogil:` blocks around typed C code.
- ctypes: `ctypes.CDLL` releases the GIL during each foreign call. `ctypes.PyDLL` keeps it (use it for functions that call back into the Python C API).

Rule: never touch a Python object, call the C API, or raise a Python exception while the GIL is released.

## 9. Free-threaded Python (3.15t)

The free-threaded build ([PEP 703](https://peps.python.org/pep-0703/)) is a separate interpreter binary with no GIL. It has been officially supported since 3.14 and is still an opt-in build in 3.15.

```bash
uv python install 3.15t
uv run --python 3.15t python -c "import sys; print(sys._is_gil_enabled())"   # False
uv venv --python 3.15t .venv-ft
```

The §4 CPU loop on 4 threads then scales roughly like the subinterpreter row. I couldn't measure that here because no 3.15t build was installed.

What changed inside, so that removing the GIL stays safe:

| Mechanism | Purpose |
|---|---|
| biased reference counting | the owning thread updates counts cheaply; other threads use atomics |
| immortal objects (`None`, small ints, interned strings) | no refcount traffic on hot shared objects |
| per-object locks in `list`, `dict`, `set`, ... | single operations stay safe (§6 table still holds) |
| thread-safe allocator (mimalloc) | parallel allocation without a global lock |

Controls:

```bash
python3.15t -X gil=1 app.py            # re-enable the GIL on a free-threaded build
PYTHON_GIL=0 python3.15t app.py        # force it off even if an extension asks for it (risky)
python3.15 -X gil=0 -c pass            # default build -> "Fatal Python error: ... not supported by this build" (measured)
```

C extensions must declare free-threading support (`Py_mod_gil = Py_MOD_GIL_NOT_USED`). Importing one that doesn't re-enables the GIL for the whole process, with a `RuntimeWarning`. Check after importing your dependencies:

```python
import sys

import numpy, orjson, psycopg   # your real dependency set

if sys._is_gil_enabled():
    raise SystemExit("an extension re-enabled the GIL; check the import warnings")
```

Trade-offs:
- Single-threaded code runs somewhat slower than on the default build.
- Memory use is higher.
- Code that only worked thanks to the GIL's hand-off points (§6 case 1) now races.
- Iterating a container while another thread mutates it won't crash, but can see any mix of old and new items.

Adopt it when profiling shows threads blocked on the GIL (§10) and your dependencies publish `cp315t` wheels.

## 10. Diagnosing GIL contention

```bash
# 3.15 sampling profiler: compare where threads are vs who holds the GIL
python -m profiling.sampling run -a --mode wall --flamegraph -o wall.html app.py
python -m profiling.sampling run -a --mode gil  --flamegraph -o gil.html app.py
python -m profiling.sampling run -a --mode cpu  app.py
```

| Observation | Meaning | Action |
|---|---|---|
| wall ≫ cpu for all threads | I/O-bound | asyncio/threads are fine; GIL isn't the problem |
| cpu ≈ wall, adding threads doesn't help | GIL-bound Python | processes, subinterpreters, NumPy, or 3.15t |
| one thread dominates `--mode gil` | it starves the others | move it to a process, or batch it into C calls |
| latency spikes ≈ 5 ms multiples | switch-interval waits (§3) | isolate CPU work; tune `sys.setswitchinterval` only as a stopgap |

Quick check without tools: run the job with 1 thread and with N threads. Same wall time means it's GIL-bound.

## 11. Myths

| Myth | Reality |
|---|---|
| "Python can't do parallelism" | threads overlap I/O and GIL-releasing C code; processes, subinterpreters and 3.15t run Python in parallel |
| "The GIL makes my code thread-safe" | it protects the interpreter, not your invariants (§6) |
| "`x += 1` is atomic" | it's several bytecodes; it only looks atomic on the GIL build when no hand-off point falls inside |
| "asyncio avoids the GIL" | asyncio is single-threaded; CPU work blocks the loop either way |
| "Threads are useless for CPU work" | useful when the CPU work is in GIL-releasing C (hashing, compression, NumPy) |
| "Removing the GIL makes everything faster" | single-thread code gets slower; only parallel CPU-bound threads gain |
| "Multiprocessing is always the answer" | pickling and startup costs; subinterpreters or vectorized libraries are often better |

## 12. Cheat sheet

```text
CHECK
sys._is_gil_enabled()                         True on default build, False on 3.15t (unless re-enabled)
sysconfig.get_config_var("Py_GIL_DISABLED")   1 on free-threaded builds
sys.getswitchinterval() / setswitchinterval() 5 ms default hand-off request interval

DECIDE
I/O-bound                 -> asyncio / threads
blocking SDK              -> ThreadPoolExecutor, asyncio.to_thread
CPU-bound Python          -> ProcessPoolExecutor | InterpreterPoolExecutor | python3.15t threads
CPU-bound numeric         -> NumPy / Polars / DuckDB (release the GIL internally)
hot loop you own          -> Rust/PyO3 allow_threads | Cython nogil | C Py_BEGIN_ALLOW_THREADS

SAFETY
lock around every check-then-act / read-modify-write
share via queue.Queue; prefer immutable data (tuple, frozendict, frozen dataclass)
never rely on "it worked under the GIL"

DIAGNOSE
1 thread vs N threads: same time -> GIL-bound
python -m profiling.sampling run -a --mode gil|cpu|wall app.py
```
