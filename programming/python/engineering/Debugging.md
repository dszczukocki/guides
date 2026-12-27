# Python 3 Debugging

Dec 24, 2026

A debugging method, reading tracebacks, `pdb` in depth, attaching to live processes, hangs (threads, asyncio), tracing with `sys.monitoring`, import and environment problems, and `git bisect`. Targets Python 3.15; basics (`breakpoint()`, `LOGLEVEL`) are in the Toolbox guide §8, asyncio basics in Async and Concurrency §15, logging in Logging and Observability, profilers and `tracemalloc` in Performance.

## Contents

- [1. Method](#1-method)
- [2. Reading tracebacks](#2-reading-tracebacks)
  - [Chained exceptions](#chained-exceptions)
  - [Notes and exception groups](#notes-and-exception-groups)
  - [Colors](#colors)
- [3. The `traceback` module](#3-the-traceback-module)
- [4. `-X dev`, warnings and strict modes](#4--x-dev-warnings-and-strict-modes)
- [5. `pdb`](#5-pdb)
  - [Commands](#commands)
  - [Breakpoints](#breakpoints)
  - [Post-mortem](#post-mortem)
  - [`.pdbrc`](#pdbrc)
  - [pytest](#pytest)
- [6. Attaching to a running process (3.14+)](#6-attaching-to-a-running-process-314)
- [7. `faulthandler`: crashes and hangs](#7-faulthandler-crashes-and-hangs)
  - [Hang detection with a watchdog](#hang-detection-with-a-watchdog)
  - [Dump on demand with a signal (POSIX)](#dump-on-demand-with-a-signal-posix)
- [8. Debugging threads and deadlocks](#8-debugging-threads-and-deadlocks)
- [9. Debugging asyncio](#9-debugging-asyncio)
  - [Call graphs (3.14+)](#call-graphs-314)
- [10. Tracing with `sys.monitoring` (PEP 669)](#10-tracing-with-sysmonitoring-pep-669)
  - [Call tracer](#call-tracer)
  - [Tiny line-coverage tool](#tiny-line-coverage-tool)
- [11. `inspect`: live introspection](#11-inspect-live-introspection)
- [12. Debugging imports](#12-debugging-imports)
  - [Shadowing](#shadowing)
  - [Circular imports](#circular-imports)
- [13. Debugging the environment](#13-debugging-the-environment)
- [14. Remote and IDE debugging](#14-remote-and-ide-debugging)
- [15. Memory and performance bugs](#15-memory-and-performance-bugs)
- [16. Logging as a debugging aid](#16-logging-as-a-debugging-aid)
- [17. `git bisect`: find the commit that broke it](#17-git-bisect-find-the-commit-that-broke-it)
- [18. Symptom to tool](#18-symptom-to-tool)
- [19. Cheat sheet](#19-cheat-sheet)

## 1. Method

| Step | Action |
|---|---|
| Reproduce | Get a deterministic failing command; pin inputs, seeds (`PYTHONHASHSEED=0`), time, env vars |
| Minimize | Delete code and data until the failure is the smallest that still fails |
| Hypothesize | Write down one falsifiable claim ("`items` is empty when `parse` is called") |
| Observe | Test the claim with the cheapest probe: `print`/`breakpoint()`/assert, not a rewrite |
| Bisect | Halve the search space: code (comment out), data (first half of input), history (`git bisect`, §17) |
| Fix | Change one thing; explain why the bug could happen, not only that it stopped |
| Lock in | Add a regression test that fails before the fix (Testing Guide) |

```python
# Cheapest probes, in order of effort
x = {"id": 1, "tags": ["new"]}
print(f"{x=}")                    # f"{expr=}" prints source text and value
assert x["tags"] is not None, f"tags missing: {x!r}"   # fail at the first wrong state, not 50 lines later
# breakpoint()                  # inspect everything (§5); PYTHONBREAKPOINT=0 turns it off
```

Rules of thumb:
- Debug the first wrong state, not the last symptom: walk backwards from the crash to where a value first became wrong.
- If you can't explain the behavior, you haven't found the bug yet; a change that "makes it go away" is a guess.
- Heisenbug (vanishes under a debugger/print): suspect timing, threads, or uninitialized/shared state; log instead of pausing.

## 2. Reading tracebacks

Read bottom to top: the last line is the exception, the frame just above it is where it was raised, the first frame is the entry point.

```py
def parse_port(raw: str) -> int:
    return int(raw)

def load(env: dict[str, str]) -> int:
    return parse_port(env["PORT"])

load({"PORT": "80a"})
```

```text
Traceback (most recent call last):
  File "app.py", line 7, in <module>
    load({"PORT": "80a"})
    ~~~~^^^^^^^^^^^^^^^^^
  File "app.py", line 5, in load
    return parse_port(env["PORT"])
           ~~~~~~~~~~^^^^^^^^^^^^^
  File "app.py", line 2, in parse_port
    return int(raw)
           ~~~^^^^^
ValueError: invalid literal for int() with base 10: '80a'
```

`~~~^^^` markers point at the sub-expression that failed: with `a["x"]["y"]` they tell you which subscript raised.

### Chained exceptions

| Form | Attribute | Message | Meaning |
|---|---|---|---|
| `raise New from err` | `__cause__` | "The above exception was the direct cause of..." | Deliberate translation |
| `raise New` inside `except` | `__context__` | "During handling of the above exception, another exception occurred" | Often accidental: a bug in the handler |
| `raise New from None` | `__suppress_context__ = True` | (context hidden) | Hide internals; never hide them while debugging |

```python
import traceback

class ConfigError(Exception): ...

def read_port(raw: str) -> int:
    try:
        return int(raw)
    except ValueError as e:
        raise ConfigError(f"bad PORT {raw!r}") from e

try:
    read_port("80a")
except ConfigError as err:
    print(type(err.__cause__).__name__, "|", err.__cause__)    # ValueError | invalid literal ...
    print(err.__context__ is err.__cause__)                    # True: from e sets both
    print("".join(traceback.format_exception(err)).count("direct cause"))   # 1
```

Walk the full chain when logging or analyzing:

```python
def chain(exc: BaseException | None) -> list[str]:
    out: list[str] = []
    seen: set[int] = set()
    while exc is not None and id(exc) not in seen:    # cycles are possible
        seen.add(id(exc))
        out.append(f"{type(exc).__name__}: {exc}")
        exc = exc.__cause__ or (None if exc.__suppress_context__ else exc.__context__)
    return out

try:
    try:
        {}["k"]
    except KeyError as e:
        raise RuntimeError("lookup failed") from e
except RuntimeError as err:
    print(chain(err))   # ['RuntimeError: lookup failed', "KeyError: 'k'"]
```

### Notes and exception groups

`add_note` attaches context without changing the exception type or message (it shows under the traceback).

```python
import traceback

def process(order_id: int) -> None:
    try:
        1 / 0
    except ZeroDivisionError as e:
        e.add_note(f"while processing order_id={order_id}")
        raise

try:
    process(42)
except ZeroDivisionError as e:
    print(e.__notes__)                       # ['while processing order_id=42']
    traceback.print_exception(e, limit=0)    # note is printed after the exception line
```

`ExceptionGroup` tracebacks are a tree: each sub-exception has its own traceback under `+---` branches.

```python
import traceback

def task(n: int) -> None:
    if n % 2:
        raise ValueError(f"task {n} failed")

errors: list[Exception] = []
for n in range(4):
    try:
        task(n)
    except ValueError as e:
        errors.append(e)

try:
    raise ExceptionGroup("batch", errors)
except* ValueError as eg:
    print(len(eg.exceptions))                # 2
    traceback.print_exception(eg, limit=0)   # tree: 1 | ExceptionGroup: batch (2 sub-exceptions)
```

### Colors

Tracebacks are colored on a TTY (3.13+). Control: `NO_COLOR=1` or `PYTHON_COLORS=0` disables, `PYTHON_COLORS=1` forces (useful in CI logs that render ANSI), `FORCE_COLOR=1` also forces. Unset color when piping to files you will grep.

```bash
PYTHON_COLORS=0 python3 app.py 2> trace.txt     # plain text for grep/log aggregation
```

## 3. The `traceback` module

```python
import traceback
from traceback import TracebackException

def boom() -> None:
    raise KeyError("user_id")

try:
    boom()
except Exception as e:
    text = traceback.format_exc()                       # str of the current exception, for logs
    te = TracebackException.from_exception(e, capture_locals=True)
    print(te.exc_type_str, te.stack[-1].name)           # KeyError boom  (exc_type is deprecated since 3.13)
    print(te.stack[-1].locals)                          # None here (boom has no locals); else {name: repr}
    print("".join(te.format_exception_only()), end="")  # KeyError: 'user_id'
    traceback.print_exc(limit=-1)                       # negative = innermost frame only; limit=1 = outermost
```

- `traceback.print_stack()` prints the current stack: use it to answer "who called me?".
- `capture_locals=True` leaks secrets into logs: never in production without redaction (Secure Coding guide).
- `sys.excepthook` / `threading.excepthook` / `sys.unraisablehook` let you route uncaught errors; see Logging and Observability.

## 4. `-X dev`, warnings and strict modes

`python3 -X dev` (or `PYTHONDEVMODE=1`) turns on cheap runtime checks: debug-level warnings (`ResourceWarning`, `DeprecationWarning` shown), asyncio debug mode, `faulthandler`, memory-allocator debug hooks, and stricter encoding/errors checks.

```bash
python3 -X dev app.py                      # development default for local runs and CI
python3 -W error app.py                    # any warning becomes an exception: traceback points at the culprit
python3 -W error::DeprecationWarning -m pytest   # only deprecations are fatal
python3 -X tracemalloc=10 -X dev app.py    # ResourceWarning shows where the unclosed object was allocated
```

```python
import warnings

def old_api() -> int:
    warnings.warn("old_api is deprecated, use new_api", DeprecationWarning, stacklevel=2)
    return 1

with warnings.catch_warnings():
    warnings.simplefilter("error")         # turn warnings into exceptions locally
    try:
        old_api()
    except DeprecationWarning as w:
        print("caught:", w)
```

`stacklevel=2` reports the *caller's* line, which is what you need to fix. In pytest, configure `filterwarnings = ["error"]` (Testing Guide).

## 5. `pdb`

```python
def apply_discount(price: float, pct: float) -> float:
    breakpoint()           # drops into pdb here; PYTHONBREAKPOINT=0 makes it a no-op
    return price * (1 - pct / 100)
```

| Env value | Effect |
|---|---|
| unset / `pdb.set_trace` | stdlib `pdb` |
| `0` | `breakpoint()` does nothing (safe default for CI/prod) |
| `ipdb.set_trace` | any importable `module.callable`, e.g. `pudb.set_trace` |

### Commands

| Command | Meaning |
|---|---|
| `l` / `ll` | list source around the line / whole current function |
| `n` | next line (step over calls) |
| `s` | step into the call |
| `r` | run until the current function returns |
| `c` | continue to next breakpoint |
| `unt [N]` | run until a line greater than current (exits loops), or line N |
| `j N` | jump to line N (current frame, bottom frame only) |
| `w` | where: print the stack, `>` marks current frame |
| `u` / `d` | move up / down the stack (inspect callers' locals) |
| `a` | print arguments of the current function |
| `p expr` / `pp expr` | print / pretty-print |
| `display expr` | re-evaluate and show `expr` whenever it changes at a stop; `undisplay` removes |
| `interact` | open a full REPL with current locals and globals |
| `!stmt` | execute a statement (needed if it starts with a pdb command name, e.g. `!n = 5`) |
| `retval` | value returned by the last `r` |
| `q` | quit (raises `BdbQuit`) |
| `h [cmd]` | help |

### Breakpoints

| Command | Meaning |
|---|---|
| `b` | list breakpoints |
| `b 42` / `b file.py:42` / `b func` | set by line / file:line / function |
| `b 42, qty > 100` | conditional breakpoint |
| `tbreak 42` | temporary: removed after the first hit |
| `condition 1 qty > 100` | add/change condition on breakpoint 1 (empty clears it) |
| `ignore 1 50` | skip the next 50 hits of breakpoint 1 |
| `commands 1` | attach commands to breakpoint 1 (end with `end`) |
| `disable 1` / `enable 1` / `clear 1` | disable / enable / delete |

A session that stops in a loop only for the interesting item, prints, and continues without stopping:

```text
(Pdb) b orders.py:31, order.total > 10_000
Breakpoint 1 at orders.py:31
(Pdb) commands 1
(com) silent
(com) print(f"big order {order.id}: {order.total}")
(com) bt
(com) continue
(com) end
(Pdb) c
```

Useful moves: `u` then `pp locals()` to see the caller's state; `p type(x), len(x)`; `interact` to try a fix expression (exit with Ctrl-D, return to pdb); `!x = fixed_value` then `c` to test a hypothesis without editing code.

### Post-mortem

```bash
python3 -m pdb -c continue app.py     # run; on an uncaught exception pdb opens at the failing frame
python3 -m pdb -m mypkg.cli --flag    # debug a module, args after the module name
python3 -m pdb -c 'until 120' app.py  # run up to line 120, then stop
```

```python
import pdb
import sys

def main() -> None:
    try:
        run()
    except Exception:
        pdb.post_mortem(sys.exc_info()[2])   # inspect the frame where it blew up
        raise

def run() -> None: ...
```

In the REPL, `import pdb; pdb.pm()` opens the debugger on the last traceback (`sys.last_exc`).

### `.pdbrc`

Read from `~/.pdbrc` then `./.pdbrc` at startup. One command per line; aliases make it ergonomic:

```text
# ~/.pdbrc
alias pl pp locals()
alias pt p type(%1), len(%1)
alias ps pp %1.__dict__
```

### pytest

```bash
python3 -m pytest --pdb                      # open pdb on each failure (post-mortem)
python3 -m pytest --pdb -x                   # ...and stop at the first
python3 -m pytest --trace tests/test_a.py    # break at the start of every test
python3 -m pytest --pdbcls=IPython.terminal.debugger:TerminalPdb --pdb   # alternative debugger class
python3 -m pytest -s -k test_name            # -s: don't capture stdout so breakpoint() works smoothly
python3 -m pytest -l --tb=long               # show locals in tracebacks
```

## 6. Attaching to a running process (3.14+)

Python 3.14 added a safe external-debugger interface (PEP 768): the debugger asks the target to run a script at the next safe point. No restart, no pre-installed hook. Needs the same user (or root); on Linux `ptrace_scope` / macOS entitlements may restrict it, and it is disabled by `-X disable-remote-debug`, `PYTHON_DISABLE_REMOTE_DEBUG=1` or a `--without-remote-debug` build.

```bash
python3 -m pdb -p 12345                       # interactive pdb session inside the live process (flag verified: -p pid)
python3 -m profiling.sampling dump 12345      # one-shot stack dump of the main thread
python3 -m profiling.sampling dump -a 12345   # all threads
python3 -m profiling.sampling dump -a --native 12345   # include <native> frames to see C calls
python3 -m profiling.sampling dump --blocking -a 12345 # stop the process while sampling: consistent snapshot
python3 -m asyncio ps 12345                   # table of pending asyncio tasks
python3 -m asyncio pstree 12345               # task await-tree (find who waits on whom)
```

All of these were checked with `--help` locally; attaching was **not** executed (sandbox blocks it). `--retries N` on `asyncio ps/pstree` retries transient attach errors.

`sys.remote_exec(pid, script_path)` is the primitive underneath: it schedules a Python file to execute in the target.

```python
import sys

print(hasattr(sys, "remote_exec"))   # True on 3.14+
# sys.remote_exec(pid, "/tmp/dump_stacks.py")   # runs the file inside process `pid`; no output is returned
```

For production containers, attach from inside the same PID namespace and grant `SYS_PTRACE` (Docker/Kubernetes: ephemeral debug container with `--target`).

## 7. `faulthandler`: crashes and hangs

`faulthandler` prints Python tracebacks of all threads on fatal signals (SIGSEGV, SIGFPE, SIGABRT, SIGBUS, SIGILL) and on demand. It works even when the interpreter is wedged in C. Enabled automatically by `-X dev` and `-X faulthandler` / `PYTHONFAULTHANDLER=1`.

```bash
python3 -X faulthandler app.py          # same as PYTHONFAULTHANDLER=1
python3 -c "import ctypes; ctypes.string_at(0)"   # segfault: with -X faulthandler you get 'Fatal Python error' + Python stack
```

### Hang detection with a watchdog

```python
import faulthandler
import sys
import time

faulthandler.dump_traceback_later(0.5, exit=False, file=sys.stderr)   # after 0.5 s dump all threads' stacks
time.sleep(1)                                                         # the "hang"
faulthandler.cancel_dump_traceback_later()
```

In a service: `dump_traceback_later(30, repeat=True)` at the start of each unit of work and `cancel_dump_traceback_later()` at the end: anything slower than 30 s dumps stacks (add `exit=True` to kill a stuck CI job with evidence).

### Dump on demand with a signal (POSIX)

```python
import faulthandler
import os
import signal
import sys

faulthandler.register(signal.SIGUSR1, file=sys.stderr, all_threads=True, chain=False)
os.kill(os.getpid(), signal.SIGUSR1)       # in real life: `kill -USR1 <pid>` from another shell
```

Add this at the entry point of long-running workers: `kill -USR1 PID` then shows exactly where every thread is, without attaching. Windows has no `register`; use `dump_traceback_later`.

`faulthandler.dump_c_stack()` also exists (3.14+) to include the C-level stack when the hang is inside an extension.

## 8. Debugging threads and deadlocks

```python
import sys
import threading
import time
import traceback

def snapshot() -> str:
    names = {t.ident: t.name for t in threading.enumerate()}
    parts: list[str] = []
    for tid, frame in sys._current_frames().items():
        parts.append(f"--- {names.get(tid, '?')} ({tid})")
        parts.append("".join(traceback.format_stack(frame)).rstrip())
    return "\n".join(parts)

a, b = threading.Lock(), threading.Lock()
ready = threading.Barrier(3)       # two workers + main

def worker(first: threading.Lock, second: threading.Lock) -> None:
    with first:
        ready.wait()                       # both hold their first lock...
        second.acquire(timeout=0.5)        # ...and wait for the other's: classic lock-order deadlock

t1 = threading.Thread(target=worker, args=(a, b), name="w1")
t2 = threading.Thread(target=worker, args=(b, a), name="w2")
t1.start(); t2.start()
ready.wait()
time.sleep(0.1)                           # let both reach acquire
print(snapshot().count("second.acquire"))   # 2: both threads parked on acquire (timeout used so the demo ends)
t1.join(); t2.join()
```

How to read it: threads sitting in `lock.acquire` / `queue.get` / `Condition.wait` + a cycle of who-holds-what = deadlock. Fix by a global lock ordering, one lock, or `acquire(timeout=)` with an error path.

- `threading.excepthook` captures exceptions that die silently in threads (otherwise only a stderr line); a `ThreadPoolExecutor` future swallows them until `.result()`.
- Name every thread (`Thread(name=...)`) and pool (`thread_name_prefix=`): stack dumps become readable.
- On the free-threaded build, data races appear that the GIL hid; see the GIL guide, and run suspicious tests many times (`pytest --count`, `pytest-repeat`) or under `-X dev`.

## 9. Debugging asyncio

Basics are in Async and Concurrency §15; the extras:

```bash
PYTHONASYNCIODEBUG=1 python3 app.py     # or python3 -X dev app.py
```

Debug mode logs callbacks/tasks that block the loop >100 ms (`loop.slow_callback_duration`), reports non-threadsafe calls from the wrong thread, and records creation tracebacks for "never retrieved" errors.

```python
import asyncio
import warnings

async def fetch() -> int:
    await asyncio.sleep(0)
    return 1

async def main() -> None:
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter("always")
        fetch()                              # BUG: missing await: coroutine never runs
        import gc; gc.collect()
    print(w[0].category.__name__, "|", w[0].message)
    # RuntimeWarning | coroutine 'fetch' was never awaited

asyncio.run(main())
```

`RuntimeWarning: coroutine ... was never awaited` is always a bug. Likewise `Task exception was never retrieved`: keep references to tasks and `await` them (or use `asyncio.TaskGroup`).

### Call graphs (3.14+)

`asyncio.print_call_graph()` prints the *await chain* of the current task: who is awaiting whom, which `traceback` cannot show for suspended tasks.

```python
import asyncio

async def leaf() -> None:
    asyncio.print_call_graph()     # signature: (future=None, /, *, file=None, depth=1, limit=None)
    await asyncio.sleep(0)

async def middle() -> None:
    await leaf()

async def main() -> None:
    async with asyncio.TaskGroup() as tg:
        tg.create_task(middle(), name="middle-task")

asyncio.run(main())
```

```python
import asyncio

async def main() -> None:
    async def waiter(ev: asyncio.Event) -> None:
        await ev.wait()

    ev = asyncio.Event()
    t = asyncio.create_task(waiter(ev), name="waiter")
    await asyncio.sleep(0)
    graph = asyncio.capture_call_graph(t)      # structured: FutureCallGraph | None (None if the future is done)
    assert graph is not None
    print([e.frame.f_code.co_name for e in graph.call_stack])   # ['wait', 'waiter'], innermost first
    print([a.future for a in graph.awaited_by] or "root task")
    ev.set()
    await t

asyncio.run(main())
```

Stuck process: `python3 -m asyncio pstree PID` gives the same await tree from outside (§6). Typical hang causes: `await` on a future nobody resolves, `queue.get()` with no producer, blocking call in a coroutine (`time.sleep`, `requests.get`; run them via `asyncio.to_thread`), a semaphore/lock never released after an exception.

```python
import asyncio
import time

async def main() -> None:
    asyncio.get_running_loop().slow_callback_duration = 0.05   # warn if a step blocks > 50 ms
    time.sleep(0.1)                              # blocking call inside a coroutine: logged as slow
    await asyncio.sleep(0)

asyncio.run(main(), debug=True)
# Executing <Task pending name='Task-1' coro=<main() running at ...> ...> took 0.105 seconds
```

Enable debug at startup (`debug=True`, `-X dev`, `PYTHONASYNCIODEBUG=1`); calling `loop.set_debug(True)` from inside the already-running step did not log it (*measured*).

## 10. Tracing with `sys.monitoring` (PEP 669)

Low-overhead event API (3.12+) replacing most `sys.settrace` uses: debuggers, coverage, profilers. You claim a *tool id*, subscribe to events, and return `sys.monitoring.DISABLE` from a callback to switch that location off (zero cost afterwards).

| Event | Fires on | Callback args |
|---|---|---|
| `PY_START` / `PY_RETURN` | function entry / return | `(code, instruction_offset[, retval])` |
| `LINE` | new source line | `(code, line_number)` |
| `CALL` | any call | `(code, offset, callable, arg0)` |
| `RAISE` / `EXCEPTION_HANDLED` | exception raised / caught | `(code, offset, exc)` |
| `BRANCH_LEFT` / `BRANCH_RIGHT` | conditional branch taken | `(code, offset, dest)` |

IDs: `DEBUGGER_ID` (0), `COVERAGE_ID` (1), `PROFILER_ID` (2), `OPTIMIZER_ID` (5); use 3-4 for your own tool.

### Call tracer

```python
import sys
from types import CodeType

mon = sys.monitoring
TOOL = mon.PROFILER_ID

calls: list[str] = []

def on_start(code: CodeType, offset: int) -> None:
    if code.co_filename == __file__:                      # only our own code
        calls.append(code.co_qualname)

mon.use_tool_id(TOOL, "call-tracer")
mon.register_callback(TOOL, mon.events.PY_START, on_start)
mon.set_events(TOOL, mon.events.PY_START)

def b() -> int: return 1
def a() -> int: return b() + b()
a()

mon.set_events(TOOL, mon.events.NO_EVENTS)
mon.free_tool_id(TOOL)
print(calls)        # ['a', 'b', 'b']
```

### Tiny line-coverage tool

```python
import sys
from collections import defaultdict
from types import CodeType

mon = sys.monitoring
TOOL = mon.COVERAGE_ID
hits: dict[str, set[int]] = defaultdict(set)

def on_line(code: CodeType, line: int) -> object:
    hits[code.co_filename].add(line)
    return mon.DISABLE            # each line reports once; afterwards it costs nothing

def classify(n: int) -> str:
    if n < 0:
        return "neg"              # never executed below
    return "pos"

mon.use_tool_id(TOOL, "mini-cov")
mon.register_callback(TOOL, mon.events.LINE, on_line)
mon.set_events(TOOL, mon.events.LINE)

classify(5)

mon.set_events(TOOL, mon.events.NO_EVENTS)
mon.free_tool_id(TOOL)

lines = sorted(hits[__file__])
print(lines[-3:])                 # includes the 'return "pos"' line, not the 'return "neg"' line
```

Why `DISABLE` matters: it is what makes monitoring-based coverage fast. Only one tool may own an id; `use_tool_id` raises `ValueError` if taken (e.g. a debugger is attached). `sys.settrace` / `sys.setprofile` still work, but are slower and global to a thread; use them only for old tooling.

## 11. `inspect`: live introspection

```python
import inspect
from dataclasses import dataclass

@dataclass(slots=True)
class Order:
    id: int
    total: float = 0.0

    def apply(self, pct: float) -> float:
        """Return discounted total."""
        return self.total * (1 - pct / 100)

print(inspect.signature(Order))                          # (id: int, total: float = 0.0) -> None
print(inspect.signature(Order.apply))                    # (self, pct: float) -> float
print(inspect.getsource(Order.apply))                    # source text (also works in a pdb session)
print(inspect.getsourcefile(Order), inspect.getsourcelines(Order.apply)[1])   # file, first line
print([n for n, _ in inspect.getmembers(Order, inspect.isfunction) if not n.startswith("_")])   # ['apply']
print(inspect.getdoc(Order.apply))                       # Return discounted total.
```

```python
import inspect

def who_called_me() -> str:
    caller = inspect.stack()[1]                      # FrameInfo(frame, filename, lineno, function, ...)
    return f"{caller.function} at {caller.filename.rsplit('/', 1)[-1]}:{caller.lineno}"

def handler() -> str:
    return who_called_me()

print(handler())      # handler at <file>:<line>
```

- `inspect.stack()` reads source for every frame (slow); use `inspect.currentframe()` + `f_back` or `sys._getframe(1)` in hot paths.
- `inspect.getsource` fails for REPL/`exec` code and C builtins: use `dis.dis(obj)` or `help(obj)`.
- `inspect.getattr_static(obj, "x")` reads an attribute without triggering `__getattr__`/descriptors/properties, so inspecting a broken object has no side effects.
- `vars(obj)`, `dir(obj)`, `type(obj).__mro__` answer "what is this thing and where does that attribute come from".

## 12. Debugging imports

```bash
python3 -c "import yaml; print(yaml.__file__, yaml.__version__)"   # which copy was imported?
python3 -v -c "import json" 2>&1 | head                            # verbose import trace: every file tried/loaded
python3 -X importtime -c "import json" 2> import.log               # per-module self/cumulative import time (µs)
sort -t'|' -k2 -n import.log | tail -5                             # slowest by cumulative time
python3 -c "import importlib.util as u; print(u.find_spec('requests'))"   # where *would* it load from, without importing
```

### Shadowing

Naming your file `random.py`, `json.py`, `email.py`, `types.py` or a package `test`, `logging` makes it win over the stdlib, because the script directory is first in `sys.path`. Symptoms: `AttributeError: partially initialized module 'random' has no attribute 'randint' (most likely due to a circular import)`.

```python
import importlib.util
import sys

def shadowed(name: str) -> str | None:
    """Return the path if `name` resolves outside the stdlib."""
    if name not in sys.stdlib_module_names:
        return None
    spec = importlib.util.find_spec(name)
    origin = spec.origin if spec else None
    return origin if origin and "site-packages" not in origin and not origin.startswith(sys.base_prefix) else None

print(shadowed("json"))     # None unless something shadows it
```

Run with `python3 -I` or `-P` (don't prepend the script dir to `sys.path`; 3.11+) to confirm: if the error disappears, you have a shadowing file. Remove stale `__pycache__` and rename the file.

### Circular imports

```text
ImportError: cannot import name 'User' from partially initialized module 'models' (most likely due to a circular import)
```

Fixes: move the shared type to a third module; import inside the function; under `if TYPE_CHECKING:` for annotations only (annotations are lazy in 3.15, so no quotes needed); or `import models` then use `models.User` at call time.

## 13. Debugging the environment

```bash
which -a python3                         # every python3 on PATH, in order
python3 -m site                          # sys.path, USER_BASE, USER_SITE
python3 -c "import sys; print(sys.executable, sys.prefix, sys.base_prefix, sys.version)"
python3 -m pip --version                 # which Python does this pip belong to?
python3 -m pip list -v | head            # package locations
python3 -m pip check                     # broken dependency pins
python3 -I -c "import sys; print(sys.path)"   # isolated: ignores PYTHON* vars, user site, cwd
env | rg '^PYTHON'                       # PYTHONPATH/PYTHONHOME silently change imports
```

```python
import sys
import sysconfig

in_venv = sys.prefix != sys.base_prefix        # True inside a virtualenv
print(in_venv, sys.executable)
print(sysconfig.get_paths()["purelib"])        # where pip installs pure-Python packages for THIS interpreter
```

| Symptom | Cause | Check |
|---|---|---|
| `ModuleNotFoundError` right after `pip install` | pip and python are different interpreters | `python3 -m pip` instead of `pip`; compare `sys.executable` |
| Old behavior after upgrading | Another copy earlier in `sys.path` | `pkg.__file__`, `pip list -v` |
| Works in shell, fails in IDE/cron/systemd | different interpreter or env | print `sys.executable` and `os.environ` at startup |
| Works from repo root only | relative imports/paths depend on cwd | use `Path(__file__).parent`; install the project (`pip install -e .`) |
| `externally-managed-environment` | system Python protected (PEP 668) | create a venv |

Packaging details: see Packaging and Project Setup.

## 14. Remote and IDE debugging

`debugpy` (the engine behind VS Code, also used by PyCharm-compatible DAP clients) is the standard for debugging inside containers/servers.

```bash
python3 -m pip install debugpy
python3 -m debugpy --listen 127.0.0.1:5678 --wait-for-client app.py        # script waits until IDE attaches
python3 -m debugpy --listen 127.0.0.1:5678 -m uvicorn app.main:app         # modules work too
```

```python
# or start it from code, only when asked
import os

if os.environ.get("DEBUGPY") == "1":
    import debugpy
    debugpy.listen(("127.0.0.1", 5678))   # never 0.0.0.0 on shared hosts: it is remote code execution
    debugpy.wait_for_client()
    debugpy.breakpoint()
```

VS Code: `.vscode/launch.json` with `"type": "debugpy", "request": "attach", "connect": {"host": "127.0.0.1", "port": 5678}` and `pathMappings` (`localRoot` = `${workspaceFolder}`, `remoteRoot` = `/app`).

- Containers: publish the port bound to localhost (`-p 127.0.0.1:5678:5678`), or tunnel with `ssh -L 5678:localhost:5678 host`; set `pathMappings` or breakpoints will not bind.
- PyCharm: "Python Debug Server" run config or attach-to-process; the same `pathMappings` idea (Path mappings field).
- `justMyCode: false` steps into libraries; `true` skips them.
- Multiprocessing/uvicorn `--reload` spawn subprocesses: debugpy follows children (`subProcess: true` default), but disable `--reload` for debugging.
- Web apps: FastAPI/Flask debug mode is not a debugger; never expose Werkzeug's interactive debugger publicly.

## 15. Memory and performance bugs

| Symptom | Tool | Where |
|---|---|---|
| Memory grows | `tracemalloc` snapshots diff; `memray` | Performance guide |
| Slow, unknown hot spot | `cProfile`, `profiling.sampling run`, py-spy-style sampling | Performance guide |
| Slow only in prod | `python3 -m profiling.sampling attach PID` (3.15) | Performance guide |
| Slow import / startup | `-X importtime` (§12) | here |
| Unclosed files/sockets | `-X dev` ResourceWarning + `-X tracemalloc=10` | §4 |
| Reference cycles/leaks | `gc.get_objects()`, `gc.get_referrers(obj)`, `objgraph` | Performance guide |

## 16. Logging as a debugging aid

Structured logs answer "what happened in production" where a debugger can't go. Point of use here: `logging.exception()` records the full traceback, `logger.debug` with lazy `%s` args is free when disabled, and `LOGLEVEL` can flip a service to DEBUG without a redeploy. Full setup (JSON logs, correlation IDs, handlers): Logging and Observability guide.

## 17. `git bisect`: find the commit that broke it

`git bisect` binary-searches history: ~log2(N) test runs for N commits. Make the test a command that exits 0 (good) / 1-124 (bad) / 125 (skip, can't test this commit).

```bash
git bisect start
git bisect bad HEAD                                # current state is broken
git bisect good v2.3.0                             # last known good tag/commit
git bisect run python3 -m pytest -x -q tests/test_orders.py::test_total_with_tax
git bisect log                                     # what was tested
git bisect reset                                   # back to where you were
```

Shortcuts: `git bisect start HEAD v2.3.0` (bad then good), `git bisect start --term-old=fast --term-new=slow` for non-bug questions ("when did it get slow?").

For a failure that isn't a clean test (exit codes, flaky, needs setup), use a script:

```bash
#!/usr/bin/env bash
# bisect_check.sh: exit 0 good, 1 bad, 125 skip
python3 -m pip install -q -e . >/dev/null 2>&1 || exit 125       # can't build this commit: skip
python3 -c "from app import compute; assert compute(10) == 42" 2>/dev/null
```

```bash
git bisect run bash bisect_check.sh
```

Rules: the test file must exist at *every* tested commit (copy it outside the repo, or `git stash`/worktree); make the bad outcome deterministic first (flaky tests give a wrong commit); to bisect a dependency upgrade, bisect the lockfile history the same way.

Also useful: `git log -S'symbol' -- path` (when did this string appear/disappear), `git blame -L 40,60 file.py`, `git log -L :func_name:file.py` (history of one function).

## 18. Symptom to tool

| Symptom | First tool | Then |
|---|---|---|
| Exception with unclear origin | read bottom-up; `__cause__`/`__context__` chain (§2) | `pdb -c continue` post-mortem (§5) |
| Wrong value, no exception | `breakpoint()` + conditional breakpoint (§5) | `assert` at the first wrong state |
| Only fails for some inputs | conditional `b file:line, cond` | shrink the input, bisect data |
| Process hangs | `kill -USR1` with `faulthandler.register` (§7) / `profiling.sampling dump -a PID` (§6) | `asyncio pstree PID` or `snapshot()` for locks (§8, §9) |
| Hang only in CI | `faulthandler.dump_traceback_later(timeout, exit=True)`; `-X dev` | `pytest -o faulthandler_timeout=60` |
| Segfault / abort | `-X faulthandler`; `dump_c_stack()` | suspect C extension / ctypes / mismatched wheels |
| Coroutine never runs | `-X dev`: "never awaited" warning (§9) | `asyncio.print_call_graph()` |
| Event loop stalls | `PYTHONASYNCIODEBUG=1` slow-callback log | move blocking call to `asyncio.to_thread` |
| Silent swallowed error | `sys.monitoring` RAISE tracer (§10) / `-W error` | grep `except Exception: pass` |
| Warning noise hides a real problem | `-W error::DeprecationWarning` (§4) | fix at the `stacklevel` caller |
| Wrong module/version imported | `mod.__file__`, `python3 -v` (§12) | `python3 -I`; check shadowing |
| Works here, fails there | `sys.executable`, `python3 -m site`, env dump (§13) | pin versions; `pip check` |
| Regression, unknown cause | `git bisect run` (§17) | add regression test |
| Heisenbug | logging, not breakpoints; `-X dev`; repeat runs | check threads, shared state, time, ordering |
| Memory growth / slow | Performance guide (§15) | |
| Remote service | `debugpy` (§14) or `pdb -p PID` (§6) | |

## 19. Cheat sheet

```bash
# Run
python3 -X dev app.py                          # warnings, asyncio debug, faulthandler, alloc checks
python3 -W error app.py                        # warnings -> exceptions
python3 -X faulthandler app.py                 # tracebacks on crash
python3 -m pdb -c continue app.py              # post-mortem on uncaught exception
PYTHONBREAKPOINT=0 python3 app.py              # disable every breakpoint()
PYTHON_COLORS=0 python3 app.py                 # no ANSI in tracebacks

# Live process (3.14+; same user, ptrace allowed)
python3 -m pdb -p PID
python3 -m profiling.sampling dump -a PID
python3 -m asyncio pstree PID
kill -USR1 PID                                 # if faulthandler.register(SIGUSR1) was installed

# Tests / history
python3 -m pytest --pdb -x                     # pdb at first failure
python3 -m pytest --trace test_x.py            # pdb at test start
git bisect start HEAD GOOD && git bisect run python3 -m pytest -x -q path::test

# Environment
python3 -c "import m; print(m.__file__)"       # which copy
python3 -m site; which -a python3              # paths and interpreters
python3 -I -X importtime -c "import m"         # isolated import cost
```

```text
pdb:  l ll n s c r unt j w u d a p pp display interact !stmt q
      b [file:]N[, cond]  tbreak  condition N expr  ignore N count  commands N ... end  clear N
```

Checklist:
- Can I reproduce it with one command? Is the input minimal?
- Did I read the whole traceback, including `__cause__`/`__context__` and notes?
- Did I find the first wrong state, not just where it crashed?
- Is it the interpreter/environment I think it is (`sys.executable`, `__file__`)?
- For hangs: did I get stacks of all threads/tasks before killing the process?
- Does a regression test fail without the fix and pass with it?
- Did I remove `breakpoint()`, `print` and debugpy listeners (never bound to `0.0.0.0`) before merging?
