# Python 3 Idioms and Design Patterns

Dec 24, 2026

Pythonic design on 3.15: the data model, protocols, descriptors, GoF patterns without the ceremony, error-handling idioms, and `match`. Assumes Scripting Guide basics, Toolbox §decorators/dataclasses, Type Hints Guide §protocols.

## Contents

- [1. Principles](#1-principles)
- [2. Data model: the dunder contract](#2-data-model-the-dunder-contract)
- [3. Container protocol](#3-container-protocol)
- [4. Context managers and callables](#4-context-managers-and-callables)
- [5. Iteration protocol and generator pipelines](#5-iteration-protocol-and-generator-pipelines)
- [6. Descriptors](#6-descriptors)
- [7. `__init_subclass__` plugin registries and class decorators](#7-__init_subclass__-plugin-registries-and-class-decorators)
- [8. Metaclasses: when (not)](#8-metaclasses-when-not)
- [9. Composition over inheritance; Protocol vs ABC; mixins](#9-composition-over-inheritance-protocol-vs-abc-mixins)
- [10. GoF patterns, the Python way](#10-gof-patterns-the-python-way)
  - [Strategy: functions](#strategy-functions)
  - [Command: callables + `partial`](#command-callables--partial)
  - [Factory: alternative constructors and registries](#factory-alternative-constructors-and-registries)
  - [Singleton: module or `cache`](#singleton-module-or-cache)
  - [Observer: callbacks / signals](#observer-callbacks--signals)
  - [Decorator: functions and wrapper classes](#decorator-functions-and-wrapper-classes)
  - [Adapter: Protocol + small class](#adapter-protocol--small-class)
  - [Template method: hooks vs higher-order functions](#template-method-hooks-vs-higher-order-functions)
  - [Builder: kwargs and `replace`](#builder-kwargs-and-replace)
  - [State: enum + `match`](#state-enum--match)
  - [Visitor: `singledispatch` / `match`](#visitor-singledispatch--match)
  - [Repository and Unit of Work](#repository-and-unit-of-work)
  - [Dependency injection without a framework](#dependency-injection-without-a-framework)
- [11. Error-handling idioms](#11-error-handling-idioms)
  - [Custom hierarchy, chaining, notes](#custom-hierarchy-chaining-notes)
  - [ExceptionGroup: report several failures](#exceptiongroup-report-several-failures)
- [12. Immutability](#12-immutability)
- [13. `functools` and `operator`](#13-functools-and-operator)
- [14. `contextlib`](#14-contextlib)
- [15. Sentinel objects](#15-sentinel-objects)
- [16. `match` patterns for design](#16-match-patterns-for-design)
- [17. Design-level anti-patterns](#17-design-level-anti-patterns)
- [18. Cheat sheet](#18-cheat-sheet)

## 1. Principles

| Java habit | Pythonic replacement |
|---|---|
| interface + 5 implementations | `Callable` / `Protocol` + plain functions |
| getters/setters | public attribute; `property` only when logic appears |
| Singleton class | module-level object, `functools.cache` |
| Builder | keyword args, `dataclasses.replace` |
| Visitor | `singledispatch` / `match` |
| `AbstractFactory` | dict registry, classmethod constructors |
| DI container | constructor args + one composition root |
| checked exceptions / error codes | exceptions; `EAFP` |
| deep inheritance | composition, `Protocol` |

Rule: if a "pattern class" has one method and no state, it is a function.

## 2. Data model: the dunder contract

```python
from dataclasses import dataclass
from decimal import Decimal
from functools import total_ordering


@total_ordering
@dataclass(frozen=True, slots=True)       # eq + hash + repr generated; frozen => hashable
class Money:
    amount: Decimal
    currency: str = "EUR"

    def __post_init__(self) -> None:
        if self.amount.as_tuple().exponent < -2:      # type: ignore[operator]
            raise ValueError("max 2 decimal places")

    def __lt__(self, other: object) -> bool:
        if not isinstance(other, Money):
            return NotImplemented                     # NOT False/raise: lets Python try the reflected op
        if self.currency != other.currency:
            raise ValueError("currency mismatch")
        return self.amount < other.amount

    def __add__(self, other: object) -> "Money":
        if not isinstance(other, Money) or other.currency != self.currency:
            return NotImplemented
        return Money(self.amount + other.amount, self.currency)

    def __bool__(self) -> bool:                       # truthiness: zero money is falsy
        return bool(self.amount)

    def __format__(self, spec: str) -> str:           # f"{price:>10}" / f"{price:short}"
        if spec == "short":
            return f"{self.amount}{self.currency}"
        return f"{self.amount:{spec}} {self.currency}" if spec else f"{self.amount} {self.currency}"


a, b = Money(Decimal("9.99")), Money(Decimal("20.00"))
print(a < b, a >= b, max(a, b), a + b)       # True False Money(amount=Decimal('20.00'), currency='EUR') Money(amount=Decimal('29.99'), currency='EUR')
print(f"{a:short} | {b:>8}", bool(Money(Decimal("0"))))   # 9.99EUR |    20.00 EUR False
```

Contracts:

| Rule | Why |
|---|---|
| `a == b` implies `hash(a) == hash(b)` | dict/set correctness |
| define `__eq__` without `__hash__` => class becomes unhashable | Python sets `__hash__ = None` |
| mutable objects should not be hashable | hash must be stable while in a set |
| `__repr__` unambiguous, `__str__` for users | `repr` shows in logs/debuggers; falls back for `str` |
| return `NotImplemented` from binary ops on foreign types | enables reflected ops and a proper `TypeError` |
| `@total_ordering`: define `__eq__` + one of `<,<=,>,>=` | derives the rest (slower than hand-written; use `order=True` on dataclasses when field order is the ordering) |

Hand-written `__eq__`/`__hash__` pair:

```python
class ApiKey:
    __slots__ = ("_prefix", "_secret")

    def __init__(self, prefix: str, secret: str) -> None:
        self._prefix, self._secret = prefix, secret

    def __repr__(self) -> str:
        return f"ApiKey(prefix={self._prefix!r}, secret='***')"   # never leak secret in repr

    def __eq__(self, other: object) -> bool:
        if not isinstance(other, ApiKey):
            return NotImplemented
        return (self._prefix, self._secret) == (other._prefix, other._secret)

    def __hash__(self) -> int:
        return hash((self._prefix, self._secret))                  # same fields as __eq__


print(ApiKey("pk_live", "s3cr3t"), {ApiKey("a", "b")} == {ApiKey("a", "b")})
# ApiKey(prefix='pk_live', secret='***') True
```

## 3. Container protocol

Implement `__len__` + `__getitem__` and you get indexing, slicing, `in`, iteration fallback, `reversed`. Add `__iter__`/`__contains__` when you can be faster.

```python
from collections.abc import Iterator
from dataclasses import dataclass, field


@dataclass(frozen=True, slots=True)
class LineItem:
    sku: str
    qty: int
    unit_cents: int


@dataclass(slots=True)
class Cart:
    _items: list[LineItem] = field(default_factory=list)

    def add(self, item: LineItem) -> None:
        self._items.append(item)

    def __len__(self) -> int:
        return len(self._items)

    def __getitem__(self, idx: int | slice) -> LineItem | list[LineItem]:
        return self._items[idx]

    def __iter__(self) -> Iterator[LineItem]:
        return iter(self._items)

    def __contains__(self, sku: object) -> bool:      # `"A1" in cart` by SKU, not by item
        return any(i.sku == sku for i in self._items)

    def __bool__(self) -> bool:
        return bool(self._items)


cart = Cart()
cart.add(LineItem("A1", 2, 500))
cart.add(LineItem("B7", 1, 1250))
print(len(cart), "A1" in cart, cart[0].sku, [i.sku for i in cart[::-1]])   # 2 True A1 ['B7', 'A1']
print(sum(i.qty * i.unit_cents for i in cart), "empty" if not cart else "has items")   # 2250 has items
```

Need the full `Sequence`/`Mapping` API for free? Subclass `collections.abc.Sequence` and implement only `__getitem__` + `__len__`; you get `index`, `count`, `__contains__`, `__reversed__`.

## 4. Context managers and callables

```python
import time
from contextlib import AbstractContextManager
from types import TracebackType


class Stopwatch(AbstractContextManager["Stopwatch"]):
    def __enter__(self) -> "Stopwatch":
        self._t0 = time.perf_counter()
        return self

    def __exit__(
        self,
        exc_type: type[BaseException] | None,
        exc: BaseException | None,
        tb: TracebackType | None,
    ) -> bool | None:
        self.elapsed = time.perf_counter() - self._t0
        return None                       # falsy => exceptions propagate; True would swallow


with Stopwatch() as sw:
    sum(range(1_000_000))
print(f"{sw.elapsed * 1000:.1f} ms")
```

`__call__`: stateful callable, good for strategies/config-bound functions:

```python
from dataclasses import dataclass


@dataclass(frozen=True, slots=True)
class PercentDiscount:
    percent: int

    def __call__(self, subtotal_cents: int) -> int:
        return subtotal_cents * (100 - self.percent) // 100


ten_off = PercentDiscount(10)
print(ten_off(2250), callable(ten_off))   # 2025 True
```

## 5. Iteration protocol and generator pipelines

`for` calls `iter(x)` then `next()` until `StopIteration`. A generator function is the cheapest way to write an iterator; chain them lazily.

```python
import csv
import io
from collections.abc import Iterable, Iterator
from dataclasses import dataclass
from decimal import Decimal

RAW = """id,email,amount,status
1,ann@example.com,19.90,paid
2,bad-row,x,paid
3,bob@example.com,5.00,refunded
4,eve@example.com,120.00,paid
"""


@dataclass(frozen=True, slots=True)
class Payment:
    id: int
    email: str
    amount: Decimal
    status: str


def read_rows(f: Iterable[str]) -> Iterator[dict[str, str]]:
    yield from csv.DictReader(f)


def parse(rows: Iterable[dict[str, str]]) -> Iterator[Payment]:
    for row in rows:
        try:
            yield Payment(int(row["id"]), row["email"], Decimal(row["amount"]), row["status"])
        except ArithmeticError, ValueError:          # 3.14+: no parentheses needed (PEP 758)
            continue                                  # skip malformed


def only_paid(ps: Iterable[Payment]) -> Iterator[Payment]:
    return (p for p in ps if p.status == "paid")


def total(ps: Iterable[Payment]) -> Decimal:
    return sum((p.amount for p in ps), Decimal(0))


print(total(only_paid(parse(read_rows(io.StringIO(RAW))))))   # 139.90
```

Constant memory regardless of input size. Two more tools:

```python
from collections.abc import Iterator
from itertools import batched, islice


def chunked_ids(n: int) -> Iterator[int]:
    yield from range(n)


for batch in batched(chunked_ids(7), 3):       # 3.12+; tuples of up to 3
    print(batch)                                # (0, 1, 2) (3, 4, 5) (6,)

first_two = list(islice(chunked_ids(10**9), 2))  # never materializes 10**9
print(first_two)                                 # [0, 1]

lists = [[1, 2], [3], [4, 5]]
print([*xs for xs in lists])                    # 3.15: [1, 2, 3, 4, 5]
```

Generators as coroutines of state: `send()`/`yield` is rarely worth it now; use `async` (see Async and Concurrency) or a class.

## 6. Descriptors

An object with `__get__`/`__set__`/`__delete__` stored on a class. `property`, methods, `classmethod`, `cached_property` and `dataclass` fields are all built on this.

```python
from typing import Any, overload


class Bounded[T: (int, float)]:
    """Validated attribute, reusable across classes."""

    def __init__(self, lo: T, hi: T) -> None:
        self.lo, self.hi = lo, hi

    def __set_name__(self, owner: type, name: str) -> None:   # called at class creation
        self.name = name
        self.private = f"_{name}"

    @overload
    def __get__(self, obj: None, owner: type) -> "Bounded[T]": ...
    @overload
    def __get__(self, obj: object, owner: type) -> T: ...
    def __get__(self, obj: object | None, owner: type) -> Any:
        if obj is None:
            return self                                       # class access: Order.quantity
        return getattr(obj, self.private)

    def __set__(self, obj: object, value: T) -> None:
        if not self.lo <= value <= self.hi:
            raise ValueError(f"{self.name} must be in [{self.lo}, {self.hi}], got {value}")
        setattr(obj, self.private, value)


class Order:
    quantity = Bounded(1, 1000)
    discount = Bounded(0.0, 0.5)

    def __init__(self, quantity: int, discount: float = 0.0) -> None:
        self.quantity = quantity          # routed through Bounded.__set__
        self.discount = discount


o = Order(5)
o.quantity = 10
try:
    o.discount = 0.9
except ValueError as e:
    print(e)                              # discount must be in [0.0, 0.5], got 0.9
```

Data vs non-data descriptors: one with `__set__` (data) wins over the instance `__dict__`; one with only `__get__` (functions, `cached_property`) loses to it, which is why `cached_property` can overwrite itself.

How `cached_property` works, in 10 lines:

```python
from typing import Any, Callable


class lazy[T]:
    def __init__(self, fn: Callable[[Any], T]) -> None:
        self.fn = fn

    def __set_name__(self, owner: type, name: str) -> None:
        self.name = name

    def __get__(self, obj: Any, owner: type | None = None) -> T:
        if obj is None:
            return self                                  # type: ignore[return-value]
        value = self.fn(obj)
        obj.__dict__[self.name] = value                  # non-data descriptor: instance dict now shadows us
        return value


class Report:
    calls = 0

    @lazy
    def totals(self) -> dict[str, int]:
        Report.calls += 1
        return {"eu": 10, "us": 20}


r = Report()
r.totals, r.totals
print(Report.calls)        # 1
```

`functools.cached_property` needs `__dict__` (not usable with `slots=True` classes) and is not thread-safe since 3.12 (no lock; may compute twice).

## 7. `__init_subclass__` plugin registries and class decorators

No metaclass needed to hook subclass creation.

```python
from abc import ABC, abstractmethod
from decimal import Decimal
from typing import ClassVar


class PaymentProvider(ABC):
    registry: ClassVar[dict[str, type["PaymentProvider"]]] = {}
    name: ClassVar[str]

    def __init_subclass__(cls, /, key: str | None = None, **kw) -> None:
        super().__init_subclass__(**kw)
        if key is not None:                      # abstract intermediates skip registration
            PaymentProvider.registry[key] = cls
            cls.name = key

    @classmethod
    def create(cls, key: str, **config: str) -> "PaymentProvider":
        try:
            return cls.registry[key](**config)
        except KeyError:
            raise ValueError(f"unknown provider {key!r}; known: {sorted(cls.registry)}") from None

    @abstractmethod
    def charge(self, amount: Decimal, token: str) -> str: ...


class Stripe(PaymentProvider, key="stripe"):
    def __init__(self, api_key: str) -> None:
        self.api_key = api_key

    def charge(self, amount: Decimal, token: str) -> str:
        return f"stripe:ch_{token[:6]}:{amount}"


class Adyen(PaymentProvider, key="adyen"):
    def __init__(self, merchant: str) -> None:
        self.merchant = merchant

    def charge(self, amount: Decimal, token: str) -> str:
        return f"adyen:{self.merchant}:{amount}"


p = PaymentProvider.create("stripe", api_key="sk_test")
print(p.charge(Decimal("12.50"), "tok_abcdef123"))        # stripe:ch_tok_ab:12.50
print(sorted(PaymentProvider.registry))                    # ['adyen', 'stripe']
```

Class decorator for lighter-weight registration (no base class coupling):

```python
from collections.abc import Callable
from pathlib import Path
from typing import Protocol


class Exporter(Protocol):
    def export(self, rows: list[dict[str, object]], dest: Path) -> None: ...


EXPORTERS: dict[str, type[Exporter]] = {}


def exporter[C: type](ext: str) -> Callable[[C], C]:
    def deco(cls: C) -> C:
        EXPORTERS[ext] = cls
        return cls
    return deco


@exporter(".csv")
class CsvExporter:
    def export(self, rows: list[dict[str, object]], dest: Path) -> None:
        import csv
        with dest.open("w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=list(rows[0]))
            w.writeheader()
            w.writerows(rows)


@exporter(".json")
class JsonExporter:
    def export(self, rows: list[dict[str, object]], dest: Path) -> None:
        import json
        dest.write_text(json.dumps(rows, indent=2), encoding="utf-8")


print(sorted(EXPORTERS))      # ['.csv', '.json']
```

Both approaches register at import time: the module must be imported (entry points via `importlib.metadata.entry_points(group=...)` for real plugin discovery, see Packaging guide).

## 8. Metaclasses: when (not)

| Need | Use instead |
|---|---|
| register subclasses | `__init_subclass__` |
| validate/modify one class | class decorator |
| field descriptors naming | `__set_name__` |
| enforce abstract methods | `ABC` (its metaclass is `ABCMeta`) |
| change how the class *object* behaves (`len(Cls)`, `Cls[...]`, `Cls + x`, custom `__prepare__`, `__call__` interception) | metaclass |

Legit use: `Enum`, `ABCMeta`, ORMs/dataclass-likes that need `__prepare__` ordering or class-level operators. If you must, subclass `type`, keep it tiny, and expect conflicts when mixing with other metaclasses.

## 9. Composition over inheritance; Protocol vs ABC; mixins

```python
from dataclasses import dataclass
from typing import Protocol

# Inheritance: couples invoicing to the I/O mechanism, hard to test
#   class EmailingInvoice(Invoice, SmtpSender): ...

# Composition: collaborators injected, any object with .send() works


class Notifier(Protocol):
    def send(self, to: str, subject: str, body: str) -> None: ...


@dataclass(slots=True)
class InvoiceService:
    notifier: Notifier

    def issue(self, customer_email: str, total: str) -> None:
        self.notifier.send(customer_email, "Your invoice", f"Total due: {total}")
```

| | `Protocol` | `ABC` |
|---|---|---|
| typing | structural (duck), no import of the base | nominal |
| runtime check | only with `@runtime_checkable` (checks names, not signatures) | `isinstance` always; instantiation blocked if abstract methods are missing |
| shared code | none unless you subclass the protocol explicitly | template/helper methods inherited |
| use for | consumer-defined interfaces, third-party types, tests | a framework you control with shared behavior + enforced hooks |

Mixins: small, stateless, single-purpose, no `__init__`, listed before the main base.

```python
import json
from dataclasses import asdict, dataclass


class JsonMixin:
    def to_json(self) -> str:
        return json.dumps(asdict(self), default=str)    # type: ignore[call-overload]


@dataclass(slots=True)
class Customer(JsonMixin):
    id: int
    email: str


print(Customer(1, "ann@example.com").to_json())   # {"id": 1, "email": "ann@example.com"}
```

If a mixin needs the host's state, it is not a mixin: use composition or a function.

## 10. GoF patterns, the Python way

### Strategy: functions

```python
from collections.abc import Callable
from decimal import Decimal

type PricingRule = Callable[[Decimal], Decimal]


def standard(p: Decimal) -> Decimal: return p
def black_friday(p: Decimal) -> Decimal: return (p * Decimal("0.7")).quantize(Decimal("0.01"))
def loyalty(p: Decimal) -> Decimal: return (p * Decimal("0.95")).quantize(Decimal("0.01"))


def checkout(price: Decimal, rule: PricingRule = standard) -> Decimal:
    return rule(price)


RULES: dict[str, PricingRule] = {f.__name__: f for f in (standard, black_friday, loyalty)}
print(checkout(Decimal("100"), RULES["black_friday"]))   # 70.00
```

Java version: `interface PricingStrategy` + three classes + a context class. Use a class only when the strategy carries configuration (`PercentDiscount` in §4) or several cooperating methods.

### Command: callables + `partial`

```python
from collections import deque
from dataclasses import dataclass, field
from functools import partial
from collections.abc import Callable


@dataclass(slots=True)
class Undoable:
    do: Callable[[], None]
    undo: Callable[[], None]


@dataclass(slots=True)
class Editor:
    text: str = ""
    history: deque[Undoable] = field(default_factory=deque)

    def _set(self, value: str) -> None:
        self.text = value

    def insert(self, s: str) -> None:
        before = self.text
        cmd = Undoable(do=partial(self._set, before + s), undo=partial(self._set, before))
        cmd.do()
        self.history.append(cmd)

    def undo(self) -> None:
        if self.history:
            self.history.pop().undo()


ed = Editor()
ed.insert("Hello"); ed.insert(", world")
print(ed.text)      # Hello, world
ed.undo()
print(ed.text)      # Hello
```

Job queues are the same idea: `queue.put(partial(send_email, to, template))`.

### Factory: alternative constructors and registries

```python
import json
from dataclasses import dataclass
from datetime import UTC, datetime
from pathlib import Path
from typing import Self


@dataclass(frozen=True, slots=True)
class Event:
    kind: str
    at: datetime
    payload: frozendict[str, object]                  # 3.15 builtin

    @classmethod
    def now(cls, kind: str, **payload: object) -> Self:
        return cls(kind, datetime.now(UTC), frozendict(payload))

    @classmethod
    def from_json(cls, raw: str) -> Self:
        d = json.loads(raw)
        return cls(d["kind"], datetime.fromisoformat(d["at"]), frozendict(d["payload"]))

    @classmethod
    def from_file(cls, path: Path) -> Self:
        return cls.from_json(path.read_text(encoding="utf-8"))


e = Event.from_json('{"kind":"order.paid","at":"2026-12-24T10:00:00+00:00","payload":{"id":7}}')
print(e.kind, e.payload["id"])    # order.paid 7
```

`Self` keeps subclass types correct. Dict-of-callables registry (§7, §10 Strategy) replaces `switch`-factories.

### Singleton: module or `cache`

```python
# settings.py: the module itself is the singleton (imported once, per interpreter)
from functools import cache
from pathlib import Path
import tomllib


@cache
def load_settings(path: str = "app.toml") -> dict[str, object]:
    p = Path(path)
    return tomllib.loads(p.read_text(encoding="utf-8")) if p.exists() else {}


assert load_settings() is load_settings()    # same object; load_settings.cache_clear() in tests
```

Tests: inject settings as an argument instead of reaching for the global; hidden globals are what make singletons painful.

### Observer: callbacks / signals

```python
from collections import defaultdict
from collections.abc import Callable
from dataclasses import dataclass, field

type Handler[E] = Callable[[E], None]


@dataclass(frozen=True, slots=True)
class OrderPaid:
    order_id: int
    email: str


@dataclass(slots=True)
class EventBus:
    _handlers: dict[type, list[Callable]] = field(default_factory=lambda: defaultdict(list))

    def subscribe[E](self, event_type: type[E], handler: Handler[E]) -> Callable[[], None]:
        self._handlers[event_type].append(handler)
        return lambda: self._handlers[event_type].remove(handler)     # unsubscribe handle

    def publish(self, event: object) -> None:
        for h in list(self._handlers[type(event)]):                   # copy: handlers may unsubscribe
            h(event)


bus = EventBus()
unsub = bus.subscribe(OrderPaid, lambda e: print(f"email {e.email} about #{e.order_id}"))
bus.subscribe(OrderPaid, lambda e: print("update stock"))
bus.publish(OrderPaid(7, "ann@example.com"))     # email ann@example.com about #7 / update stock
unsub()
bus.publish(OrderPaid(8, "bob@example.com"))     # update stock
```

Handlers that hold bound methods keep their object alive; use `weakref.WeakMethod` for long-lived buses. For async, publish with `asyncio.TaskGroup` (Async and Concurrency).

### Decorator: functions and wrapper classes

```python
import functools
import logging
import time
from collections.abc import Callable

log = logging.getLogger(__name__)


def retry[**P, R](times: int = 3, on: tuple[type[Exception], ...] = (ConnectionError,), delay: float = 0.0):
    def deco(fn: Callable[P, R]) -> Callable[P, R]:
        @functools.wraps(fn)                      # keeps __name__, __doc__, __wrapped__
        def wrapper(*args: P.args, **kwargs: P.kwargs) -> R:
            for attempt in range(1, times + 1):
                try:
                    return fn(*args, **kwargs)
                except on as exc:
                    if attempt == times:
                        raise
                    log.warning("%s failed (%d/%d): %s", fn.__name__, attempt, times, exc)
                    time.sleep(delay)
            raise AssertionError("unreachable")
        return wrapper
    return deco


calls = 0

@retry(times=3, delay=0)
def fetch_rate() -> float:
    global calls
    calls += 1
    if calls < 3:
        raise ConnectionError("flaky")
    return 1.08


print(fetch_rate(), calls)    # 1.08 3
```

GoF Decorator (same interface, wraps an object) is a wrapper class + `__getattr__` delegation or explicit forwarding:

```python
from typing import Protocol


class Gateway(Protocol):
    def charge(self, cents: int) -> str: ...


class RealGateway:
    def charge(self, cents: int) -> str:
        return f"ok:{cents}"


class AuditedGateway:
    def __init__(self, inner: Gateway, sink: list[str]) -> None:
        self._inner, self._sink = inner, sink

    def charge(self, cents: int) -> str:
        result = self._inner.charge(cents)
        self._sink.append(f"charged {cents} -> {result}")
        return result


audit: list[str] = []
gw: Gateway = AuditedGateway(RealGateway(), audit)
gw.charge(500)
print(audit)    # ['charged 500 -> ok:500']
```

### Adapter: Protocol + small class

```python
from typing import Protocol


class VendorSmsClient:                      # third-party, can't change
    def dispatch(self, msisdn: str, text: str, *, priority: int = 0) -> dict[str, str]:
        return {"status": "queued", "to": msisdn}


class Notifier(Protocol):                   # what OUR code wants
    def send(self, to: str, message: str) -> None: ...


class SmsAdapter:
    def __init__(self, client: VendorSmsClient) -> None:
        self._client = client

    def send(self, to: str, message: str) -> None:
        resp = self._client.dispatch(to, message)
        if resp["status"] != "queued":
            raise RuntimeError(f"SMS rejected: {resp}")


def alert(n: Notifier) -> None:
    n.send("+48123456789", "Disk 95%")


alert(SmsAdapter(VendorSmsClient()))
```

For a single method, a lambda/closure is an adapter too: `notify = lambda to, m: client.dispatch(to, m)`.

### Template method: hooks vs higher-order functions

```python
from collections.abc import Callable, Iterable
from pathlib import Path


# Java style: subclass overrides steps
class Importer:
    def run(self, path: Path) -> int:
        n = 0
        for row in self.read(path):
            if self.validate(row):
                self.save(row)
                n += 1
        return n
    def read(self, path: Path) -> Iterable[dict[str, str]]: raise NotImplementedError
    def validate(self, row: dict[str, str]) -> bool: return True
    def save(self, row: dict[str, str]) -> None: raise NotImplementedError


# Pythonic: pass the varying steps
def run_import[Row](
    rows: Iterable[Row],
    save: Callable[[Row], None],
    validate: Callable[[Row], bool] = lambda _: True,
) -> int:
    n = 0
    for row in rows:
        if validate(row):
            save(row)
            n += 1
    return n


saved: list[dict[str, str]] = []
print(run_import([{"sku": "A"}, {"sku": ""}], saved.append, lambda r: bool(r["sku"])), saved)   # 1 [{'sku': 'A'}]
```

Keep inheritance-based template methods when the hooks share state and a framework owns the lifecycle (`unittest.TestCase.setUp`, Django views).

### Builder: kwargs and `replace`

```python
from dataclasses import dataclass, replace


@dataclass(frozen=True, slots=True, kw_only=True)
class HttpRequest:
    url: str
    method: str = "GET"
    headers: frozendict[str, str] = frozendict()
    timeout_s: float = 10.0
    retries: int = 0


base = HttpRequest(url="https://api.example.com/v1/orders")
post = replace(base, method="POST", headers=base.headers | {"Content-Type": "application/json"})
print(post.method, dict(post.headers), base.method)    # POST {'Content-Type': 'application/json'} GET
```

Defaults + keyword-only + immutability + `replace` is the whole builder. Reach for a real builder only for multi-step validated assembly (SQL/query builders: chain methods returning new objects).

### State: enum + `match`

```python
from enum import Enum, auto


class OrderState(Enum):
    NEW = auto()
    PAID = auto()
    SHIPPED = auto()
    CANCELLED = auto()


class Transition(Exception): ...


def advance(state: OrderState, event: str) -> OrderState:
    match state, event:
        case OrderState.NEW, "pay":
            return OrderState.PAID
        case OrderState.PAID, "ship":
            return OrderState.SHIPPED
        case OrderState.NEW | OrderState.PAID, "cancel":
            return OrderState.CANCELLED
        case _:
            raise Transition(f"{event!r} not allowed in {state.name}")


s = advance(advance(OrderState.NEW, "pay"), "ship")
print(s.name)    # SHIPPED
try:
    advance(s, "cancel")
except Transition as e:
    print(e)     # 'cancel' not allowed in SHIPPED
```

Table-driven alternative when transitions are data: `TRANSITIONS: dict[tuple[State, str], State]`. State classes only when each state has substantial behavior.

### Visitor: `singledispatch` / `match`

```python
from dataclasses import dataclass
from functools import singledispatch


@dataclass(frozen=True, slots=True)
class Circle:
    r: float

@dataclass(frozen=True, slots=True)
class Rect:
    w: float
    h: float

type Shape = Circle | Rect


@singledispatch
def area(shape: object) -> float:
    raise NotImplementedError(type(shape).__name__)

@area.register
def _(shape: Circle) -> float:           # dispatch on annotation (3.7+)
    return 3.14159 * shape.r**2

@area.register
def _(shape: Rect) -> float:
    return shape.w * shape.h


def perimeter(shape: Shape) -> float:    # closed set: match is simpler and type-checked for exhaustiveness
    match shape:
        case Circle(r):
            return 2 * 3.14159 * r
        case Rect(w, h):
            return 2 * (w + h)


print(area(Rect(2, 3)), perimeter(Circle(1.0)))     # 6 6.28318
```

`singledispatch` is open for extension (register from other modules); `match` is best for a closed union. For methods: `functools.singledispatchmethod`.

```python
from functools import singledispatchmethod


class Renderer:
    @singledispatchmethod
    def render(self, value: object) -> str:
        return repr(value)

    @render.register
    def _(self, value: int) -> str:
        return f"{value:,}"

    @render.register
    def _(self, value: list) -> str:
        return ", ".join(self.render(v) for v in value)


print(Renderer().render([1_000_000, "x"]))    # 1,000,000, 'x'
```

### Repository and Unit of Work

```python
import sqlite3
from dataclasses import dataclass
from types import TracebackType
from typing import Protocol, Self


@dataclass(frozen=True, slots=True)
class User:
    id: int
    email: str


class UserRepository(Protocol):
    def add(self, user: User) -> None: ...
    def get(self, id: int) -> User | None: ...


class SqliteUserRepository:
    def __init__(self, conn: sqlite3.Connection) -> None:
        self._c = conn

    def add(self, user: User) -> None:
        self._c.execute("INSERT INTO users(id, email) VALUES (?, ?)", (user.id, user.email))

    def get(self, id: int) -> User | None:
        row = self._c.execute("SELECT id, email FROM users WHERE id = ?", (id,)).fetchone()
        return User(*row) if row else None


class InMemoryUserRepository:                 # for unit tests
    def __init__(self) -> None:
        self._d: dict[int, User] = {}
    def add(self, user: User) -> None: self._d[user.id] = user
    def get(self, id: int) -> User | None: return self._d.get(id)


class UnitOfWork:
    users: UserRepository

    def __init__(self, dsn: str = ":memory:") -> None:
        self._dsn = dsn

    def __enter__(self) -> Self:
        self._conn = sqlite3.connect(self._dsn)
        self._conn.execute("CREATE TABLE IF NOT EXISTS users(id INTEGER PRIMARY KEY, email TEXT UNIQUE)")
        self.users = SqliteUserRepository(self._conn)
        return self

    def commit(self) -> None:
        self._conn.commit()

    def __exit__(self, exc_type: type[BaseException] | None, exc: BaseException | None,
                 tb: TracebackType | None) -> None:
        if exc_type is not None:
            self._conn.rollback()             # any exception => rollback; commit must be explicit
        self._conn.close()


def register(uow: UnitOfWork, id: int, email: str) -> None:
    with uow as u:
        u.users.add(User(id, email))
        u.commit()


register(UnitOfWork(), 1, "ann@example.com")
```

The service takes a `UnitOfWork`; tests pass one with in-memory repos. SQL specifics: Databases and SQL guide.

### Dependency injection without a framework

```python
from dataclasses import dataclass
from decimal import Decimal
from typing import Protocol


class Gateway(Protocol):
    def charge(self, cents: int) -> str: ...

class Mailer(Protocol):
    def send(self, to: str, subject: str, body: str) -> None: ...


@dataclass(slots=True)
class CheckoutService:
    gateway: Gateway
    mailer: Mailer

    def pay(self, email: str, amount: Decimal) -> str:
        ref = self.gateway.charge(int(amount * 100))
        self.mailer.send(email, "Receipt", f"Ref {ref}")
        return ref


# composition root: the ONE place that knows concrete classes
def build_service(env: str) -> CheckoutService:
    if env == "prod":
        return CheckoutService(gateway=StripeGateway(), mailer=SmtpMailer())    # noqa: F821
    return CheckoutService(gateway=FakeGateway(), mailer=FakeMailer())          # noqa: F821


# tests: plain fakes, no patching
class FakeGateway:
    def charge(self, cents: int) -> str: return f"fake-{cents}"

class FakeMailer:
    def __init__(self) -> None: self.sent: list[tuple[str, str, str]] = []
    def send(self, to: str, subject: str, body: str) -> None: self.sent.append((to, subject, body))


svc = CheckoutService(FakeGateway(), FakeMailer())
print(svc.pay("ann@example.com", Decimal("19.90")))   # fake-1990
```

Pass dependencies via constructors/arguments; `unittest.mock.patch` is the smell that you did not.

## 11. Error-handling idioms

EAFP (try, then handle) over LBYL (check, then act): race-free and usually faster on the happy path.

```python
import json
from pathlib import Path

class ConfigError(Exception): ...


# LBYL: TOCTOU race, two syscalls
def load_config_lbyl(path: Path) -> str | None:
    if path.exists() and path.is_file():
        return path.read_text(encoding="utf-8")
    return None


# EAFP
def load_config(path: Path) -> dict[str, object]:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {}
    except json.JSONDecodeError as e:
        raise ConfigError(f"{path}: invalid JSON at line {e.lineno}") from e
```

LBYL is right when the check is cheap and failure is common, or exceptions would hide bugs (`if key in d` for a hot, expected miss; prefer `d.get`).

### Custom hierarchy, chaining, notes

```python
import sqlite3


class AppError(Exception):
    """Base for everything this service raises deliberately."""

class PaymentError(AppError): ...
class CardDeclined(PaymentError):
    def __init__(self, code: str) -> None:
        super().__init__(f"card declined: {code}")
        self.code = code
class GatewayUnavailable(PaymentError): ...


def charge(card: str) -> None:
    try:
        raise ConnectionResetError("peer reset")          # low-level failure
    except OSError as e:
        raise GatewayUnavailable("payment gateway unreachable") from e   # keep cause: __cause__
    # `from None` suppresses the context when the low-level detail is noise


try:
    charge("4242")
except PaymentError as e:
    e.add_note("order_id=1042")                           # 3.11+: attach context without wrapping
    e.add_note("retry after 30s")
    print(type(e.__cause__).__name__, e.__notes__)        # ConnectionResetError ['order_id=1042', 'retry after 30s']
```

Rules: derive from one base so callers can `except AppError`; never `except:`/`except Exception: pass`; catch the narrowest type; do not use exceptions for ordinary flow in hot loops; don't put business data only in message strings (carry attributes like `code`).

### ExceptionGroup: report several failures

```python
from decimal import Decimal, InvalidOperation


def validate_order(raw: dict[str, str]) -> None:
    errors: list[Exception] = []
    try:
        if Decimal(raw["amount"]) <= 0:
            errors.append(ValueError("amount must be positive"))
    except InvalidOperation:
        errors.append(ValueError("amount not a number"))
    if "@" not in raw.get("email", ""):
        errors.append(ValueError("invalid email"))
    if "sku" not in raw:
        errors.append(KeyError("sku"))
    if errors:
        raise ExceptionGroup("invalid order", errors)


try:
    validate_order({"amount": "abc", "email": "x"})
except* ValueError as eg:
    print([str(e) for e in eg.exceptions])     # ['amount not a number', 'invalid email']
except* KeyError as eg:
    print("missing:", eg.exceptions)           # missing: (KeyError('sku'),)
```

`except*` splits the group by type; unmatched parts re-raise. Use groups for "collect all", not for single errors.

## 12. Immutability

| Tool | Notes |
|---|---|
| `@dataclass(frozen=True, slots=True)` | shallow immutable; `replace()` for copies |
| `tuple`, `frozenset` | immutable sequence/set; tuple holding a list is only shallow-immutable |
| `frozendict` (3.15 builtin) | hashable if all values are; `|` returns a new frozendict; `dict(fd)` to thaw |
| `types.MappingProxyType` | read-only *view* of a dict; the underlying dict can still change |
| `NamedTuple` | immutable + tuple unpacking + ordering |

```python
from dataclasses import dataclass, replace

prices = frozendict({"basic": 9, "pro": 29})
bumped = prices | {"pro": 39}
print(prices["pro"], bumped["pro"], hash(prices) == hash(frozendict(basic=9, pro=29)))   # 29 39 True
try:
    prices["team"] = 99                                  # type: ignore[index]
except TypeError as e:
    print(type(e).__name__)                              # TypeError


@dataclass(frozen=True, slots=True)
class Plan:
    name: str
    features: frozenset[str] = frozenset()


pro = Plan("pro", frozenset({"sso", "audit"}))
cache = {pro: "cached-render"}                           # hashable => usable as dict key
print(replace(pro, name="pro-annual").features == pro.features)    # True
```

Immutable value objects are safe to share across threads and cache with `functools.cache`.

## 13. `functools` and `operator`

```python
import operator
from functools import partial, reduce, wraps
from collections import Counter
from dataclasses import dataclass

# partial: pre-bind arguments (picklable, introspectable, unlike lambdas)
def fmt_price(cents: int, *, currency: str, locale: str = "en") -> str:
    return f"{cents / 100:.2f} {currency}"

eur = partial(fmt_price, currency="EUR")
print(eur(1990))                                          # 19.90 EUR

# reduce: fold; prefer sum/min/max/any/all/math.prod when they exist
merged = reduce(operator.or_, [{"a": 1}, {"b": 2}, {"a": 3}], {})
print(merged)                                             # {'a': 3, 'b': 2}

# operator replaces trivial lambdas and is faster
@dataclass(slots=True)
class Invoice:
    customer: str
    total: int
    due: str

invoices = [Invoice("zed", 50, "2027-01-10"), Invoice("amy", 70, "2027-01-02"), Invoice("amy", 20, "2027-01-05")]
by_due = sorted(invoices, key=operator.attrgetter("due"))
by_cust_then_total = sorted(invoices, key=operator.attrgetter("customer", "total"))
print([i.due for i in by_due], [(i.customer, i.total) for i in by_cust_then_total])

rows = [{"sku": "A", "qty": 2}, {"sku": "B", "qty": 1}]
print(sorted(rows, key=operator.itemgetter("qty"))[0]["sku"])        # B
print(list(map(operator.methodcaller("upper"), ["a", "b"])))        # ['A', 'B']
```

`wraps` for decorators: §10 Decorator. `cache`/`lru_cache`: Singleton above; only on pure functions with hashable args. Also `functools.cached_property` (§6), `singledispatch` (§10 Visitor), `total_ordering` (§2).

## 14. `contextlib`

```python
import os
import tempfile
from contextlib import ExitStack, chdir, contextmanager, suppress
from pathlib import Path


# @contextmanager: generator-based; try/finally around yield for cleanup
@contextmanager
def atomic_write(path: Path):
    tmp = path.with_suffix(path.suffix + ".tmp")
    with tmp.open("w", encoding="utf-8") as f:
        try:
            yield f
        except BaseException:
            tmp.unlink(missing_ok=True)
            raise
    os.replace(tmp, path)                                  # atomic on the same filesystem


# ExitStack: a dynamic number of contexts
def concat_files(paths: list[Path], out: Path) -> None:
    with ExitStack() as stack:
        files = [stack.enter_context(p.open(encoding="utf-8")) for p in paths]
        stack.callback(print, f"closed {len(files)} files")   # arbitrary cleanup, LIFO
        with atomic_write(out) as w:
            for f in files:
                w.write(f.read())


with tempfile.TemporaryDirectory() as d:
    root = Path(d)
    (root / "a.txt").write_text("A\n", encoding="utf-8")
    (root / "b.txt").write_text("B\n", encoding="utf-8")
    concat_files([root / "a.txt", root / "b.txt"], root / "all.txt")   # closed 2 files

    with chdir(root):                                      # 3.11+: restores cwd on exit
        print(Path("all.txt").read_text(encoding="utf-8").split())     # ['A', 'B']

    with suppress(FileNotFoundError):                      # explicit "ignore this one error"
        (root / "missing.txt").unlink()
```

`suppress` only for a narrow, truly ignorable error on a single statement. Async twins: `asynccontextmanager`, `AsyncExitStack`.

## 15. Sentinel objects

`None` is often a legitimate value; use a dedicated sentinel to mean "not provided".

```python
from typing import Final, final


@final
class _Missing:
    __slots__ = ()
    def __repr__(self) -> str: return "<MISSING>"

MISSING: Final = _Missing()


def update_user(user_id: int, *, nickname: str | None | _Missing = MISSING) -> dict[str, object]:
    patch: dict[str, object] = {"id": user_id}
    if nickname is not MISSING:                  # None => "clear it", MISSING => "leave it"
        patch["nickname"] = nickname
    return patch


print(update_user(1), update_user(1, nickname=None), update_user(1, nickname="annie"))
# {'id': 1} {'id': 1, 'nickname': None} {'id': 1, 'nickname': 'annie'}
```

Quick alternative: `_MISSING = object()` (worse repr and typing). Use `is`, never `==`.

## 16. `match` patterns for design

```python
from dataclasses import dataclass
from decimal import Decimal


@dataclass(frozen=True, slots=True)
class Card:
    last4: str

@dataclass(frozen=True, slots=True)
class BankTransfer:
    iban: str

@dataclass(frozen=True, slots=True)
class Wallet:
    provider: str
    balance: Decimal

type Method = Card | BankTransfer | Wallet     # @dataclass generates __match_args__ = fields in order


def fee(method: Method, amount: Decimal) -> Decimal:
    match method:
        case Card(last4) if last4.startswith("0000"):      # guard
            raise ValueError("test card in prod")
        case Card():
            return amount * Decimal("0.029") + Decimal("0.30")
        case BankTransfer(iban) if iban.startswith("PL"):
            return Decimal(0)
        case BankTransfer():
            return Decimal("1.50")
        case Wallet(provider="paypal" | "applepay") as w:   # keyword + or-pattern + capture
            return amount * Decimal("0.035") if w.balance >= amount else Decimal("0.5")
        case Wallet():
            return Decimal("0.5")


print(fee(BankTransfer("PL61109010140000071219812874"), Decimal(100)))     # 0
```

Mapping and sequence patterns for parsed data (JSON events):

```python
def route(event: dict[str, object]) -> str:
    match event:
        case {"type": "order.paid", "data": {"id": int(oid), "amount": float(a)}} if a > 0:
            return f"fulfil {oid}"
        case {"type": "order.refunded", "data": {"id": int(oid), **rest}}:    # **rest = remaining keys
            return f"refund {oid} extras={sorted(rest)}"
        case {"type": str(t)}:
            return f"ignored {t}"
        case _:
            return "malformed"


def cmd(argv: list[str]) -> str:
    match argv:
        case ["deploy", env]:
            return f"deploy to {env}"
        case ["deploy", env, *flags] if "--dry" in flags:
            return f"dry-run {env}"
        case ["logs", ("api" | "worker") as svc, *_]:
            return f"tail {svc}"
        case []:
            return "usage"
        case _:
            return "unknown"


print(route({"type": "order.paid", "data": {"id": 7, "amount": 9.5}}))     # fulfil 7
print(route({"type": "order.refunded", "data": {"id": 7, "reason": "dup"}}))   # refund 7 extras=['reason']
print(cmd(["deploy", "prod", "--dry"]), cmd(["logs", "api"]))              # dry-run prod tail api
```

Custom `__match_args__` for non-dataclasses: `__match_args__ = ("x", "y")`. Plain names in patterns capture; to compare to a constant use dotted names (`Status.OK`) or literals. Use `assert_never` in the `case _` to get exhaustiveness checks (Type Hints Guide).

## 17. Design-level anti-patterns

| Anti-pattern | Fix |
|---|---|
| `isinstance` chains over your own types | `match`, `singledispatch`, or polymorphism |
| God class (`Manager`, `Utils`, `Helper`) | split by responsibility; module of functions |
| `getX()/setX()` boilerplate | public attribute; `property` later without breaking callers |
| Inheritance for code reuse (`class UserList(list)` with domain logic) | wrap a list; implement the protocol you need |
| Inheritance depth > 2, diamond hierarchies | composition; `Protocol` |
| Class with only `__init__` + one method | function / `partial` |
| Class with only static methods | module |
| Global mutable state / hidden singletons | pass dependencies; composition root |
| `**kwargs` passthrough everywhere | explicit keyword-only parameters, `TypedDict`/dataclass |
| Returning `None` / `-1` / `False` for errors | raise; or return `X | None` when absence is normal |
| Stringly-typed states/kinds | `Enum`, `Literal` |
| Metaclass for a decorator's job | §8 |
| Mutable default arguments | see Common Pitfalls |

## 18. Cheat sheet

| Need | Reach for |
|---|---|
| debuggable object | `__repr__` (dataclass gives it) |
| value object | `@dataclass(frozen=True, slots=True)` |
| ordering | `order=True` or `@total_ordering` |
| custom collection | `collections.abc` base + `__len__`/`__getitem__` |
| lazy transform of big data | generator pipeline |
| reusable validated field | descriptor with `__set_name__` |
| subclass registry | `__init_subclass__` |
| swap behavior | pass a function (`Callable`/`PricingRule`) |
| queued/undoable action | `partial` / closure |
| multiple constructors | `@classmethod` returning `Self` |
| process-wide config | module-level or `@cache` function |
| events | callback list / bus |
| cross-cutting concern | decorator + `functools.wraps` |
| third-party API mismatch | `Protocol` + adapter class |
| config object with variants | `kw_only` dataclass + `replace` |
| finite state machine | `Enum` + `match` or transition dict |
| operation over type union | `match` (closed) / `singledispatch` (open) |
| DB access abstraction | repository + unit of work |
| dependencies | constructor injection + composition root |
| failure context | `raise X from e`, `add_note`, custom base exception |
| multiple errors | `ExceptionGroup` + `except*` |
| "argument not given" | sentinel object |
| dynamic cleanup | `ExitStack` |
| immutable mapping | `frozendict` (3.15) |

Checklist: Can this class be a function? Is `__eq__` paired with `__hash__`? Do binary dunders return `NotImplemented`? Are collaborators injected? Does every `raise` in an `except` use `from`? Does `except` name the narrowest type?
