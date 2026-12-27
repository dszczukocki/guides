# Python 3 Toolbox

Oct 5, 2026

The next layer after Doc and Doc: power tools, quality tooling, shipping, scheduling.

## Contents

- [1. Decorators](#1-decorators)
- [2. Context managers](#2-context-managers)
- [3. itertools, functools & friends](#3-itertools-functools--friends)
- [4. Data classes, Enum & typed records](#4-data-classes-enum--typed-records)
- [5. Type hints & mypy](#5-type-hints--mypy)
- [6. Testing](#6-testing)
- [7. Linting & formatting](#7-linting--formatting)
- [8. Debugging](#8-debugging)
- [9. Profiling & performance](#9-profiling--performance)
- [10. Config & secrets](#10-config--secrets)
- [11. Terminal UX](#11-terminal-ux)
- [12. Packaging a script as a command](#12-packaging-a-script-as-a-command)
- [13. Scheduling](#13-scheduling)

## 1. Decorators

```python
import functools
import logging
import time

def timed(func):
    @functools.wraps(func)                 # keeps __name__, docstring
    def wrapper(*args, **kwargs):
        start = time.perf_counter()
        try:
            return func(*args, **kwargs)
        finally:
            print(f"{func.__name__} took {time.perf_counter() - start:.3f}s")
    return wrapper

@timed
def slow():
    time.sleep(0.2)

slow()                                     # slow took 0.200s
```

```python
# decorator WITH arguments = function that returns a decorator
def retry(times=3, delay=1.0, backoff=2.0, exceptions=(Exception,)):
    def decorator(func):
        @functools.wraps(func)
        def wrapper(*args, **kwargs):
            wait = delay
            for attempt in range(1, times + 1):
                try:
                    return func(*args, **kwargs)
                except exceptions as e:
                    if attempt == times:
                        raise
                    logging.warning("%s failed (%s); retry in %.1fs", func.__name__, e, wait)
                    time.sleep(wait)
                    wait *= backoff
        return wrapper
    return decorator

@retry(times=5, delay=0.5, exceptions=(ConnectionError, TimeoutError))
def fetch(url): ...
```

```python
# registry: map sub-command names to functions
import sys

COMMANDS = {}

def command(func):
    COMMANDS[func.__name__] = func
    return func                            # return the original, unchanged

@command
def backup(): print("backing up")

@command
def clean(): print("cleaning")

COMMANDS[sys.argv[1]]()                    # python3 tool.py backup
```

Built-in decorators: `@property` `@staticmethod` `@classmethod` `@functools.cache` `@functools.cached_property` `@contextlib.contextmanager` `@dataclasses.dataclass`

## 2. Context managers

```python
import io
import os
import time
from contextlib import ExitStack, chdir, contextmanager, redirect_stdout, suppress
from pathlib import Path

@contextmanager
def timer(label):
    start = time.perf_counter()
    try:
        yield                              # the with-block runs here
    finally:
        print(f"{label}: {time.perf_counter() - start:.3f}s")

with timer("load"):
    time.sleep(0.1)                        # load: 0.100s

@contextmanager
def atomic_write(path, encoding="utf-8"):
    path = Path(path)
    tmp = path.with_name(f".{path.name}.tmp")
    try:
        with open(tmp, "w", encoding=encoding) as f:
            yield f
        os.replace(tmp, path)              # readers never see a half-written file
    except BaseException:
        tmp.unlink(missing_ok=True)
        raise

with atomic_write("report.json") as f:
    f.write('{"ok": true}')

@contextmanager
def env_var(name, value):                  # temporarily set an env var
    old = os.environ.get(name)
    os.environ[name] = value
    try:
        yield
    finally:
        if old is None:
            os.environ.pop(name, None)
        else:
            os.environ[name] = old
```

```python
with chdir("/tmp"):                        # 3.11+, restores cwd afterwards
    ...

buf = io.StringIO()
with redirect_stdout(buf):                 # capture print() output
    print("hidden")
buf.getvalue()                             # 'hidden\n'

with suppress(FileNotFoundError):
    os.remove("maybe.txt")

with ExitStack() as stack:                 # variable number of resources
    files = [stack.enter_context(open(p, encoding="utf-8")) for p in paths]
    ...                                    # all closed on exit

class Resource:                            # class-based version
    def __enter__(self):
        print("open")
        return self                        # bound to 'as' name
    def __exit__(self, exc_type, exc, tb):
        print("close")
        return False                       # False = don't swallow exceptions
```

## 3. itertools, functools & friends

```python
from itertools import (accumulate, batched, chain, combinations, count, cycle,
                       groupby, islice, pairwise, permutations, product)

list(chain([1, 2], [3], [4, 5]))           # [1, 2, 3, 4, 5]
list(chain.from_iterable([[1, 2], [3]]))   # flatten one level: [1, 2, 3]
list(islice(count(10), 3))                 # [10, 11, 12]  (slice any iterator)
list(batched(range(7), 3))                 # [(0, 1, 2), (3, 4, 5), (6,)]  3.12+
list(pairwise([1, 2, 4, 7]))               # [(1, 2), (2, 4), (4, 7)]  3.10+
list(accumulate([1, 2, 3, 4]))             # [1, 3, 6, 10]  running total
list(product("ab", [0, 1]))                # [('a', 0), ('a', 1), ('b', 0), ('b', 1)]
list(combinations("abc", 2))               # [('a', 'b'), ('a', 'c'), ('b', 'c')]
len(list(permutations("abc")))             # 6
list(zip(cycle("xy"), range(3)))           # [('x', 0), ('y', 1), ('x', 2)]

# groupby only groups ADJACENT items: sort by the same key first
words = ["cherry", "apple", "blueberry", "avocado", "banana"]
first = lambda w: w[0]
{k: list(g) for k, g in groupby(sorted(words, key=first), key=first)}
# {'a': ['apple', 'avocado'], 'b': ['blueberry', 'banana'], 'c': ['cherry']}

# before 3.12: chunks of n
def chunks(iterable, n):
    it = iter(iterable)
    while chunk := tuple(islice(it, n)):
        yield chunk
```

```python
import bisect
import heapq
import operator
from functools import cache, cached_property, partial, reduce
from operator import attrgetter, itemgetter

parse_bin = partial(int, base=2)
parse_bin("1010")                          # 10
reduce(operator.mul, [1, 2, 3, 4])         # 24

@cache                                     # memoize, 3.9+ (lru_cache(maxsize=N) to bound it)
def fib(n):
    return n if n < 2 else fib(n - 1) + fib(n - 2)
fib(100)                                   # 354224848179261915075, instant

class Report:
    @cached_property                       # computed on first access, then stored
    def data(self):
        return expensive_load()

rows = [{"name": "b", "price": 3}, {"name": "a", "price": 1}, {"name": "c", "price": 2}]
sorted(rows, key=itemgetter("price"))      # instead of lambda r: r["price"]
sorted(people, key=attrgetter("last", "first"))

heapq.nlargest(2, rows, key=itemgetter("price"))   # top-k without a full sort
nums = [1, 4, 9]
bisect.insort(nums, 5)                     # [1, 4, 5, 9]  insert, keep sorted
bisect.bisect_left(nums, 5)                # 2  (index in a sorted list, O(log n))
```

## 4. Data classes, Enum & typed records

```python
import json
from dataclasses import asdict, dataclass, field, replace

@dataclass
class Server:
    host: str
    port: int = 22
    tags: list[str] = field(default_factory=list)
    password: str = field(default="", repr=False)   # hidden from repr/logs

s = Server("web1", tags=["prod"])
s                                          # Server(host='web1', port=22, tags=['prod'])
asdict(s)                                  # {'host': 'web1', 'port': 22, 'tags': ['prod'], 'password': ''}
replace(s, port=2222)                      # copy with changes
Server(**json.loads('{"host": "db1", "port": 5432}'))

@dataclass(frozen=True, slots=True, order=True)   # immutable + hashable, less memory, sortable
class Version:                             # slots=True needs 3.10+
    major: int
    minor: int

sorted([Version(1, 10), Version(1, 2)])    # [Version(major=1, minor=2), Version(major=1, minor=10)]

@dataclass
class Job:
    name: str
    retries: int = 3
    def __post_init__(self):               # validation after __init__
        if self.retries < 0:
            raise ValueError("retries must be >= 0")
```

```python
from enum import Enum, StrEnum, auto

class Color(Enum):
    RED = 1
    GREEN = 2

Color(2), Color["GREEN"]                   # Color.GREEN, Color.GREEN
Color.RED.name, Color.RED.value            # 'RED', 1
[c.name for c in Color]                    # ['RED', 'GREEN']

class Level(StrEnum):                      # 3.11+, members ARE strings
    LOW = auto()                           # 'low'
    HIGH = auto()                          # 'high'

Level.LOW == "low"                         # True
parser.add_argument("--level", type=Level, choices=list(Level), default=Level.LOW)
```

```python
from typing import NamedTuple, TypedDict

class Point(NamedTuple):                   # immutable tuple with field names
    x: float
    y: float

p = Point(1.0, 2.0)
p.x, p[1]                                  # 1.0, 2.0
x, y = p

class UserJSON(TypedDict):                 # type hints for plain dicts (JSON, API payloads)
    name: str
    age: int

user: UserJSON = {"name": "Ada", "age": 36}
```

## 5. Type hints & mypy

Hints are not checked at runtime; a type checker (mypy) checks them.

```python
from __future__ import annotations         # lets 3.9 accept X | None in annotations

from collections.abc import Callable, Iterable, Iterator, Sequence
from pathlib import Path
from typing import Any, Final, Literal, Protocol

def total(prices: list[float], tax: float = 0.23) -> float: ...       # 3.9+ built-in generics
def find(name: str) -> dict[str, int] | None: ...                     # 3.10+ union syntax
def first(items: Sequence[str]) -> str: ...                           # accepts list OR tuple
def apply(fn: Callable[[int], str], xs: Iterable[int]) -> list[str]: ...
def set_mode(mode: Literal["fast", "safe"]) -> None: ...

def read_lines(path: str | Path) -> Iterator[str]:                    # generators
    with open(path, encoding="utf-8") as f:
        yield from f

MAX_RETRIES: Final = 5                     # mypy flags reassignment
Json = dict[str, Any]                      # alias  (3.12+: type Json = dict[str, Any])

class SupportsClose(Protocol):             # structural typing: anything with .close()
    def close(self) -> None: ...

def shutdown(resource: SupportsClose) -> None:
    resource.close()

def first_of[T](xs: list[T]) -> T:         # generic function, 3.12+ syntax
    return xs[0]

total("oops")                              # runs anyway; mypy reports the error
```

```bash
python3 -m pip install mypy
mypy script.py
mypy --strict src/                         # all strict checks
mypy --ignore-missing-imports script.py    # third-party libs without type info
```

```python
reveal_type(result)                        # mypy prints the inferred type
value = legacy_call()  # type: ignore[attr-defined]   # silence one line, one error code
```

```toml
# pyproject.toml
[tool.mypy]
python_version = "3.12"
strict = true
ignore_missing_imports = true
```

## 6. Testing

Code under test:

```python
# textutil.py
import re

def slugify(text: str) -> str:
    """
    >>> slugify("Hello World")
    'hello-world'
    """
    if not text.strip():
        raise ValueError("empty text")
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")
```

pytest (files `test_*.py`, functions `test_*`, plain `assert`):

```python
# test_textutil.py
import pytest
from textutil import slugify

def test_basic():
    assert slugify("Hello World") == "hello-world"

@pytest.mark.parametrize("text, expected", [
    ("  Trim me ", "trim-me"),
    ("Python 3.13!", "python-3-13"),
    ("a--b", "a-b"),
])
def test_cases(text, expected):
    assert slugify(text) == expected

def test_empty_raises():
    with pytest.raises(ValueError, match="empty"):
        slugify("   ")

def test_float():
    assert 0.1 + 0.2 == pytest.approx(0.3)
```

```python
# built-in fixtures: request them by argument name
def test_file(tmp_path):                   # fresh temp dir per test
    f = tmp_path / "out.txt"
    f.write_text("hi")
    assert f.read_text() == "hi"

def test_env(monkeypatch):                 # changes undone after the test
    monkeypatch.setenv("API_KEY", "test")
    monkeypatch.setattr("time.sleep", lambda s: None)

def test_output(capsys):                   # capture stdout / stderr
    print("hello")
    assert capsys.readouterr().out == "hello\n"

@pytest.fixture
def config():                              # your own fixture (put shared ones in conftest.py)
    return {"retries": 3}

def test_config(config):
    assert config["retries"] == 3

def test_cli_exit_code(tmp_path):          # main(argv) -> int is easy to test
    from countmatch import main
    assert main(["zzz", str(tmp_path)]) == 1
```

```python
# mocking: patch the name WHERE IT IS USED, not where it is defined
from unittest.mock import patch
import myscript                            # myscript.py does: import requests

def test_status():
    with patch("myscript.requests.get") as fake_get:
        fake_get.return_value.json.return_value = {"ok": True}
        assert myscript.fetch_status() is True
        fake_get.assert_called_once()
```

```bash
python3 -m pip install pytest pytest-cov
pytest                                     # discover + run all tests
python3 -m pytest                          # same, using this interpreter's packages
pytest -q                                  # quiet  (-v verbose)
pytest test_textutil.py::test_basic        # one test
pytest -k "empty or basic"                 # select by name
pytest -x                                  # stop at first failure
pytest --lf                                # rerun last failures only
pytest -s                                  # show print() output
pytest --pdb                               # debugger on failure
pytest --cov=. --cov-report=term-missing   # coverage with missed line numbers
```

Standard library only:

```python
# test_textutil_unittest.py
import unittest
from textutil import slugify

class TestSlugify(unittest.TestCase):
    def test_basic(self):
        self.assertEqual(slugify("Hello World"), "hello-world")

    def test_empty(self):
        with self.assertRaises(ValueError):
            slugify(" ")

if __name__ == "__main__":
    unittest.main()
```

```bash
python3 -m unittest -v                     # discover test*.py
python3 -m doctest -v textutil.py          # run the >>> examples in docstrings
```

## 7. Linting & formatting

Ruff = linter + formatter in one tool (replaces flake8, isort, black, pyupgrade).

```bash
python3 -m pip install ruff
ruff check .                               # lint
ruff check --fix .                         # auto-fix safe issues
ruff check --select I --fix .              # sort imports only
ruff format .                              # format (Black-compatible)
ruff format --check .                      # CI: fail if not formatted
ruff rule B006                             # explain a rule
```

```toml
# pyproject.toml
[tool.ruff]
line-length = 100
target-version = "py311"

[tool.ruff.lint]
# E/W pycodestyle, F pyflakes, I isort, B bugbear, UP pyupgrade, SIM simplify
select = ["E", "W", "F", "I", "B", "UP", "SIM"]
```

```python
import os  # noqa: F401                    # silence one rule on one line
```

Run checks on every commit:

```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/astral-sh/ruff-pre-commit
    rev: v0.16.10                          # bump with: pre-commit autoupdate
    hooks:
      - id: ruff-check
        args: [--fix]
      - id: ruff-format
```

```bash
python3 -m pip install pre-commit
pre-commit install                         # hook into git commit
pre-commit run --all-files                 # run on everything now
```

## 8. Debugging

pdb commands (after `breakpoint()` in code, or `python3 -m pdb script.py`):

```text
n            next line (step over)
s            step into a function
c            continue to next breakpoint
r            run until current function returns
unt 42       run until line 42
l / ll       list source around line / whole function
p expr       print value          pp expr   pretty-print
w            where: show the stack
u / d        move up / down the stack
b 42         breakpoint at line 42   (b file.py:42, b func_name)
b 42, x > 5  conditional breakpoint
cl           clear all breakpoints
display x    show x at each stop if it changed
interact     full Python REPL in the current scope
q            quit
```

```bash
python3 -m pdb -c continue script.py       # run normally, open pdb only on crash
PYTHONBREAKPOINT=0 python3 script.py       # ignore every breakpoint()
python3 -i script.py                       # REPL with script's globals after it ends/crashes
python3 -X dev script.py                   # dev mode: extra runtime checks + warnings
python3 -W error script.py                 # warnings become exceptions
python3 -X faulthandler script.py          # traceback on segfault/fatal error
python3 -X importtime script.py 2> imports.log   # find slow imports
```

```python
print(f"{user=} {len(items)=}")            # user='ada' len(items)=3

import pdb, traceback
try:
    main()
except Exception:
    traceback.print_exc()
    pdb.post_mortem()                      # inspect the frame that crashed

import logging, os
logging.basicConfig(level=os.environ.get("LOGLEVEL", "INFO").upper())
# LOGLEVEL=debug python3 script.py

import faulthandler, signal
faulthandler.register(signal.SIGUSR1)      # Unix: kill -USR1 <pid> prints all thread stacks
```

Hung or slow process that is already running:

```bash
python3 -m pip install py-spy
py-spy dump --pid 12345                    # current stack of every thread (may need sudo)
py-spy top --pid 12345                     # live view of where time goes
```

## 9. Profiling & performance

Measure first, then optimize the top entries only.

```bash
python3 -m cProfile -s cumtime script.py | head -30    # slowest call paths
python3 -m cProfile -o prof.out script.py
python3 -m pstats prof.out                 # then: sort cumtime, stats 20
python3 -m pip install snakeviz && snakeviz prof.out   # visual view in browser
python3 -m timeit -s "data = list(range(10_000))" "sum(data)"
/usr/bin/time -v python3 script.py         # Linux: "Maximum resident set size" = peak RAM
/usr/bin/time -l python3 script.py         # macOS equivalent
```

```python
import timeit
timeit.timeit("9999 in s", setup="s = set(range(10_000))", number=100_000)
timeit.timeit("9999 in l", setup="l = list(range(10_000))", number=100_000)   # far slower

import tracemalloc
tracemalloc.start()
run()
current, peak = tracemalloc.get_traced_memory()
print(f"peak {peak / 1e6:.1f} MB")
for stat in tracemalloc.take_snapshot().statistics("lineno")[:5]:
    print(stat)                            # top 5 lines by allocated memory
```

| Slow | Faster | Why |
| --- | --- | --- |
| `x in big_list` | `x in big_set` | hash lookup, not a full scan |
| `lst.pop(0)`, `lst.insert(0, x)` | `deque.popleft()`, `deque.appendleft(x)` | O(1) at both ends |
| `s += part` in a loop | `"".join(parts)` | one allocation |
| `sum([f(x) for x in xs])` | `sum(f(x) for x in xs)` | no temporary list |
| `sorted(xs)[:3]` | `heapq.nsmallest(3, xs)` | partial sort |
| repeated pure calls | `@functools.cache` | compute once |
| `f.readlines()` on big files | `for line in f` | constant memory |
| millions of small objects | `@dataclass(slots=True)` | less memory per object |
| number crunching in loops | NumPy vectorized ops | runs in C |
| CPU-bound work | `ProcessPoolExecutor` | uses all cores |
| many network calls | `ThreadPoolExecutor` or asyncio | waits in parallel |

## 10. Config & secrets

Precedence: CLI flag > environment variable > config file > default.

```toml
# config.toml
[server]
host = "example.com"
port = 8080
```

```python
import argparse
import os
import tomllib                             # 3.11+
from pathlib import Path

DEFAULTS = {"host": "localhost", "port": 8000}

def load_config(path: Path) -> dict:
    if not path.exists():
        return {}
    with path.open("rb") as f:
        return tomllib.load(f).get("server", {})

def pick(*values):
    """First value that is not None (0 and "" still count)."""
    return next((v for v in values if v is not None), None)

parser = argparse.ArgumentParser()
parser.add_argument("--config", type=Path, default=Path("config.toml"))
parser.add_argument("--host")
parser.add_argument("--port", type=int)
args = parser.parse_args()

cfg = load_config(args.config)
host = pick(args.host, os.environ.get("APP_HOST"), cfg.get("host"), DEFAULTS["host"])
port = int(pick(args.port, os.environ.get("APP_PORT"), cfg.get("port"), DEFAULTS["port"]))
```

```python
# per-user config location
Path.home() / ".config" / "myapp" / "config.toml"      # Linux / macOS convention

from platformdirs import user_config_dir   # pip install platformdirs  (cross-platform)
Path(user_config_dir("myapp")) / "config.toml"
```

```bash
# .env   (add .env to .gitignore)
API_KEY=sk-test-123
DB_URL=postgres://user:pass@localhost/app
```

```python
from dotenv import load_dotenv             # pip install python-dotenv
load_dotenv()                              # .env -> os.environ (existing vars win)
api_key = os.environ["API_KEY"]

# no-dependency fallback
for line in Path(".env").read_text(encoding="utf-8").splitlines():
    line = line.strip()
    if line and not line.startswith("#") and "=" in line:
        key, value = line.split("=", 1)
        os.environ.setdefault(key.strip(), value.strip().strip("\"'"))
```

```python
import configparser                        # INI files
cfg = configparser.ConfigParser()
cfg.read("settings.ini", encoding="utf-8")
cfg.get("db", "host", fallback="localhost")
cfg.getint("db", "port", fallback=5432)
cfg.getboolean("app", "debug", fallback=False)   # accepts yes/no, on/off, true/false, 1/0
```

```python
import keyring                             # pip install keyring: OS keychain / credential store
keyring.set_password("myapp", "ada", "s3cret")
keyring.get_password("myapp", "ada")       # 's3cret'

from getpass import getpass
token = os.environ.get("TOKEN") or getpass("Token: ")

os.chmod("secrets.json", 0o600)            # Unix: owner read/write only
```

## 11. Terminal UX

```python
import os
import shutil
import sys

# one-line progress, no dependencies
for i, item in enumerate(items, 1):
    process(item)
    print(f"\r{i}/{len(items)} ({i / len(items):.0%})", end="", flush=True)
print()

# progress bar: pip install tqdm
from tqdm import tqdm
for item in tqdm(items, desc="Processing", unit="file"):
    process(item)

# ANSI colors only when writing to a terminal (not a pipe/file)
USE_COLOR = sys.stdout.isatty() and "NO_COLOR" not in os.environ
def color(text, code):
    return f"\033[{code}m{text}\033[0m" if USE_COLOR else text
print(color("OK", 32), color("WARN", 33), color("FAIL", 31), color("bold", 1))

print("-" * shutil.get_terminal_size().columns)   # full-width rule
```

```python
# rich: pip install rich  (colors, tables, progress, pretty tracebacks)
from rich.console import Console
from rich.table import Table
console = Console()
console.print("[bold green]Done[/] in 2.3s")
table = Table("File", "Lines")
table.add_row("a.py", "120")
console.print(table)
```

```python
def confirm(question: str, default: bool = False) -> bool:
    hint = "[Y/n]" if default else "[y/N]"
    answer = input(f"{question} {hint} ").strip().lower()
    return default if not answer else answer in ("y", "yes")

# --dry-run + --yes for anything destructive
parser.add_argument("-n", "--dry-run", action="store_true", help="show, don't change")
parser.add_argument("-y", "--yes", action="store_true", help="skip confirmation")
args = parser.parse_args()

if not (args.dry_run or args.yes or confirm(f"Delete {len(files)} files?")):
    sys.exit("aborted")                    # message to stderr, exit code 1
for path in files:
    if args.dry_run:
        print(f"would delete {path}")
    else:
        path.unlink()
```

## 12. Packaging a script as a command

```text
countmatch/
├── pyproject.toml
├── countmatch.py          # defines main() -> int
└── tests/
    └── test_countmatch.py
```

```toml
# pyproject.toml
[build-system]
requires = ["setuptools>=64"]
build-backend = "setuptools.build_meta"

[project]
name = "countmatch"
version = "0.1.0"
description = "Count lines matching a regex"
requires-python = ">=3.9"
dependencies = []                          # e.g. ["requests>=2.31"]

[project.optional-dependencies]
dev = ["pytest", "ruff", "mypy"]

[project.scripts]
countmatch = "countmatch:main"             # command = "module:function"; return value = exit code
```

```bash
python3 -m pip install -e ".[dev]"        # editable: code edits apply without reinstall
countmatch ERROR logs/ -g "*.log"          # now a command on PATH (inside the venv)

pipx install .                             # global command in its own isolated venv
uv tool install .                          # same, with uv

python3 -m pip install build
python3 -m build                           # -> dist/countmatch-0.1.0-py3-none-any.whl + .tar.gz
python3 -m pip install dist/countmatch-0.1.0-py3-none-any.whl
```

Single-file app (stdlib-only dependencies), no install needed:

```bash
mkdir app && cp countmatch.py app/
printf 'import sys, countmatch\nsys.exit(countmatch.main())\n' > app/__main__.py
python3 -m zipapp app -p "/usr/bin/env python3" -o countmatch.pyz
./countmatch.pyz ERROR logs/ -g "*.log"
```

Packages: add `mypkg/__main__.py` to make `python3 -m mypkg` work.

## 13. Scheduling

cron (Linux/macOS): minimal PATH, cwd = home, so use absolute paths and the venv's Python.

```bash
crontab -e                                 # edit
crontab -l                                 # list
```

```text
# min hour day month weekday  command
*/15  *    *   *     *        cd /home/me/proj && .venv/bin/python job.py >> logs/job.log 2>&1
0     3    *   *     *        /home/me/proj/.venv/bin/python /home/me/proj/backup.py
30    8    *   *     1-5      /home/me/proj/.venv/bin/python /home/me/proj/report.py
@reboot                       /home/me/proj/.venv/bin/python /home/me/proj/daemon.py
# % is special in crontab: escape it as \%   (e.g. date +\%F)
# no overlapping runs:  flock -n /tmp/job.lock /home/me/proj/.venv/bin/python /home/me/proj/job.py
```

systemd user timer (Linux). Comments must be on their own lines in unit files.

```ini
# ~/.config/systemd/user/job.service
[Unit]
Description=My job

[Service]
Type=oneshot
WorkingDirectory=%h/proj
ExecStart=%h/proj/.venv/bin/python job.py
```

```ini
# ~/.config/systemd/user/job.timer
[Unit]
Description=Run job daily at 03:00

[Timer]
OnCalendar=*-*-* 03:00:00
# run on next boot if a run was missed
Persistent=true

[Install]
WantedBy=timers.target
```

```bash
systemctl --user daemon-reload
systemctl --user enable --now job.timer
systemctl --user list-timers
systemctl --user start job.service         # run once now
journalctl --user -u job.service -f        # logs (stdout/stderr land here)
systemd-analyze calendar "Mon..Fri 08:30"  # check an OnCalendar expression
loginctl enable-linger $USER               # keep timers running while logged out
```

Windows Task Scheduler:

```bat
schtasks /create /tn "MyJob" /sc daily /st 03:00 /tr "C:\proj\.venv\Scripts\python.exe C:\proj\job.py"
schtasks /query /tn "MyJob"
schtasks /run /tn "MyJob"
schtasks /delete /tn "MyJob" /f
```

Long-running loop (inside a container, or under systemd `Type=simple`):

```python
import logging
import time

INTERVAL = 15 * 60                         # seconds

while True:
    started = time.monotonic()
    try:
        job()
    except Exception:
        logging.exception("job failed")    # log it, keep the loop alive
    time.sleep(max(0, INTERVAL - (time.monotonic() - started)))   # no drift
```

```python
# single instance lock (Unix)
import fcntl, sys
lock = open("/tmp/job.lock", "w")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    sys.exit("already running")
```
