# Python 3 Testing Guide

Dec 24, 2026

pytest in depth: fixtures, parametrize, test doubles, HTTP/time/async, property-based tests, CLIs, coverage, CI. Goes deeper than Toolbox §6.

## Contents

- [1. Setup](#1-setup)
- [2. Assertions](#2-assertions)
- [3. Fixtures](#3-fixtures)
- [4. Parametrize](#4-parametrize)
- [5. Test doubles](#5-test-doubles)
- [6. HTTP, time, files, logs](#6-http-time-files-logs)
- [7. Async tests](#7-async-tests)
- [8. Property-based testing (Hypothesis)](#8-property-based-testing-hypothesis)
- [9. Testing CLIs](#9-testing-clis)
- [10. Golden files](#10-golden-files)
- [11. Markers, selection, parallel](#11-markers-selection-parallel)
- [12. Coverage](#12-coverage)
- [13. CI (GitHub Actions)](#13-ci-github-actions)
- [14. Command cheat sheet](#14-command-cheat-sheet)
- [15. Rules of thumb](#15-rules-of-thumb)

## 1. Setup

```bash
uv add --dev pytest pytest-cov pytest-mock pytest-asyncio pytest-xdist hypothesis time-machine
```

```text
shop/
├── pyproject.toml
├── src/shop/
│   ├── __init__.py
│   ├── pricing.py
│   ├── orders.py
│   └── cli.py
└── tests/
    ├── conftest.py          # shared fixtures, auto-discovered, never imported
    ├── unit/
    └── integration/
```

```toml
# pyproject.toml
[tool.pytest.ini_options]
minversion = "8.0"
testpaths = ["tests"]
addopts = "-ra --strict-markers --strict-config --import-mode=importlib"
xfail_strict = true                         # an xfail that passes = failure
filterwarnings = [
    "error",                                # every warning fails the test...
    "ignore::DeprecationWarning:botocore.*",# ...except known third-party noise
]
markers = [
    "slow: long-running (deselect with -m 'not slow')",
    "integration: needs external services",
]
asyncio_mode = "auto"
asyncio_default_fixture_loop_scope = "function"
```

## 2. Assertions

```python
# src/shop/pricing.py
from collections.abc import Iterable
from dataclasses import dataclass
from decimal import ROUND_HALF_UP, Decimal

CENT = Decimal("0.01")

@dataclass(frozen=True, slots=True)
class LineItem:
    sku: str
    unit_price: Decimal
    qty: int

def total(items: Iterable[LineItem], discount_pct: Decimal = Decimal(0)) -> Decimal:
    if not 0 <= discount_pct <= 100:
        raise ValueError(f"discount must be 0..100, got {discount_pct}")
    gross = sum((i.unit_price * i.qty for i in items), Decimal(0))
    return (gross * (100 - discount_pct) / 100).quantize(CENT, rounding=ROUND_HALF_UP)
```

```python
# tests/unit/test_pricing.py
import math
import warnings
from decimal import Decimal

import pytest

from shop.pricing import LineItem, total

ITEMS = [LineItem("A", Decimal("10.00"), 2), LineItem("B", Decimal("5.50"), 1)]

def test_total_applies_discount():
    assert total(ITEMS, Decimal(10)) == Decimal("22.95")   # plain assert, rich diff on failure

def test_rejects_bad_discount():
    with pytest.raises(ValueError, match=r"0\.\.100") as exc_info:   # match = re.search
        total(ITEMS, Decimal(101))
    assert "101" in str(exc_info.value)

def test_floats():
    assert 0.1 + 0.2 == pytest.approx(0.3)
    assert [0.1 + 0.2, 1 / 3] == pytest.approx([0.3, 0.3333], abs=1e-3)
    assert math.isclose(1e-10, 0, abs_tol=1e-9)

def test_deprecation_warning():
    with pytest.warns(DeprecationWarning, match="use total"):
        warnings.warn("use total()", DeprecationWarning, stacklevel=1)

def test_exception_group():
    with pytest.raises(ExceptionGroup) as exc_info:
        raise ExceptionGroup("batch", [ValueError("x"), KeyError("y")])
    assert exc_info.group_contains(ValueError)
    assert exc_info.group_contains(KeyError, match="y")
    # pytest 8.4+: with pytest.RaisesGroup(ValueError, KeyError): ...
```

## 3. Fixtures

Code under test, used through the rest of the guide:

```python
# src/shop/orders.py
import itertools
import sqlite3
from dataclasses import dataclass, replace
from typing import Protocol

@dataclass(frozen=True, slots=True)
class Order:
    id: int
    customer: str
    total_cents: int
    charge_id: str | None = None

class OrderRepo(Protocol):
    def add(self, customer: str, total_cents: int) -> Order: ...
    def get(self, order_id: int) -> Order: ...
    def mark_paid(self, order_id: int, charge_id: str) -> None: ...

class InMemoryOrderRepo:
    def __init__(self) -> None:
        self._rows: dict[int, Order] = {}
        self._ids = itertools.count(1)

    def add(self, customer: str, total_cents: int) -> Order:
        order = Order(next(self._ids), customer, total_cents)
        self._rows[order.id] = order
        return order

    def get(self, order_id: int) -> Order:
        return self._rows[order_id]

    def mark_paid(self, order_id: int, charge_id: str) -> None:
        self._rows[order_id] = replace(self._rows[order_id], charge_id=charge_id)

class SqliteOrderRepo:
    def __init__(self, conn: sqlite3.Connection) -> None:
        self.conn = conn

    def add(self, customer: str, total_cents: int) -> Order:
        cur = self.conn.execute(
            "INSERT INTO orders (customer, total_cents) VALUES (?, ?)", (customer, total_cents)
        )
        assert cur.lastrowid is not None
        return Order(cur.lastrowid, customer, total_cents)

    def get(self, order_id: int) -> Order:
        row = self.conn.execute(
            "SELECT id, customer, total_cents, charge_id FROM orders WHERE id = ?", (order_id,)
        ).fetchone()
        if row is None:
            raise KeyError(order_id)
        return Order(*row)

    def mark_paid(self, order_id: int, charge_id: str) -> None:
        self.conn.execute("UPDATE orders SET charge_id = ? WHERE id = ?", (charge_id, order_id))
```

```python
# tests/conftest.py
import sqlite3
from collections.abc import Callable, Iterator
from decimal import Decimal

import pytest

from shop.orders import InMemoryOrderRepo, OrderRepo, SqliteOrderRepo
from shop.pricing import LineItem

SCHEMA = """
CREATE TABLE orders (
    id          INTEGER PRIMARY KEY,
    customer    TEXT    NOT NULL,
    total_cents INTEGER NOT NULL,
    charge_id   TEXT
);
"""

@pytest.fixture
def conn() -> Iterator[sqlite3.Connection]:
    conn = sqlite3.connect(":memory:")
    conn.executescript(SCHEMA)
    yield conn                      # code after yield = teardown, runs even if the test fails
    conn.close()

@pytest.fixture
def repo(conn: sqlite3.Connection) -> SqliteOrderRepo:   # fixtures depend on fixtures
    return SqliteOrderRepo(conn)

# parametrized fixture: every test using it runs once per implementation (contract tests)
@pytest.fixture(params=["memory", "sqlite"])
def any_repo(request: pytest.FixtureRequest) -> OrderRepo:
    if request.param == "memory":
        return InMemoryOrderRepo()
    return SqliteOrderRepo(request.getfixturevalue("conn"))  # only built when needed

# factory fixture: tests choose the values, the fixture holds the defaults
@pytest.fixture
def make_item() -> Callable[..., LineItem]:
    def _make(sku: str = "SKU-1", price: str = "9.99", qty: int = 1) -> LineItem:
        return LineItem(sku, Decimal(price), qty)
    return _make

# expensive, shared across the whole run
@pytest.fixture(scope="session")
def big_catalog(tmp_path_factory: pytest.TempPathFactory):
    path = tmp_path_factory.mktemp("data") / "catalog.csv"
    path.write_text("sku,price\n" + "".join(f"S{i},{i}.99\n" for i in range(10_000)))
    return path
```

```python
# tests/unit/test_repo_contract.py
import pytest

def test_mark_paid_roundtrip(any_repo):       # runs as [memory] and [sqlite]
    order = any_repo.add("cus_1", 1_000)
    any_repo.mark_paid(order.id, "ch_1")
    assert any_repo.get(order.id).charge_id == "ch_1"

def test_get_missing_raises(any_repo):
    with pytest.raises(KeyError):
        any_repo.get(999)

def test_factory(make_item):
    assert make_item(qty=3).qty == 3
```

```python
# built-in fixtures, requested by argument name
# tmp_path            unique pathlib.Path per test
# tmp_path_factory    session-scoped temp dirs
# monkeypatch         setattr / setenv / chdir, undone after the test
# capsys / capfd      captured stdout+stderr (Python level / file-descriptor level)
# caplog              captured log records
# request             test metadata, params, getfixturevalue, config
# recwarn             all warnings raised in the test

# scopes: function (default) < class < module < package < session
# autouse=True        applies to every test in scope without being requested
```

```bash
pytest --fixtures          # list available fixtures with docstrings
pytest --setup-show        # trace fixture setup/teardown order
```

## 4. Parametrize

```python
from decimal import Decimal
import pytest
from shop.pricing import total

@pytest.mark.parametrize(
    ("discount", "expected"),
    [
        (Decimal(0), Decimal("25.50")),
        (Decimal(100), Decimal("0.00")),
        pytest.param(Decimal("33.333"), Decimal("17.00"), id="fractional"),
        pytest.param(Decimal(-1), None, id="negative",
                     marks=pytest.mark.xfail(raises=ValueError, strict=True)),
    ],
)
def test_total_discounts(discount, expected, make_item):
    items = [make_item(price="10.00", qty=2), make_item(price="5.50")]
    assert total(items, discount) == expected

# stacked decorators = cartesian product (3 x 2 = 6 tests)
@pytest.mark.parametrize("qty", [1, 10, 1_000])
@pytest.mark.parametrize("price", ["0.01", "999.99"])
def test_total_never_negative(price, qty, make_item):
    assert total([make_item(price=price, qty=qty)]) >= 0

# table-driven with readable ids
CASES = {
    "empty":      ("", []),
    "single":     ("a", [("a", 1)]),
    "run":        ("aaab", [("a", 3), ("b", 1)]),
}
@pytest.mark.parametrize(("text", "expected"), CASES.values(), ids=CASES.keys())
def test_rle(text, expected):
    from shop.rle import encode
    assert encode(text) == expected
```

## 5. Test doubles

Prefer, in order: real object → fake (in-memory implementation) → stub (canned answers) → mock (asserts calls). Mock only at boundaries you own the interface for.

```python
# src/shop/payments.py
from shop.orders import Order, OrderRepo

class PaymentDeclined(Exception): ...

class StripeGateway:
    def __init__(self, api_key: str) -> None: ...
    def charge(self, customer_id: str, amount_cents: int, *, idempotency_key: str) -> str: ...

def checkout(order: Order, gateway: StripeGateway, repo: OrderRepo) -> str:
    charge_id = gateway.charge(
        order.customer, order.total_cents, idempotency_key=f"order-{order.id}"
    )
    repo.mark_paid(order.id, charge_id)
    return charge_id
```

```python
# tests/unit/test_payments.py
from unittest.mock import create_autospec
import pytest
from shop.payments import PaymentDeclined, StripeGateway, checkout

@pytest.fixture
def gateway():
    # autospec: wrong method names or signatures fail, unlike a bare Mock()
    return create_autospec(StripeGateway, instance=True)

def test_checkout_charges_and_marks_paid(gateway, repo):
    gateway.charge.return_value = "ch_123"
    order = repo.add("cus_1", 2_500)

    assert checkout(order, gateway, repo) == "ch_123"
    gateway.charge.assert_called_once_with("cus_1", 2_500, idempotency_key=f"order-{order.id}")
    assert repo.get(order.id).charge_id == "ch_123"

def test_declined_leaves_order_unpaid(gateway, repo):
    gateway.charge.side_effect = PaymentDeclined("card_declined")
    order = repo.add("cus_1", 2_500)

    with pytest.raises(PaymentDeclined):
        checkout(order, gateway, repo)
    assert repo.get(order.id).charge_id is None
```

```python
# patch the name WHERE IT IS LOOKED UP, not where it is defined
# src/shop/notify.py
from shop.mailer import send_email           # creates the name shop.notify.send_email

def notify_shipped(order):
    send_email(order.customer, f"Order {order.id} shipped")

# tests/unit/test_notify.py
from shop.notify import notify_shipped
from shop.orders import Order

def test_notify_shipped(mocker):              # pytest-mock: auto-undone, no decorators
    send = mocker.patch("shop.notify.send_email", autospec=True)
    notify_shipped(Order(7, "ana@example.com", 100))
    send.assert_called_once_with("ana@example.com", "Order 7 shipped")
```

```python
# side_effect: sequence of results/exceptions -> test retry logic
def test_retries_then_succeeds(mocker):
    fetch = mocker.patch("shop.sync.fetch_page", autospec=True,
                         side_effect=[ConnectionError(), ConnectionError(), {"items": []}])
    mocker.patch("shop.sync.time.sleep")      # don't actually wait
    from shop.sync import sync_with_retry
    assert sync_with_retry() == {"items": []}
    assert fetch.call_count == 3

# spy: real call goes through, calls are recorded
def test_total_called_once(mocker):
    import shop.pricing
    spy = mocker.spy(shop.pricing, "total")
    shop.pricing.total([])
    spy.assert_called_once()
    assert spy.spy_return == 0
```

```python
# monkeypatch: env, attributes, cwd
def test_settings_from_env(monkeypatch, tmp_path):
    monkeypatch.setenv("SHOP_API_KEY", "test-key")
    monkeypatch.delenv("SHOP_DEBUG", raising=False)
    monkeypatch.setattr("shop.config.DEFAULT_TIMEOUT", 0.1)
    monkeypatch.chdir(tmp_path)
    from shop.config import load_settings
    assert load_settings().api_key == "test-key"
```

## 6. HTTP, time, files, logs

HTTP: inject the client, replace the transport. No network, no patching.

```python
# src/shop/github.py
import httpx

def make_client(token: str | None = None) -> httpx.Client:
    headers = {"Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    return httpx.Client(base_url="https://api.github.com", headers=headers, timeout=10)

class GitHub:
    def __init__(self, client: httpx.Client) -> None:
        self.client = client

    def latest_release(self, repo: str) -> str:
        r = self.client.get(f"/repos/{repo}/releases/latest")
        r.raise_for_status()
        return r.json()["tag_name"]
```

```python
# tests/unit/test_github.py
from collections.abc import Callable
import httpx
import pytest
from shop.github import GitHub

Handler = Callable[[httpx.Request], httpx.Response]

def github_with(handler: Handler) -> GitHub:
    transport = httpx.MockTransport(handler)
    return GitHub(httpx.Client(base_url="https://api.github.com", transport=transport))

def test_latest_release():
    def handler(request: httpx.Request) -> httpx.Response:
        assert request.method == "GET"
        assert request.url.path == "/repos/astral-sh/uv/releases/latest"
        return httpx.Response(200, json={"tag_name": "0.9.0"})

    assert github_with(handler).latest_release("astral-sh/uv") == "0.9.0"

def test_not_found_raises():
    gh = github_with(lambda req: httpx.Response(404, json={"message": "Not Found"}))
    with pytest.raises(httpx.HTTPStatusError) as exc_info:
        gh.latest_release("nope/nope")
    assert exc_info.value.response.status_code == 404
```

Time: inject a clock where you can; freeze it where you can't.

```python
import datetime as dt
from collections.abc import Callable

import time_machine

def utcnow() -> dt.datetime:
    return dt.datetime.now(dt.UTC)

def is_expired(expires_at: dt.datetime, now: Callable[[], dt.datetime] = utcnow) -> bool:
    return now() >= expires_at

def test_is_expired_injected():
    fixed = dt.datetime(2026, 12, 24, 12, 0, tzinfo=dt.UTC)
    assert is_expired(fixed, now=lambda: fixed)
    assert not is_expired(fixed + dt.timedelta(seconds=1), now=lambda: fixed)

@time_machine.travel(dt.datetime(2026, 12, 31, 23, 59, 59, tzinfo=dt.UTC), tick=False)
def test_is_expired_frozen():
    assert is_expired(dt.datetime(2026, 12, 31, 23, 59, 59, tzinfo=dt.UTC))
```

Files: use real files in `tmp_path`, never mock `open`.

```python
from pathlib import Path

def rotate_logs(directory: Path, keep: int) -> list[Path]:
    logs = sorted(directory.glob("*.log"), key=lambda p: p.stat().st_mtime, reverse=True)
    for old in logs[keep:]:
        old.unlink()
    return logs[:keep]

def test_rotate_logs(tmp_path):
    import os
    for i in range(5):
        p = tmp_path / f"app-{i}.log"
        p.write_text("x")
        os.utime(p, (i, i))                   # deterministic mtimes
    kept = rotate_logs(tmp_path, keep=2)
    assert [p.name for p in kept] == ["app-4.log", "app-3.log"]
    assert len(list(tmp_path.glob("*.log"))) == 2
```

Logs and output:

```python
import logging

def test_logs_warning(caplog):
    with caplog.at_level(logging.WARNING, logger="shop"):
        logging.getLogger("shop.sync").warning("retrying in %ss", 2)
    assert "retrying in 2s" in caplog.text
    assert caplog.records[0].levelno == logging.WARNING

def test_prints(capsys):
    print("hello")
    print("oops", file=__import__("sys").stderr)
    out, err = capsys.readouterr()
    assert (out, err) == ("hello\n", "oops\n")
```

## 7. Async tests

With `asyncio_mode = "auto"`, `async def` tests and fixtures just work.

```python
# src/shop/status.py
import asyncio
import httpx

async def check_all(client: httpx.AsyncClient, urls: list[str]) -> dict[str, int | str]:
    async def one(url: str) -> tuple[str, int | str]:
        try:
            r = await client.get(url)
            return url, r.status_code
        except httpx.HTTPError as e:
            return url, type(e).__name__

    async with asyncio.TaskGroup() as tg:
        tasks = [tg.create_task(one(u)) for u in urls]
    return dict(t.result() for t in tasks)
```

```python
# tests/unit/test_status.py
import asyncio
import httpx
import pytest
from shop.status import check_all

@pytest.fixture
async def client():
    async def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "down.test":
            raise httpx.ConnectError("refused", request=request)
        return httpx.Response(200 if request.url.path == "/" else 404)

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
        yield c

async def test_check_all(client):
    result = await check_all(client, ["https://ok.test/", "https://ok.test/x", "https://down.test/"])
    assert result == {
        "https://ok.test/": 200,
        "https://ok.test/x": 404,
        "https://down.test/": "ConnectError",
    }

async def test_timeout_is_enforced():
    with pytest.raises(TimeoutError):
        async with asyncio.timeout(0.05):
            await asyncio.sleep(1)
```

## 8. Property-based testing (Hypothesis)

Write the rule, let Hypothesis find the counterexample, then shrink it.

```python
# src/shop/rle.py
import itertools

def encode(s: str) -> list[tuple[str, int]]:
    return [(ch, sum(1 for _ in grp)) for ch, grp in itertools.groupby(s)]

def decode(pairs: list[tuple[str, int]]) -> str:
    return "".join(ch * n for ch, n in pairs)
```

```python
# tests/unit/test_rle_props.py
import itertools
from decimal import Decimal

from hypothesis import example, given
from hypothesis import strategies as st

from shop.pricing import LineItem, total
from shop.rle import decode, encode

@given(st.text())
@example("")                                  # always also run these edge cases
def test_roundtrip(s):
    assert decode(encode(s)) == s

@given(st.text())
def test_runs_are_maximal(s):
    assert all(a[0] != b[0] for a, b in itertools.pairwise(encode(s)))

items_st = st.lists(
    st.builds(
        LineItem,
        sku=st.text(min_size=1, max_size=8),
        unit_price=st.decimals(min_value=0, max_value=10_000, places=2),
        qty=st.integers(min_value=0, max_value=1_000),
    ),
    max_size=20,
)
pct_st = st.decimals(min_value=0, max_value=100, places=2)

@given(items_st, pct_st, pct_st)
def test_bigger_discount_never_costs_more(items, d1, d2):
    lo, hi = sorted((d1, d2))
    assert total(items, hi) <= total(items, lo)

@given(items_st)
def test_total_bounds(items):
    assert Decimal(0) <= total(items) == total(items, Decimal(0))
```

```python
# tests/conftest.py: more examples on CI
import os
from hypothesis import settings
settings.register_profile("ci", max_examples=1_000, deadline=None)
settings.register_profile("dev", max_examples=50)
settings.load_profile(os.getenv("HYPOTHESIS_PROFILE", "dev"))
```

## 9. Testing CLIs

Make `main` take `argv` and return an exit code. Then tests are plain function calls.

```python
# src/shop/cli.py
import argparse
import csv
import sys
from collections.abc import Sequence
from decimal import Decimal, InvalidOperation
from pathlib import Path

from shop.pricing import LineItem, total

def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="shop")
    parser.add_argument("csv", type=Path, help="sku,unit_price,qty")
    parser.add_argument("--discount", type=Decimal, default=Decimal(0))
    args = parser.parse_args(argv)

    try:
        with args.csv.open(newline="", encoding="utf-8") as f:
            items = [LineItem(r["sku"], Decimal(r["unit_price"]), int(r["qty"]))
                     for r in csv.DictReader(f)]
        print(f"total: {total(items, args.discount)}")
    except FileNotFoundError:
        print(f"shop: no such file: {args.csv}", file=sys.stderr)
        return 1
    except (KeyError, ValueError, InvalidOperation) as e:
        print(f"shop: bad input: {e}", file=sys.stderr)
        return 1
    return 0
```

```python
# tests/unit/test_cli.py
import subprocess
import sys
import pytest
from shop.cli import main

@pytest.fixture
def cart(tmp_path):
    p = tmp_path / "cart.csv"
    p.write_text("sku,unit_price,qty\nA,10.00,2\nB,5.50,1\n", encoding="utf-8")
    return p

def test_total(cart, capsys):
    assert main([str(cart), "--discount", "10"]) == 0
    assert capsys.readouterr().out == "total: 22.95\n"

def test_missing_file(tmp_path, capsys):
    assert main([str(tmp_path / "nope.csv")]) == 1
    assert "no such file" in capsys.readouterr().err

def test_bad_args_exit_2(capsys):
    with pytest.raises(SystemExit) as exc_info:   # argparse exits on usage errors
        main(["--discount"])
    assert exc_info.value.code == 2
    assert "usage: shop" in capsys.readouterr().err

@pytest.mark.slow
def test_end_to_end(cart):                        # real process, real entry point
    proc = subprocess.run([sys.executable, "-m", "shop", str(cart)],
                          capture_output=True, text=True, check=False)
    assert proc.returncode == 0, proc.stderr
    assert proc.stdout.strip() == "total: 25.50"
```

## 10. Golden files

Compare large outputs (reports, rendered HTML, JSON) against files in git; regenerate on purpose.

```python
# tests/conftest.py
from pathlib import Path
import pytest

def pytest_addoption(parser: pytest.Parser) -> None:
    parser.addoption("--update-golden", action="store_true", help="rewrite golden files")

@pytest.fixture
def golden(request: pytest.FixtureRequest):
    update = request.config.getoption("--update-golden")
    directory = request.path.parent / "golden"

    def check(actual: str, name: str) -> None:
        path = directory / name
        if update:
            path.parent.mkdir(exist_ok=True)
            path.write_text(actual, encoding="utf-8")
            return
        assert path.exists(), f"missing {path}; run pytest --update-golden"
        assert actual == path.read_text(encoding="utf-8")

    return check

# usage
def test_invoice_render(golden):
    from shop.invoice import render
    golden(render(order_id=42), "invoice_42.txt")
```

Library alternative: `syrupy` (`assert result == snapshot`, `pytest --snapshot-update`).

## 11. Markers, selection, parallel

```python
import os
import sys
import pytest

@pytest.mark.skipif(sys.platform == "win32", reason="POSIX permissions")
def test_chmod(): ...

@pytest.mark.integration
@pytest.mark.skipif(not os.getenv("DATABASE_URL"), reason="DATABASE_URL not set")
def test_postgres_roundtrip(): ...

@pytest.mark.xfail(reason="bug #123: rounding on negative totals", strict=True)
def test_known_bug(): ...

yaml = pytest.importorskip("yaml")            # skip module if optional dep missing

# mark a whole module
pytestmark = [pytest.mark.slow]
```

```bash
pytest -m "not slow and not integration"     # fast local loop
pytest -k "checkout and not declined"         # by name expression
pytest tests/unit/test_cli.py::test_total     # one test
pytest "tests/unit/test_pricing.py::test_total_discounts[fractional]"
pytest -n auto                                # pytest-xdist: one worker per CPU
pytest -n auto --dist loadfile                # keep each file on one worker
pytest -p no:randomly                         # disable a plugin for one run
```

Parallel-safe tests: no shared files outside `tmp_path`, no fixed ports (bind to port 0), no global state, no order dependence.

## 12. Coverage

```toml
# pyproject.toml
[tool.coverage.run]
branch = true
source = ["shop"]

[tool.coverage.report]
show_missing = true
skip_covered = true
fail_under = 90
exclude_also = [
    "if TYPE_CHECKING:",
    "raise NotImplementedError",
    "@(typing\\.)?overload",
    "if __name__ == .__main__.:",
]
```

```bash
pytest --cov --cov-report=term-missing           # uses [tool.coverage.*]
pytest --cov --cov-report=html && open htmlcov/index.html
pytest --cov --cov-report=xml                    # for CI upload / PR annotations
```

Branch coverage catches untested `else` paths that line coverage reports as covered. Coverage shows what didn't run; it doesn't prove the asserts are meaningful.

## 13. CI (GitHub Actions)

```yaml
# .github/workflows/test.yml
name: test
on: [push, pull_request]
jobs:
  test:
    runs-on: ${{ matrix.os }}
    strategy:
      fail-fast: false
      matrix:
        os: [ubuntu-latest, macos-latest, windows-latest]
    env:
      HYPOTHESIS_PROFILE: ci
    steps:
      - uses: actions/checkout@v5
      - uses: astral-sh/setup-uv@v6
        with:
          python-version: "3.15"
          enable-cache: true
      - run: uv sync --locked
      - run: uv run pytest -n auto --cov --cov-report=xml -m "not integration"
```

## 14. Command cheat sheet

```bash
pytest -x                 # stop at first failure
pytest --lf               # rerun last failures only
pytest --ff               # failures first, then the rest
pytest --sw               # stepwise: stop at failure, resume from it next run
pytest -vv                # full assertion diffs
pytest -l                 # show locals in tracebacks
pytest --pdb              # debugger on failure
pytest --trace            # debugger at the start of each test
pytest --durations=10     # slowest tests
python -m profiling.sampling run --flamegraph -o prof.html -m pytest tests/unit/test_cli.py
                          # 3.15 sampling profiler: why is that test slow? (macOS: may need sudo)
pytest -q --co            # collect only: list tests without running
pytest -W error::ResourceWarning   # escalate a warning class for one run
```

## 15. Rules of thumb

- One behaviour per test; name it `test_<unit>_<condition>_<outcome>`.
- Arrange / act / assert, separated by blank lines.
- Test through public APIs; private helpers are covered by their callers.
- Inject clocks, clients, randomness (`random.Random(seed)`), and paths. Patching is the fallback.
- A flaky test is a bug. Fix it or delete it, don't add retries.
- Fast unit tests by default; mark the rest `slow` / `integration`.
