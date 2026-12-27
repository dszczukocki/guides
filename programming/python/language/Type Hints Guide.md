# Python 3 Type Hints Guide

Dec 24, 2026

Modern typing for Python 3.15: PEP 695 generics, protocols, TypedDict, narrowing, ParamSpec, overloads, deferred annotations, lazy imports, and running a strict checker. Goes deeper than Toolbox §5.

## Contents

- [1. Checker setup](#1-checker-setup)
- [2. Modern syntax](#2-modern-syntax)
- [3. Accept abstract, return concrete](#3-accept-abstract-return-concrete)
- [4. Generics (PEP 695, 3.12+)](#4-generics-pep-695-312)
- [5. Protocols: structural typing](#5-protocols-structural-typing)
- [6. TypedDict: typed JSON and kwargs](#6-typeddict-typed-json-and-kwargs)
- [7. Records, enums, Literal, exhaustiveness](#7-records-enums-literal-exhaustiveness)
- [8. Narrowing](#8-narrowing)
- [9. Callables and decorators](#9-callables-and-decorators)
- [10. Overloads](#10-overloads)
- [11. Class-level tools](#11-class-level-tools)
- [12. NewType, Annotated, LiteralString](#12-newtype-annotated-literalstring)
- [13. Runtime validation at the edges](#13-runtime-validation-at-the-edges)
- [14. Forward references, deferred annotations, lazy imports](#14-forward-references-deferred-annotations-lazy-imports)
- [15. Escape hatches](#15-escape-hatches)
- [16. Cheat sheet](#16-cheat-sheet)

## 1. Checker setup

```bash
uv add --dev mypy          # reference checker
uv add --dev pyright       # faster, stricter inference, powers VS Code Pylance
# newer, Rust-based: ty (Astral), pyrefly (Meta); fast, still maturing
```

```toml
# pyproject.toml
[tool.mypy]
python_version = "3.15"
strict = true                          # disallow untyped defs, implicit Optional, Any leaks...
warn_unreachable = true
enable_error_code = ["ignore-without-code", "redundant-expr", "truthy-bool", "deprecated"]
files = ["src", "tests"]

[[tool.mypy.overrides]]
module = ["tests.*"]
disallow_untyped_defs = false          # tests may skip annotations

[[tool.mypy.overrides]]
module = ["legacy_vendor_sdk.*"]       # untyped third-party package
ignore_missing_imports = true

[tool.pyright]
pythonVersion = "3.15"
typeCheckingMode = "strict"
include = ["src"]
```

```python
from typing import reveal_type

reveal_type(sorted({"b": 1}.items()))   # checker prints: list[tuple[str, int]]
```

Missing stubs: `uv add --dev types-requests types-PyYAML` (typeshed packages), or check if the library ships `py.typed`.

Checkers add support for new syntax and features at different times. Before relying on `lazy import`, `frozendict`, `TypeForm` or closed TypedDicts, check the release notes of your mypy/pyright version.

## 2. Modern syntax

```python
from collections.abc import Awaitable, Callable
from typing import Any

# 3.10+: X | Y, builtin generics; no typing.List / Optional / Union needed
def parse_port(raw: str | None, default: int = 8080) -> int:
    return int(raw) if raw else default

scores: dict[str, list[int]] = {}
pair: tuple[str, int] = ("a", 1)
row: tuple[int, ...] = (1, 2, 3)        # variable length, homogeneous

# 3.12+: type statement for aliases (lazy, can be recursive)
type JSON = dict[str, JSON] | list[JSON] | str | int | float | bool | None
type Handler = Callable[[bytes], Awaitable[bytes]]

# object vs Any
def log(value: object) -> None: ...    # accepts anything, you can't misuse it
def legacy(value: Any) -> None: ...    # opt out of checking, spreads silently
```

## 3. Accept abstract, return concrete

```python
from collections.abc import Iterable, Iterator, Mapping, MutableMapping, Sequence

def mean(xs: Sequence[float]) -> float:            # list, tuple, range... all accepted
    return sum(xs) / len(xs)

def merge(base: Mapping[str, str], **extra: str) -> dict[str, str]:  # returns concrete
    return {**base, **extra}

def read_lines(paths: Iterable[str]) -> Iterator[str]:
    for p in paths:
        with open(p, encoding="utf-8") as f:
            yield from f

def bump(counter: MutableMapping[str, int], key: str) -> None:       # signals mutation
    counter[key] = counter.get(key, 0) + 1
```

`Sequence[str]` also matches a plain `str`. If that's a bug risk, accept `list[str] | tuple[str, ...]`.

Immutable mappings with the 3.15 built-in `frozendict` (PEP 814): hashable, a `Mapping` but not a `dict` subclass.

```python
import functools
from typing import Final

DEFAULT_HEADERS: Final = frozendict({"User-Agent": "logscan/1.0", "Accept": "application/json"})

def with_auth(token: str, base: Mapping[str, str] = DEFAULT_HEADERS) -> frozendict[str, str]:
    return frozendict({**base, "Authorization": f"Bearer {token}"})

@functools.cache                          # dict args are unhashable; frozendict works as a cache key
def render(template: str, ctx: frozendict[str, str]) -> str:
    return template.format_map(ctx)
```

## 4. Generics (PEP 695, 3.12+)

```python
from collections import OrderedDict
from collections.abc import Callable, Hashable, Iterable

# generic function: T is scoped to the function, no TypeVar boilerplate
def first[T](items: Iterable[T], default: T) -> T:
    return next(iter(items), default)

# bound: T must be a subtype of Hashable
def dedupe[T: Hashable](items: Iterable[T]) -> list[T]:
    return list(dict.fromkeys(items))

# constrained: T is exactly str or exactly bytes (not a union)
def concat[S: (str, bytes)](a: S, b: S) -> S:
    return a + b

concat("a", "b")      # ok -> str
concat(b"a", b"b")    # ok -> bytes
# concat("a", b"b")   # error

# generic class; variance is inferred automatically
class LRUCache[K: Hashable, V]:
    def __init__(self, maxsize: int = 128) -> None:
        self._data: OrderedDict[K, V] = OrderedDict()
        self.maxsize = maxsize

    def get(self, key: K) -> V | None:
        if key not in self._data:
            return None
        self._data.move_to_end(key)
        return self._data[key]

    def put(self, key: K, value: V) -> None:
        self._data[key] = value
        self._data.move_to_end(key)
        if len(self._data) > self.maxsize:
            self._data.popitem(last=False)

cache = LRUCache[str, bytes](maxsize=1_000)

# generic alias
type Pair[T] = tuple[T, T]
type Callback[T] = Callable[[T], None]

# 3.13+: type parameter defaults (PEP 696)
class Page[T = dict[str, object]]:
    def __init__(self, items: list[T], next_cursor: str | None) -> None:
        self.items = items
        self.next_cursor = next_cursor

p: Page = Page([{"id": 1}], None)         # Page[dict[str, object]]
```

```python
# before 3.12 (still common in libraries)
from typing import Generic, TypeVar
T = TypeVar("T", bound=Hashable)
class Box(Generic[T]): ...
```

## 5. Protocols: structural typing

Define what you need, not who provides it. No inheritance required.

```python
from collections.abc import Iterator
from typing import Protocol, runtime_checkable

class SupportsRead(Protocol):
    def read(self, n: int = -1, /) -> bytes: ...

def sha256_of(stream: SupportsRead, chunk: int = 1 << 16) -> str:
    import hashlib
    h = hashlib.sha256()
    while block := stream.read(chunk):
        h.update(block)
    return h.hexdigest()

# open(..., "rb"), io.BytesIO, socket.makefile("rb"), boto3 StreamingBody: all match

# generic protocol: a repository contract
class Repository[T, ID](Protocol):
    def get(self, id: ID) -> T | None: ...
    def add(self, item: T) -> ID: ...
    def __iter__(self) -> Iterator[T]: ...

# callback protocol: when Callable[...] can't express keywords or overloads
class ProgressCallback(Protocol):
    def __call__(self, done: int, total: int, *, label: str = "") -> None: ...

def download(url: str, on_progress: ProgressCallback) -> None: ...

# isinstance() support (checks method names only, not signatures)
@runtime_checkable
class Closeable(Protocol):
    def close(self) -> None: ...

def shutdown(resources: list[object]) -> None:
    for r in resources:
        if isinstance(r, Closeable):
            r.close()
```

Protocol for comparisons (sorting, `max`):

```python
from typing import Any, Protocol

class SupportsLessThan(Protocol):
    def __lt__(self, other: Any, /) -> bool: ...

def top_n[T: SupportsLessThan](items: list[T], n: int) -> list[T]:
    return sorted(items, reverse=True)[:n]
```

## 6. TypedDict: typed JSON and kwargs

```python
from typing import NotRequired, ReadOnly, Required, TypedDict, Unpack

class GitHubUser(TypedDict):
    login: str
    id: int
    name: str | None                     # key present, value may be null
    email: NotRequired[str]              # key may be absent

class Settings(TypedDict, total=False):  # all keys optional...
    host: Required[str]                  # ...except this one
    port: int
    debug: bool

class Event(TypedDict):
    id: ReadOnly[str]                    # checker forbids assignment
    payload: dict[str, object]

# 3.15 (PEP 728): closed = no keys beyond those declared
class Point2D(TypedDict, closed=True):
    x: float
    y: float
# p: Point2D = {"x": 1, "y": 2, "z": 3}   # error: extra key "z"

# extra_items = any other key is allowed, with this value type
class Labels(TypedDict, extra_items=str):
    app: str                             # required, plus any str -> str pairs
labels: Labels = {"app": "api", "team": "payments", "tier": "1"}

def greet(user: GitHubUser) -> str:
    return f"hi {user['name'] or user['login']}"

# typed **kwargs (PEP 692)
class RequestOptions(TypedDict, total=False):
    timeout: float
    retries: int
    headers: dict[str, str]

def fetch(url: str, **opts: Unpack[RequestOptions]) -> bytes:
    timeout = opts.get("timeout", 10.0)
    ...

fetch("https://example.com", timeout=5, retries=2)   # ok
# fetch("https://example.com", timout=5)             # error: unexpected keyword
```

TypedDict is only checked statically. `json.loads()` returns `Any`, so validate untrusted input at runtime (§13).

## 7. Records, enums, Literal, exhaustiveness

```python
import enum
from dataclasses import dataclass, field
from typing import Literal, NamedTuple, assert_never

@dataclass(frozen=True, slots=True, kw_only=True)
class Money:
    amount_cents: int
    currency: Literal["EUR", "USD", "PLN"]

@dataclass(slots=True)
class Cart:
    owner: str
    items: list[str] = field(default_factory=list)

class Point(NamedTuple):
    x: float
    y: float

class Status(enum.StrEnum):
    PENDING = enum.auto()        # "pending"
    PAID = enum.auto()
    REFUNDED = enum.auto()

def label(s: Status) -> str:
    match s:
        case Status.PENDING:
            return "Awaiting payment"
        case Status.PAID:
            return "Paid"
        case Status.REFUNDED:
            return "Refunded"
        case _:
            assert_never(s)      # adding Status.FAILED -> type error here

type LogLevel = Literal["debug", "info", "warning", "error"]

def set_level(level: LogLevel) -> None: ...
set_level("info")                # ok
# set_level("verbose")           # error
```

Tagged unions (discriminated by a `Literal` field):

```python
@dataclass(frozen=True)
class Ok[T]:
    value: T
    kind: Literal["ok"] = "ok"

@dataclass(frozen=True)
class Err:
    error: str
    kind: Literal["err"] = "err"

type Result[T] = Ok[T] | Err

def parse_int(s: str) -> Result[int]:
    try:
        return Ok(int(s))
    except ValueError:
        return Err(f"not an int: {s!r}")

match parse_int("42"):
    case Ok(value=v):
        print(v + 1)             # v: int
    case Err(error=e):
        print(e)
```

## 8. Narrowing

```python
from typing import TypeGuard, TypeIs, reveal_type

def describe(x: int | str | list[int] | None) -> str:
    if x is None:
        return "none"
    if isinstance(x, str):           # x: str
        return x.upper()
    if isinstance(x, int):           # x: int
        return str(x + 1)
    return ",".join(map(str, x))     # x: list[int]

# TypeIs (3.13+): narrows in BOTH branches, the narrowed type must fit the input
def is_str(x: object) -> TypeIs[str]:
    return isinstance(x, str)

def f(x: int | str) -> None:
    if is_str(x):
        reveal_type(x)               # str
    else:
        reveal_type(x)               # int

# TypeGuard: narrows only the True branch, may narrow to an unrelated type
def all_str(xs: list[object]) -> TypeGuard[list[str]]:
    return all(isinstance(x, str) for x in xs)

# walrus + narrowing
import re
if (m := re.match(r"(\d+)ms", "250ms")) is not None:
    ms = int(m.group(1))             # m: re.Match[str]
```

## 9. Callables and decorators

```python
import functools
import sqlite3
import time
from collections.abc import Awaitable, Callable, Coroutine
from contextlib import closing
from typing import Any, Concatenate

# ParamSpec (**P) keeps the wrapped function's exact signature
def timed[**P, R](func: Callable[P, R]) -> Callable[P, R]:
    @functools.wraps(func)
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
        start = time.perf_counter()
        try:
            return func(*args, **kwargs)
        finally:
            print(f"{func.__qualname__}: {time.perf_counter() - start:.3f}s")
    return wrapper

# decorator with arguments
def retry[**P, R](
    times: int = 3, on: tuple[type[BaseException], ...] = (Exception,)
) -> Callable[[Callable[P, R]], Callable[P, R]]:
    def decorator(func: Callable[P, R]) -> Callable[P, R]:
        @functools.wraps(func)
        def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
            for attempt in range(1, times + 1):
                try:
                    return func(*args, **kwargs)
                except on:
                    if attempt == times:
                        raise
                    time.sleep(2 ** attempt / 10)
            raise AssertionError("unreachable")
        return wrapper
    return decorator

@retry(times=5, on=(ConnectionError,))
def fetch(url: str, *, timeout: float = 10) -> bytes: ...

fetch("https://x", timeout=2)        # signature preserved
# fetch(42)                          # error

# Concatenate: decorator injects the first argument
DB_PATH = "app.db"

def with_conn[**P, R](
    func: Callable[Concatenate[sqlite3.Connection, P], R],
) -> Callable[P, R]:
    @functools.wraps(func)
    def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
        with closing(sqlite3.connect(DB_PATH)) as conn, conn:   # closes; commits/rolls back
            return func(conn, *args, **kwargs)
    return wrapper

@with_conn
def count_users(conn: sqlite3.Connection, active: bool = True) -> int:
    return conn.execute("SELECT count(*) FROM users WHERE active = ?", (active,)).fetchone()[0]

count_users(active=False)            # conn is supplied by the decorator

# async variants
type AsyncFn[**P, R] = Callable[P, Coroutine[Any, Any, R]]

def atimed[**P, R](func: AsyncFn[P, R]) -> AsyncFn[P, R]:
    @functools.wraps(func)
    async def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
        start = time.perf_counter()
        try:
            return await func(*args, **kwargs)
        finally:
            print(f"{func.__qualname__}: {time.perf_counter() - start:.3f}s")
    return wrapper
```

## 10. Overloads

Return type depends on argument values or types.

```python
import os
from pathlib import Path
from typing import Literal, overload

@overload
def getenv(key: str) -> str | None: ...
@overload
def getenv(key: str, default: str) -> str: ...
def getenv(key: str, default: str | None = None) -> str | None:
    return os.environ.get(key, default)

port = getenv("PORT", "8080")        # str, not str | None

@overload
def read(path: Path, *, binary: Literal[True]) -> bytes: ...
@overload
def read(path: Path, *, binary: Literal[False] = ...) -> str: ...
def read(path: Path, *, binary: bool = False) -> str | bytes:
    return path.read_bytes() if binary else path.read_text(encoding="utf-8")
```

## 11. Class-level tools

```python
import warnings
from typing import ClassVar, Final, Self, override

MAX_RETRIES: Final = 5                         # reassignment is an error

class Query:
    registry: ClassVar[dict[str, type["Query"]]] = {}

    def __init__(self, table: str) -> None:
        self.table = table
        self.filters: list[str] = []

    def where(self, cond: str) -> Self:        # subclasses keep their own type when chaining
        self.filters.append(cond)
        return self

    @classmethod
    def from_env(cls) -> Self:
        return cls("events")

class AuditedQuery(Query):
    @override                                  # error if base has no such method (typo-safe)
    def where(self, cond: str) -> Self:
        print("filter:", cond)
        return super().where(cond)

    @warnings.deprecated("use where()")        # 3.13+: checker + runtime DeprecationWarning
    def filter(self, cond: str) -> Self:
        return self.where(cond)

q = AuditedQuery("users").where("active").where("age > 18")   # AuditedQuery
```

## 12. NewType, Annotated, LiteralString

```python
from typing import Annotated, LiteralString, NewType

UserId = NewType("UserId", int)               # zero runtime cost, distinct for the checker
OrderId = NewType("OrderId", int)

def cancel(order: OrderId, by: UserId) -> None: ...
cancel(OrderId(10), UserId(3))                # ok
# cancel(UserId(3), OrderId(10))              # error: swapped ids

# Annotated: type + metadata for frameworks (pydantic, FastAPI, typer)
from pydantic import Field
Port = Annotated[int, Field(ge=1, le=65_535)]
Percent = Annotated[float, Field(ge=0, le=100)]

# LiteralString: only string literals (or concatenations of them), blocks SQL injection
def query(sql: LiteralString, params: tuple[object, ...] = ()) -> list[tuple[object, ...]]: ...

def find_user(name: str) -> None:
    query("SELECT * FROM users WHERE name = ?", (name,))   # ok
    # query(f"SELECT * FROM users WHERE name = '{name}'")  # error: str is not LiteralString
```

## 13. Runtime validation at the edges

Type hints aren't checked at runtime. Validate data from the network, files, and env vars once at the edge, then pass typed objects inward.

```python
from datetime import datetime
from pydantic import BaseModel, ConfigDict, Field, TypeAdapter

class Repo(BaseModel):
    model_config = ConfigDict(frozen=True, extra="ignore")
    full_name: str
    stargazers_count: int = Field(ge=0)
    pushed_at: datetime
    topics: list[str] = []

repos = TypeAdapter(list[Repo]).validate_json(raw_bytes)   # raises ValidationError with paths
top = max(repos, key=lambda r: r.stargazers_count)         # fully typed from here on

# settings from env: pip/uv add pydantic-settings
from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="APP_")
    database_url: str
    port: Port = 8080
    debug: bool = False

settings = Settings()        # reads APP_DATABASE_URL, APP_PORT, APP_DEBUG
```

Generic validators that take a type expression as a value: `TypeForm` (3.15, PEP 747). `type[T]` only accepts classes; `TypeForm[T]` also accepts `list[Repo]`, `int | None`, `Literal[...]`.

```python
from typing import TypeForm
from pydantic import TypeAdapter

def parse_as[T](tp: TypeForm[T], raw: str | bytes) -> T:
    return TypeAdapter(tp).validate_json(raw)

repos = parse_as(list[Repo], raw_bytes)          # list[Repo]
limit = parse_as(int | None, b"null")            # int | None
```

## 14. Forward references, deferred annotations, lazy imports

```python
# annotations are evaluated lazily, on access (PEP 649/749, 3.14+)
# no quotes, no `from __future__ import annotations` needed
class Node:
    def __init__(self, parent: Node | None = None) -> None:
        self.parent = parent
        self.children: list[Node] = []

# heavy imports used in annotations: 3.15 lazy import (PEP 810)
lazy import pandas as pd             # nothing loaded until pd.<attr> is evaluated

def summarize(df: pd.DataFrame) -> dict[str, float]:
    return df.describe().loc["mean"].to_dict()     # first real use triggers the import

# circular imports, or modules that must never load at runtime: TYPE_CHECKING still works
from typing import TYPE_CHECKING
if TYPE_CHECKING:
    from myapp.models import User

def display_name(user: User) -> str: ...

# introspection without failing on unresolved names
import annotationlib
annotationlib.get_annotations(display_name, format=annotationlib.Format.FORWARDREF)
annotationlib.get_annotations(display_name, format=annotationlib.Format.STRING)
```

`lazy import` is module-level only (a SyntaxError inside functions or classes). Prefer it to `TYPE_CHECKING` for heavy dependencies: one import line, valid at runtime, and checkers see a normal import.

## 15. Escape hatches

```python
from typing import Any, cast

data = cast(dict[str, int], json.loads(raw))   # trust me, no runtime check
value = some_untyped_call()  # type: ignore[no-untyped-call]   # always include the code
x: Any = legacy()                               # contain Any at the boundary, convert fast

# stubs for an untyped module you depend on: stubs/legacy_vendor_sdk/__init__.pyi
# [tool.mypy] mypy_path = "stubs"
```

## 16. Cheat sheet

| Need | Write |
|---|---|
| optional | `str \| None` |
| any iterable input | `Iterable[T]` |
| read-only dict input | `Mapping[K, V]` |
| function value | `Callable[[int, str], bool]` |
| any args | `Callable[..., R]` |
| generator | `Iterator[T]` or `Generator[Y, S, R]` |
| async generator | `AsyncIterator[T]` |
| coroutine function | `Callable[P, Awaitable[R]]` |
| class itself | `type[T]` |
| fixed choices | `Literal["a", "b"]` or `StrEnum` |
| never returns | `NoReturn` / `Never` |
| fluent method | `-> Self` |
| constant | `Final` |
| exhaustiveness | `assert_never(x)` |
| distinct int ids | `NewType` |
| JSON shape | `TypedDict` (static) / pydantic (runtime) |
| exact JSON shape | `TypedDict` with `closed=True` |
| immutable, hashable mapping | `frozendict[K, V]` |
| type expression as argument | `TypeForm[T]` |
| duck type | `Protocol` |
