# Python 3 Async and Concurrency

Dec 24, 2026

asyncio with structured concurrency, cancellation, backpressure, and graceful shutdown; threads, processes, free-threaded 3.15t, and subinterpreters. Goes deeper than Scripting Guide §14.

## Contents

- [1. Pick the model](#1-pick-the-model)
- [2. asyncio essentials](#2-asyncio-essentials)
- [3. TaskGroup errors: `except*`](#3-taskgroup-errors-except)
- [4. Timeouts and cancellation](#4-timeouts-and-cancellation)
- [5. Bounded concurrency: HTTP fan-out](#5-bounded-concurrency-http-fan-out)
- [6. Producer / consumer with backpressure](#6-producer--consumer-with-backpressure)
- [7. Blocking code inside async](#7-blocking-code-inside-async)
- [8. Streams: TCP client and server](#8-streams-tcp-client-and-server)
- [9. Graceful shutdown](#9-graceful-shutdown)
- [10. Async iterators and context managers](#10-async-iterators-and-context-managers)
- [11. Bridging sync and async](#11-bridging-sync-and-async)
- [12. Threads](#12-threads)
- [13. Processes](#13-processes)
- [14. Python 3.15: free-threading and subinterpreters](#14-python-315-free-threading-and-subinterpreters)
- [15. Debugging](#15-debugging)
- [16. Pitfalls](#16-pitfalls)

## 1. Pick the model

| Workload | Use | Why |
|---|---|---|
| many network calls, sockets, websockets | `asyncio` | thousands of concurrent waits on one thread |
| blocking I/O libs (boto3, DB drivers, `requests`) | `ThreadPoolExecutor` / `asyncio.to_thread` | the GIL is released while waiting on I/O |
| CPU-bound pure Python | `ProcessPoolExecutor` | one GIL per process |
| CPU-bound, 3.15 | free-threaded `python3.15t` threads, or `InterpreterPoolExecutor` | parallelism without process overhead |
| CPU-bound numeric | NumPy / Polars | they release the GIL internally |

## 2. asyncio essentials

```python
import asyncio

async def fetch(name: str, delay: float) -> str:
    await asyncio.sleep(delay)          # yields to the event loop
    return f"{name} done"

async def main() -> None:
    # sequential: ~3s
    a = await fetch("a", 1)
    b = await fetch("b", 2)

    # concurrent: ~2s; TaskGroup = structured concurrency (3.11+)
    async with asyncio.TaskGroup() as tg:
        t1 = tg.create_task(fetch("a", 1))
        t2 = tg.create_task(fetch("b", 2))
    print(t1.result(), t2.result())     # all tasks are finished when the block exits

asyncio.run(main())                     # creates loop, runs, cancels leftovers, closes loop
```

`gather` vs `TaskGroup`:

```python
# gather: no automatic cancellation of siblings on failure unless you manage it
results = await asyncio.gather(*coros, return_exceptions=True)   # failures as values

# TaskGroup: first failure cancels siblings, errors raised as ExceptionGroup
async with asyncio.TaskGroup() as tg:
    tasks = [tg.create_task(c) for c in coros]
results = [t.result() for t in tasks]
```

## 3. TaskGroup errors: `except*`

```python
import asyncio

async def job(n: int) -> int:
    await asyncio.sleep(n / 10)
    if n == 3:
        raise ValueError(f"bad input {n}")
    if n == 4:
        raise PermissionError("denied")
    return n * n

async def main() -> None:
    try:
        async with asyncio.TaskGroup() as tg:
            for n in range(6):
                tg.create_task(job(n))
    except* ValueError as eg:
        for e in eg.exceptions:
            print("value error:", e)
    except* PermissionError as eg:
        print("permission:", eg.exceptions)

asyncio.run(main())
# n=3 fails first -> remaining tasks cancelled -> "value error: bad input 3"
```

Need "run all, collect failures"? Catch inside each task and return a result object (see §5).

## 4. Timeouts and cancellation

```python
import asyncio

async def main() -> None:
    # deadline for a block (3.11+)
    try:
        async with asyncio.timeout(2):
            await slow_operation()
    except TimeoutError:
        print("gave up after 2s")

    # single awaitable
    result = await asyncio.wait_for(slow_operation(), timeout=2)

    # extend a deadline dynamically
    async with asyncio.timeout(None) as cm:
        cm.reschedule(asyncio.get_running_loop().time() + 5)
        await slow_operation()
```

Cancellation rules:

```python
async def worker(conn) -> None:
    try:
        while True:
            msg = await conn.recv()
            await handle(msg)
    except asyncio.CancelledError:
        await conn.send_goodbye()      # brief cleanup is ok
        raise                          # ALWAYS re-raise; swallowing breaks TaskGroup/timeout
    finally:
        await conn.close()

# `except Exception` does NOT catch CancelledError (it's a BaseException) -> safe
# bare `except:` and `except BaseException:` DO catch it -> re-raise

# protect a critical section from outer cancellation (task keeps running)
await asyncio.shield(commit_transaction())
```

Fire-and-forget tasks need a strong reference or they can be garbage-collected mid-run:

```python
_background: set[asyncio.Task[None]] = set()

def spawn(coro) -> None:
    task = asyncio.create_task(coro)
    _background.add(task)
    task.add_done_callback(_background.discard)
```

## 5. Bounded concurrency: HTTP fan-out

```python
# uv add httpx
import asyncio
from dataclasses import dataclass

import httpx

@dataclass(frozen=True, slots=True)
class Result:
    url: str
    status: int | None = None
    error: str | None = None
    elapsed_ms: float = 0.0

async def fetch(client: httpx.AsyncClient, sem: asyncio.Semaphore, url: str) -> Result:
    async with sem:                                       # at most N in flight
        for attempt in range(3):
            try:
                r = await client.get(url)
                if r.status_code in {429, 502, 503, 504} and attempt < 2:
                    retry_after = float(r.headers.get("Retry-After", 2 ** attempt))
                    await asyncio.sleep(min(retry_after, 30))
                    continue
                return Result(url, r.status_code, elapsed_ms=r.elapsed.total_seconds() * 1000)
            except httpx.TransportError as e:
                if attempt == 2:
                    return Result(url, error=f"{type(e).__name__}: {e}")
                await asyncio.sleep(2 ** attempt)
    raise AssertionError("unreachable")

async def check_urls(urls: list[str], concurrency: int = 20) -> list[Result]:
    sem = asyncio.Semaphore(concurrency)
    limits = httpx.Limits(max_connections=concurrency, max_keepalive_connections=concurrency)
    timeout = httpx.Timeout(10.0, connect=5.0)
    async with httpx.AsyncClient(limits=limits, timeout=timeout, follow_redirects=True,
                                 http2=False) as client:
        async with asyncio.TaskGroup() as tg:
            tasks = [tg.create_task(fetch(client, sem, u)) for u in urls]
    return [t.result() for t in tasks]

if __name__ == "__main__":
    urls = ["https://www.python.org", "https://pypi.org", "https://httpbin.org/status/503"]
    for r in asyncio.run(check_urls(urls)):
        print(f"{r.status or r.error!s:>20}  {r.elapsed_ms:7.0f}ms  {r.url}")
```

Results as they finish (3.13+ `async for`):

```python
async def first_responders(urls: list[str]) -> None:
    async with httpx.AsyncClient() as client:
        sem = asyncio.Semaphore(10)
        async for done in asyncio.as_completed([fetch(client, sem, u) for u in urls]):
            r = await done
            print(r.url, r.status)
```

## 6. Producer / consumer with backpressure

```python
import asyncio
import hashlib
from pathlib import Path

async def producer(root: Path, queue: asyncio.Queue[Path]) -> None:
    for path in root.rglob("*"):
        if path.is_file():
            await queue.put(path)             # blocks when queue is full -> backpressure
    queue.shutdown()                          # 3.13+: consumers drain, then get QueueShutDown

async def consumer(name: str, queue: asyncio.Queue[Path], out: dict[Path, str]) -> None:
    while True:
        try:
            path = await queue.get()
        except asyncio.QueueShutDown:
            return
        digest = await asyncio.to_thread(sha256, path)    # file hashing off the loop
        out[path] = digest

def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

async def hash_tree(root: Path, workers: int = 8) -> dict[Path, str]:
    queue: asyncio.Queue[Path] = asyncio.Queue(maxsize=100)
    out: dict[Path, str] = {}
    async with asyncio.TaskGroup() as tg:
        tg.create_task(producer(root, queue))
        for i in range(workers):
            tg.create_task(consumer(f"w{i}", queue, out))
    return out
```

Before 3.13: put one `None` sentinel per worker, or `await queue.join()` then cancel workers.

## 7. Blocking code inside async

```python
import asyncio
from concurrent.futures import ProcessPoolExecutor

async def main() -> None:
    # blocking I/O (boto3, requests, sqlite3, file ops) -> default thread pool
    data = await asyncio.to_thread(read_big_file, "dump.sql")

    # CPU-bound -> process pool
    loop = asyncio.get_running_loop()
    with ProcessPoolExecutor() as pool:
        scores = await asyncio.gather(
            *(loop.run_in_executor(pool, score_document, doc) for doc in docs)
        )
```

Never call `time.sleep`, `requests.get`, or other long blocking calls directly in a coroutine. They freeze every task. Debug mode (§13) logs slow callbacks.

## 8. Streams: TCP client and server

Authorized-use port check with banner grab (only scan hosts you own or are permitted to test):

```python
import asyncio

async def probe(host: str, port: int, timeout: float = 1.5) -> tuple[int, str] | None:
    try:
        async with asyncio.timeout(timeout):
            reader, writer = await asyncio.open_connection(host, port)
    except (OSError, TimeoutError):
        return None
    banner = ""
    try:
        async with asyncio.timeout(timeout):
            banner = (await reader.read(256)).decode(errors="replace").strip()
    except TimeoutError:
        pass                                    # open but silent (e.g. HTTP waits for us)
    finally:
        writer.close()
        try:
            await writer.wait_closed()
        except OSError:
            pass
    return port, banner

async def scan(host: str, ports: range, concurrency: int = 200) -> list[tuple[int, str]]:
    sem = asyncio.Semaphore(concurrency)

    async def bounded(p: int) -> tuple[int, str] | None:
        async with sem:
            return await probe(host, p)

    async with asyncio.TaskGroup() as tg:
        tasks = [tg.create_task(bounded(p)) for p in ports]
    return sorted(r for t in tasks if (r := t.result()))

if __name__ == "__main__":
    for port, banner in asyncio.run(scan("127.0.0.1", range(1, 1025))):
        print(f"{port:>5}/tcp open  {banner[:60]}")
```

Line-based server with per-client limits:

```python
import asyncio
import logging

log = logging.getLogger("echo")

async def handle(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    peer = writer.get_extra_info("peername")
    log.info("connect %s", peer)
    try:
        while True:
            async with asyncio.timeout(60):              # idle timeout
                line = await reader.readline()
            if not line:
                break
            writer.write(line.upper())
            await writer.drain()                          # respect the client's receive window
    except (TimeoutError, ConnectionResetError):
        pass
    finally:
        writer.close()
        await writer.wait_closed()
        log.info("disconnect %s", peer)

async def main() -> None:
    server = await asyncio.start_server(handle, "127.0.0.1", 8888, limit=64 * 1024)
    async with server:
        await server.serve_forever()

logging.basicConfig(level=logging.INFO)
asyncio.run(main())        # test: nc 127.0.0.1 8888
```

## 9. Graceful shutdown

```python
import asyncio
import signal

async def worker(name: str, stop: asyncio.Event) -> None:
    while not stop.is_set():
        await process_next_batch()
        try:
            async with asyncio.timeout(5):
                await stop.wait()              # sleep 5s, wake early on shutdown
        except TimeoutError:
            pass
    await flush_buffers()                      # finish cleanly

async def main() -> None:
    stop = asyncio.Event()
    loop = asyncio.get_running_loop()
    for sig in (signal.SIGTERM, signal.SIGINT):        # Unix; on Windows rely on KeyboardInterrupt
        loop.add_signal_handler(sig, stop.set)

    async with asyncio.TaskGroup() as tg:
        for i in range(4):
            tg.create_task(worker(f"w{i}", stop))
    print("all workers drained")

asyncio.run(main())
```

Docker/Kubernetes send SIGTERM, then SIGKILL after a grace period (10s / 30s default). Finish within it.

## 10. Async iterators and context managers

```python
from collections.abc import AsyncIterator
from contextlib import aclosing, asynccontextmanager

import httpx

# paginate the GitHub API via Link headers
async def paginate(client: httpx.AsyncClient, url: str) -> AsyncIterator[dict]:
    next_url: str | None = url
    while next_url:
        r = await client.get(next_url, params={"per_page": 100})
        r.raise_for_status()
        for item in r.json():
            yield item
        next_url = r.links.get("next", {}).get("url")

async def recent_repo_names(org: str, limit: int) -> list[str]:
    names: list[str] = []
    async with httpx.AsyncClient(base_url="https://api.github.com") as client:
        # aclosing: generator cleanup runs even when we break early
        async with aclosing(paginate(client, f"/orgs/{org}/repos")) as repos:
            async for repo in repos:
                names.append(repo["full_name"])
                if len(names) >= limit:
                    break
    return names

# app-wide resources (FastAPI lifespan, workers)
@asynccontextmanager
async def lifespan() -> AsyncIterator[dict[str, object]]:
    client = httpx.AsyncClient(timeout=10)
    try:
        yield {"http": client}
    finally:
        await client.aclose()

async def main() -> None:
    async with lifespan() as resources:
        ...
```

## 11. Bridging sync and async

```python
import asyncio
import threading

# sync CLI calling async code several times: reuse one loop
with asyncio.Runner() as runner:
    users = runner.run(fetch_users())
    runner.run(sync_users(users))

# a background event loop thread used from sync code (GUI, Flask, legacy app)
class LoopThread:
    def __init__(self) -> None:
        self.loop = asyncio.new_event_loop()
        self._thread = threading.Thread(target=self.loop.run_forever, daemon=True)
        self._thread.start()

    def run(self, coro, timeout: float | None = None):
        return asyncio.run_coroutine_threadsafe(coro, self.loop).result(timeout)

    def stop(self) -> None:
        self.loop.call_soon_threadsafe(self.loop.stop)
        self._thread.join()
        self.loop.close()

bg = LoopThread()
print(bg.run(asyncio.sleep(0.1, result="ok")))
bg.stop()

# from another thread, schedule a plain callback on the loop
# loop.call_soon_threadsafe(queue.put_nowait, item)
```

## 12. Threads

```python
import threading
from concurrent.futures import ThreadPoolExecutor, as_completed

import boto3   # blocking SDK -> threads are the right tool

s3 = boto3.client("s3")          # boto3 clients are thread-safe; resources/sessions are not

def download(bucket: str, key: str, dest: str) -> str:
    s3.download_file(bucket, key, dest)
    return key

keys = [...]
with ThreadPoolExecutor(max_workers=16, thread_name_prefix="s3") as pool:
    futures = {pool.submit(download, "my-bucket", k, f"/tmp/{k.replace('/', '_')}"): k
               for k in keys}
    for fut in as_completed(futures):
        try:
            print("ok", fut.result())
        except Exception as e:
            print("failed", futures[fut], e)
```

Shared state: the GIL doesn't make `count += 1` atomic.

```python
import queue
import threading

class Counter:
    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._value = 0

    def incr(self) -> int:
        with self._lock:
            self._value += 1
            return self._value

# thread-safe handoff: queue.Queue (3.13+: shutdown() like asyncio.Queue)
jobs: queue.Queue[str] = queue.Queue(maxsize=1000)

def consumer() -> None:
    while True:
        try:
            item = jobs.get()
        except queue.ShutDown:
            return
        process(item)

# per-thread objects (e.g. requests.Session, DB connections)
local = threading.local()
def session():
    if not hasattr(local, "s"):
        import requests
        local.s = requests.Session()
    return local.s
```

Other primitives: `Event` (signal), `Semaphore` (limit), `Barrier` (sync start), `Condition` (wait for state), `RLock` (re-entrant).

## 13. Processes

```python
import hashlib
import multiprocessing as mp
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

def file_sha256(path: Path) -> tuple[Path, str]:      # top-level: must be picklable
    h = hashlib.sha256()
    with path.open("rb") as f:
        while chunk := f.read(1 << 20):
            h.update(chunk)
    return path, h.hexdigest()

def main() -> None:
    files = [p for p in Path("/data").rglob("*") if p.is_file()]
    ctx = mp.get_context("spawn")                       # same behaviour on all OSes
    with ProcessPoolExecutor(mp_context=ctx, max_tasks_per_child=500) as pool:
        for path, digest in pool.map(file_sha256, files, chunksize=32):
            print(digest, path)

if __name__ == "__main__":       # required with spawn/forkserver: children re-import the module
    main()
```

Notes:
- Since 3.14 the default start method on Linux changed from `fork` to `forkserver`. Pass `mp_context` explicitly if it matters.
- `chunksize` cuts IPC overhead for many small tasks.
- `Executor.map(..., buffersize=N)` bounds in-flight work for huge or infinite iterables.
- Large arrays: `multiprocessing.shared_memory.SharedMemory` plus NumPy views, instead of pickling.

## 14. Python 3.15: free-threading and subinterpreters

Free-threaded build (PEP 703/779, officially supported since 3.14, separate `3.15t` build): no GIL, threads run Python in parallel.

```bash
uv python install 3.15t
uv run --python 3.15t python -c "import sys; print(sys._is_gil_enabled())"   # False
```

```python
import sys
import time
from concurrent.futures import ThreadPoolExecutor

def cpu_work(n: int) -> int:
    return sum(i * i for i in range(n))

start = time.perf_counter()
with ThreadPoolExecutor(max_workers=8) as pool:
    list(pool.map(cpu_work, [5_000_000] * 8))
print(f"GIL={sys._is_gil_enabled()}  {time.perf_counter() - start:.2f}s")
# python3.15  -> ~same as sequential
# python3.15t -> scales with cores
```

Caveats: single-thread code runs somewhat slower on 3.15t. A C extension that doesn't declare free-threading support re-enables the GIL at import, with a warning (`PYTHON_GIL=0` forces it off, at your own risk). Data races are now real races, so use locks.

Subinterpreters (PEP 734): isolated interpreters in one process, each with its own GIL.

```python
from concurrent.futures import InterpreterPoolExecutor

def cpu_work(n: int) -> int:
    return sum(i * i for i in range(n))

if __name__ == "__main__":
    with InterpreterPoolExecutor(max_workers=8) as pool:
        print(sum(pool.map(cpu_work, [5_000_000] * 8)))
```

Lower startup and memory cost than processes. Arguments and results are still serialized, and many C extensions don't support subinterpreters yet.

## 15. Debugging

```bash
PYTHONASYNCIODEBUG=1 python app.py      # slow callbacks (>100ms), never-awaited coroutines,
                                        # non-threadsafe calls
python -X dev app.py                    # dev mode: asyncio debug + ResourceWarnings + more

# inspect a RUNNING process's tasks
python -m asyncio ps 12345              # flat task table
python -m asyncio pstree 12345          # await tree: who is waiting on whom

# 3.15 sampling profiler: reads stacks from outside, target needs no code changes
python -m profiling.sampling attach --live --async-aware 12345        # top-like TUI, per task
python -m profiling.sampling run --flamegraph -o prof.html app.py     # flame graph of a run
python -m profiling.sampling dump 12345                               # one-shot stack dump
# macOS: attaching may need sudo; Linux: may need ptrace permission (CAP_SYS_PTRACE)
```

```python
# from inside the program: who is awaiting whom (3.14+)
asyncio.print_call_graph()              # current task's await chain
```

```python
# what's running right now
for t in asyncio.all_tasks():
    print(t.get_name(), t.get_coro())
    t.print_stack()

asyncio.get_running_loop().slow_callback_duration = 0.05   # tighten the debug threshold
```

## 16. Pitfalls

- `RuntimeWarning: coroutine ... was never awaited`: you called `fetch()` without `await` or `create_task`.
- `asyncio.run()` inside an already-running loop (Jupyter, some frameworks): use `await`, or move the work to a separate thread.
- One `httpx.AsyncClient` / DB pool per app, not per request.
- Unbounded `create_task` in a loop leads to memory blowup and target overload. Use a semaphore or queue.
- `asyncio.get_event_loop()` with no current loop raises RuntimeError. Use `asyncio.run` / `get_running_loop()`.
- Locks across `await` serialize everything. Keep critical sections small.
- Threads + `fork` = deadlocks (locks copied in a held state). Prefer `spawn` / `forkserver`.
