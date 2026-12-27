# Python 3 Databases and SQL

Dec 24, 2026

sqlite3 done right, SQLAlchemy 2.0 typed ORM and Core, Alembic, PostgreSQL with psycopg 3, transactions, locking, indexing, and DB testing. Domain throughout: customers, orders, products.

## Contents

- [1. Pick the tool](#1-pick-the-tool)
- [2. sqlite3: connection setup](#2-sqlite3-connection-setup)
- [3. sqlite3: transactions and `autocommit`](#3-sqlite3-transactions-and-autocommit)
- [4. sqlite3: row factories](#4-sqlite3-row-factories)
- [5. sqlite3: datetime adapters and converters](#5-sqlite3-datetime-adapters-and-converters)
- [6. sqlite3: executemany, upsert, RETURNING](#6-sqlite3-executemany-upsert-returning)
- [7. sqlite3: JSON, window functions, FTS5](#7-sqlite3-json-window-functions-fts5)
- [8. sqlite3: backups, maintenance, CLI](#8-sqlite3-backups-maintenance-cli)
- [9. SQLAlchemy 2.0: typed models](#9-sqlalchemy-20-typed-models)
- [10. SQLAlchemy: engine, sessions, queries](#10-sqlalchemy-engine-sessions-queries)
- [11. Fix N+1 with eager loading](#11-fix-n1-with-eager-loading)
- [12. Bulk insert and upsert](#12-bulk-insert-and-upsert)
- [13. Core for reporting queries](#13-core-for-reporting-queries)
- [14. Async SQLAlchemy with asyncpg](#14-async-sqlalchemy-with-asyncpg)
- [15. PostgreSQL with psycopg 3](#15-postgresql-with-psycopg-3)
- [16. Transactions and isolation](#16-transactions-and-isolation)
- [17. Idempotent writes](#17-idempotent-writes)
- [18. Optimistic locking (version column)](#18-optimistic-locking-version-column)
- [19. Alembic migrations](#19-alembic-migrations)
- [20. Indexing and EXPLAIN](#20-indexing-and-explain)
- [21. Testing databases](#21-testing-databases)
- [22. DuckDB](#22-duckdb)
- [23. Cheat sheet](#23-cheat-sheet)

## 1. Pick the tool

| Need | Use |
|---|---|
| local app state, CLI cache, single-host service, tests of SQL logic | `sqlite3` (stdlib) |
| app with a domain model, multiple DBs, migrations | SQLAlchemy 2.0 ORM + Alembic |
| reporting, bulk SQL, dynamic queries without ORM objects | SQLAlchemy Core |
| PostgreSQL, max control/speed, COPY, LISTEN/NOTIFY | psycopg 3 (+ `psycopg_pool`) |
| async web service on Postgres | SQLAlchemy `AsyncSession` + asyncpg, or psycopg async |
| analytics over Parquet/CSV, OLAP | DuckDB, see "Python 3 Data Processing" |

Install (uv, see "Python 3 Packaging and Project Setup"):

```bash
uv add "sqlalchemy>=2.0" alembic "psycopg[binary]" psycopg-pool asyncpg
uv add --dev pytest testcontainers
```

## 2. sqlite3: connection setup

```python
import sqlite3
from pathlib import Path

def connect(path: Path) -> sqlite3.Connection:
    conn = sqlite3.connect(
        path,
        autocommit=True,                       # 3.12+: we control transactions explicitly (§3)
        timeout=5.0,                           # wait for locks instead of failing immediately
        detect_types=sqlite3.PARSE_DECLTYPES,  # run converters by declared column type (§5)
    )
    conn.row_factory = sqlite3.Row
    conn.executescript("""
        PRAGMA journal_mode = WAL;      -- readers don't block the writer; persistent per DB file
        PRAGMA synchronous = NORMAL;    -- safe with WAL, much faster than FULL
        PRAGMA foreign_keys = ON;       -- OFF by default, per connection!
        PRAGMA busy_timeout = 5000;     -- ms to retry on SQLITE_BUSY
        PRAGMA cache_size = -64000;     -- negative = KiB -> 64 MB page cache
        PRAGMA temp_store = MEMORY;
    """)
    return conn
```

PRAGMAs must run outside a transaction. With `autocommit=False` a transaction is already open right after `connect()`: `journal_mode = WAL` raises, `foreign_keys = ON` is silently ignored.

```python
conn = sqlite3.connect("shop.db", autocommit=False)
conn.in_transaction                            # True
conn.execute("PRAGMA foreign_keys = ON")
conn.execute("PRAGMA foreign_keys").fetchone() # (0,)  <- silently ignored
```

Schema; SQLite needs explicit constraints for integrity:

```python
SCHEMA = """
CREATE TABLE IF NOT EXISTS customers (
    id         INTEGER PRIMARY KEY,                 -- alias for rowid
    email      TEXT NOT NULL UNIQUE COLLATE NOCASE,
    name       TEXT NOT NULL,
    created_at TIMESTAMP NOT NULL                   -- decltype picks the converter
);
CREATE TABLE IF NOT EXISTS orders (
    id          INTEGER PRIMARY KEY,
    customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
    status      TEXT NOT NULL CHECK (status IN ('pending', 'paid', 'shipped', 'cancelled')),
    total_cents INTEGER NOT NULL CHECK (total_cents >= 0),     -- money as integer cents
    meta        TEXT NOT NULL DEFAULT '{}' CHECK (json_valid(meta)),
    created_at  TIMESTAMP NOT NULL
);
CREATE INDEX IF NOT EXISTS ix_orders_customer_created ON orders (customer_id, created_at);
"""
conn.executescript(SCHEMA)
```

`STRICT` tables enforce column types but only accept `INT/INTEGER/REAL/TEXT/BLOB/ANY`, so `TIMESTAMP` decltype converters can't be used with them.

## 3. sqlite3: transactions and `autocommit`

| `autocommit=` (3.12+) | Behaviour | `commit()` / `rollback()` |
|---|---|---|
| `True` | SQLite native autocommit; you issue `BEGIN`/`COMMIT` | **no-ops**: execute `"COMMIT"` / `"ROLLBACK"` |
| `False` | PEP 249: a transaction is always open, reopened after commit/rollback | commit / roll back |
| `LEGACY_TRANSACTION_CONTROL` (default) | implicit `BEGIN` before DML only; `isolation_level` applies | legacy behaviour; avoid in new code |

Explicit `BEGIN IMMEDIATE` takes the write lock up front, avoiding `database is locked` when a read transaction later tries to upgrade to a write:

```python
from collections.abc import Iterator
from contextlib import contextmanager

@contextmanager
def transaction(conn: sqlite3.Connection, mode: str = "IMMEDIATE") -> Iterator[sqlite3.Connection]:
    conn.execute(f"BEGIN {mode}")           # DEFERRED | IMMEDIATE | EXCLUSIVE
    try:
        yield conn
    except BaseException:
        conn.execute("ROLLBACK")            # conn.rollback() is a no-op with autocommit=True
        raise
    else:
        conn.execute("COMMIT")

with transaction(conn):
    conn.execute("UPDATE orders SET status = 'paid' WHERE id = ?", (42,))
```

With `autocommit=False`, `with conn:` commits or rolls back but does **not** close:

```python
from contextlib import closing

with closing(sqlite3.connect("shop.db", autocommit=False)) as conn:
    with conn:                                  # commit on success, rollback on exception
        conn.execute("UPDATE orders SET status = 'shipped' WHERE id = ?", (3,))
```

## 4. sqlite3: row factories

```python
import sqlite3
from collections.abc import Callable
from dataclasses import dataclass
import datetime as dt

conn.row_factory = sqlite3.Row                  # row["email"], row[0], dict(row), row.keys()

@dataclass(frozen=True, slots=True)
class OrderRow:
    id: int
    customer_id: int
    status: str
    total_cents: int
    created_at: dt.datetime

type RowFactory[T] = Callable[[sqlite3.Cursor, tuple[object, ...]], T]

def as_dataclass[T](cls: type[T]) -> RowFactory[T]:
    def factory(cursor: sqlite3.Cursor, row: tuple[object, ...]) -> T:
        names = [col[0] for col in cursor.description]
        return cls(**dict(zip(names, row, strict=True)))
    return factory

cur = conn.cursor()
cur.row_factory = as_dataclass(OrderRow)        # per cursor, not the whole connection
paid: list[OrderRow] = cur.execute(
    "SELECT id, customer_id, status, total_cents, created_at FROM orders WHERE status = ?",
    ("paid",),
).fetchall()
```

## 5. sqlite3: datetime adapters and converters

The default `datetime`/`date` adapters and converters are deprecated since 3.12 (`DeprecationWarning`). Register explicit ones once at startup:

```python
import datetime as dt
import sqlite3
from decimal import Decimal

def adapt_datetime(value: dt.datetime) -> str:
    if value.tzinfo is None:
        raise ValueError("naive datetime; pass an aware datetime")
    return value.astimezone(dt.UTC).isoformat()   # '2026-12-24T10:11:43.708155+00:00'

def convert_datetime(raw: bytes) -> dt.datetime:
    return dt.datetime.fromisoformat(raw.decode())

sqlite3.register_adapter(dt.datetime, adapt_datetime)        # Python -> SQLite
sqlite3.register_adapter(dt.date, dt.date.isoformat)
sqlite3.register_adapter(Decimal, str)                       # never store money as REAL
sqlite3.register_converter("timestamp", convert_datetime)    # SQLite -> Python, by decltype
sqlite3.register_converter("date", lambda b: dt.date.fromisoformat(b.decode()))
```

ISO-8601 UTC strings sort correctly and work with SQLite date functions (`date(created_at)`, `strftime`). Alternative: `INTEGER` unix epoch, convert in SQL with `datetime(ts, 'unixepoch')`. For computed columns use `PARSE_COLNAMES`: `SELECT max(created_at) AS "last [timestamp]"`.

## 6. sqlite3: executemany, upsert, RETURNING

```python
import datetime as dt

now = dt.datetime.now(dt.UTC)
customers = [
    ("ada@example.com", "Ada Lovelace", now),
    ("linus@example.com", "Linus Torvalds", now),
]
with transaction(conn):                       # one transaction = one fsync, not one per row
    conn.executemany(
        "INSERT INTO customers (email, name, created_at) VALUES (?, ?, ?)", customers
    )

# upsert (SQLite 3.24+) + RETURNING (3.35+); named params from a dict
with transaction(conn):
    row = conn.execute(
        """
        INSERT INTO customers (email, name, created_at)
        VALUES (:email, :name, :created_at)
        ON CONFLICT (email) DO UPDATE SET name = excluded.name
        RETURNING id, email, name, created_at
        """,
        {"email": "ADA@example.com", "name": "Ada King", "created_at": now},
    ).fetchone()
# COLLATE NOCASE on email -> conflict hit, existing row updated, id unchanged

# insert-if-missing
conn.execute("INSERT INTO customers (email, name, created_at) VALUES (?, ?, ?) "
             "ON CONFLICT DO NOTHING", ("grace@example.com", "Grace Hopper", now))
```

Never format values into SQL. Placeholders: `?` positional or `:name` named. Identifiers (table/column names) can't be parameters: whitelist them.

## 7. sqlite3: JSON, window functions, FTS5

JSON (built in since SQLite 3.38; `->>` returns SQL values):

```python
rows = conn.execute("""
    SELECT id,
           meta ->> '$.channel'             AS channel,
           json_extract(meta, '$.coupon')   AS coupon
    FROM orders
    WHERE meta ->> '$.channel' = 'web'
""").fetchall()

conn.execute("UPDATE orders SET meta = json_set(meta, '$.gift', json('true')) WHERE id = ?", (1,))

# aggregate to a JSON document in SQL
doc: str = conn.execute("""
    SELECT json_group_array(json_object('id', id, 'total', total_cents))
    FROM orders WHERE customer_id = ?
""", (1,)).fetchone()[0]          # '[{"id":1,"total":12500},{"id":2,"total":4000}]'

# index a JSON field via an expression index
conn.execute("CREATE INDEX IF NOT EXISTS ix_orders_channel ON orders (meta ->> '$.channel')")
```

Window functions:

```python
report = conn.execute("""
    SELECT c.name, o.id, o.total_cents,
           SUM(o.total_cents) OVER (PARTITION BY o.customer_id ORDER BY o.created_at) AS running_total,
           RANK()             OVER (ORDER BY o.total_cents DESC)                        AS size_rank
    FROM orders o JOIN customers c ON c.id = o.customer_id
    ORDER BY c.name, o.created_at
""").fetchall()

# latest order per customer (top-N per group)
latest = conn.execute("""
    SELECT * FROM (
        SELECT o.*, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY created_at DESC) AS rn
        FROM orders o
    ) WHERE rn = 1
""").fetchall()
```

FTS5 full-text search with an external-content table kept in sync by triggers:

```python
conn.executescript("""
CREATE TABLE IF NOT EXISTS products (
    id INTEGER PRIMARY KEY, sku TEXT NOT NULL UNIQUE,
    title TEXT NOT NULL, description TEXT NOT NULL
);
CREATE VIRTUAL TABLE IF NOT EXISTS products_fts USING fts5(
    title, description, content='products', content_rowid='id', tokenize='porter unicode61'
);
CREATE TRIGGER IF NOT EXISTS products_ai AFTER INSERT ON products BEGIN
    INSERT INTO products_fts (rowid, title, description) VALUES (new.id, new.title, new.description);
END;
CREATE TRIGGER IF NOT EXISTS products_ad AFTER DELETE ON products BEGIN
    INSERT INTO products_fts (products_fts, rowid, title, description)
    VALUES ('delete', old.id, old.title, old.description);
END;
CREATE TRIGGER IF NOT EXISTS products_au AFTER UPDATE ON products BEGIN
    INSERT INTO products_fts (products_fts, rowid, title, description)
    VALUES ('delete', old.id, old.title, old.description);
    INSERT INTO products_fts (rowid, title, description) VALUES (new.id, new.title, new.description);
END;
""")

hits = conn.execute("""
    SELECT p.sku,
           highlight(products_fts, 0, '[', ']')                 AS title,
           snippet(products_fts, 1, '<b>', '</b>', '…', 8)      AS snippet,
           bm25(products_fts)                                   AS score   -- lower = better
    FROM products_fts JOIN products p ON p.id = products_fts.rowid
    WHERE products_fts MATCH ?
    ORDER BY score
    LIMIT 10
""", ("usb* AND (keyboard OR mouse)",)).fetchall()
```

User input in `MATCH` is FTS5 query syntax; quote it (`'"' + q.replace('"', '""') + '"'`) if you want literal phrase search.

## 8. sqlite3: backups, maintenance, CLI

```python
import sqlite3
from contextlib import closing
from pathlib import Path

def backup(src: sqlite3.Connection, dest: Path) -> None:
    def progress(status: int, remaining: int, total: int) -> None:
        print(f"backup: {total - remaining}/{total} pages")
    with closing(sqlite3.connect(dest)) as dst:
        src.backup(dst, pages=1024, progress=progress)   # online, consistent; other writers keep going

# compact copy in one statement (SQLite 3.27+)
conn.execute("VACUUM INTO ?", ("/var/backups/shop-2026-12-24.db",))

conn.execute("PRAGMA optimize")            # run before closing long-lived connections
conn.execute("PRAGMA integrity_check").fetchone()   # ('ok',)
```

Never `cp` a live WAL database: the `-wal` file holds committed data not yet checkpointed.

```bash
python -m sqlite3 shop.db                              # interactive shell; .help, .quit
python -m sqlite3 shop.db "SELECT status, count(*) FROM orders GROUP BY status"
python -m sqlite3 -v                                   # SQLite library version
```

## 9. SQLAlchemy 2.0: typed models

```python
# app/models.py
import datetime as dt
from decimal import Decimal

from sqlalchemy import DateTime, ForeignKey, MetaData, Numeric, String, func
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship

class Base(DeclarativeBase):
    # deterministic constraint names -> Alembic can drop/alter them later
    metadata = MetaData(naming_convention={
        "ix": "ix_%(column_0_label)s",
        "uq": "uq_%(table_name)s_%(column_0_name)s",
        "ck": "ck_%(table_name)s_%(constraint_name)s",
        "fk": "fk_%(table_name)s_%(column_0_name)s_%(referred_table_name)s",
        "pk": "pk_%(table_name)s",
    })
    type_annotation_map = {
        dt.datetime: DateTime(timezone=True),   # timestamptz on Postgres
        Decimal: Numeric(12, 2),
    }

class Customer(Base):
    __tablename__ = "customers"

    id: Mapped[int] = mapped_column(primary_key=True)
    email: Mapped[str] = mapped_column(String(320), unique=True)
    name: Mapped[str] = mapped_column(String(200))
    phone: Mapped[str | None]                              # Optional -> nullable
    created_at: Mapped[dt.datetime] = mapped_column(server_default=func.now())

    orders: Mapped[list["Order"]] = relationship(
        back_populates="customer",
        cascade="all, delete-orphan",
        lazy="raise",                     # forbid implicit lazy loads -> N+1 becomes an error
    )

class Order(Base):
    __tablename__ = "orders"

    id: Mapped[int] = mapped_column(primary_key=True)
    customer_id: Mapped[int] = mapped_column(ForeignKey("customers.id", ondelete="CASCADE"), index=True)
    status: Mapped[str] = mapped_column(String(20), default="pending")
    total: Mapped[Decimal]
    created_at: Mapped[dt.datetime] = mapped_column(server_default=func.now(), index=True)
    version: Mapped[int] = mapped_column(default=1)

    customer: Mapped[Customer] = relationship(back_populates="orders")
    items: Mapped[list["OrderItem"]] = relationship(cascade="all, delete-orphan", lazy="raise")

    __mapper_args__ = {"version_id_col": version}           # optimistic locking (§18)

class OrderItem(Base):
    __tablename__ = "order_items"

    id: Mapped[int] = mapped_column(primary_key=True)
    order_id: Mapped[int] = mapped_column(ForeignKey("orders.id", ondelete="CASCADE"), index=True)
    sku: Mapped[str] = mapped_column(String(64))
    quantity: Mapped[int]
    unit_price: Mapped[Decimal]
```

| Annotation | Result |
|---|---|
| `Mapped[int]` | `NOT NULL` integer |
| `Mapped[str \| None]` | nullable |
| `Mapped[list["Order"]]` + `relationship()` | one-to-many collection |
| `Mapped["Customer"]` + `relationship()` | many-to-one |
| `mapped_column(default=...)` | Python-side default |
| `mapped_column(server_default=func.now())` | DB-side default (visible to Alembic) |

## 10. SQLAlchemy: engine, sessions, queries

```python
# app/db.py
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker

engine = create_engine(
    "postgresql+psycopg://shop:***@localhost:5432/shop",   # psycopg 3 driver
    pool_size=10, max_overflow=5,
    pool_pre_ping=True,                 # drop dead connections after DB restarts/failovers
    pool_recycle=1800,
)
SessionLocal = sessionmaker(engine, expire_on_commit=False)  # objects stay usable after commit
```

```python
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import joinedload, selectinload

from app.db import SessionLocal
from app.models import Customer, Order, OrderItem

# unit of work: begin -> commit on success / rollback on exception -> close
with SessionLocal.begin() as session:
    ada = Customer(email="ada@example.com", name="Ada Lovelace")
    ada.orders.append(Order(total=Decimal("125.00"), items=[
        OrderItem(sku="KB-01", quantity=1, unit_price=Decimal("125.00")),
    ]))
    session.add(ada)

with SessionLocal() as session:
    customer = session.get(Customer, 1)                          # by PK, uses identity map
    by_email = session.scalar(select(Customer).where(Customer.email == "ada@example.com"))
    recent = session.scalars(
        select(Order)
        .where(Order.status == "paid", Order.total >= Decimal("100"))
        .order_by(Order.created_at.desc())
        .limit(50)
    ).all()                                                      # list[Order]

    # tuples, not entities
    rows = session.execute(
        select(Customer.email, func.count(Order.id).label("n"))
        .join(Order)
        .group_by(Customer.email)
        .having(func.count(Order.id) > 5)
    ).all()
    for email, n in rows:
        print(email, n)
```

| 1.x legacy | 2.0 |
|---|---|
| `session.query(Order).filter_by(id=1).first()` | `session.get(Order, 1)` |
| `session.query(Order).filter(...).all()` | `session.scalars(select(Order).where(...)).all()` |
| `query.count()` | `session.scalar(select(func.count()).select_from(Order))` |
| `engine.execute(sql)` | `with engine.connect() as c: c.execute(text(sql))` |

## 11. Fix N+1 with eager loading

```python
# N+1: 1 query for customers + 1 per customer for orders (or an error with lazy="raise")
for c in session.scalars(select(Customer)):
    print(c.name, len(c.orders))

# selectinload: 2 queries total (customers, then orders WHERE customer_id IN (...)); best for collections
stmt = select(Customer).options(selectinload(Customer.orders).selectinload(Order.items))

# joinedload: 1 query with LEFT OUTER JOIN; best for many-to-one / single objects
stmt = select(Order).options(joinedload(Order.customer)).where(Order.status == "paid")

# joinedload on a collection duplicates parent rows -> .unique() is required
customers = session.scalars(
    select(Customer).options(joinedload(Customer.orders))
).unique().all()
```

| Relationship | Loader |
|---|---|
| many-to-one (`order.customer`) | `joinedload` |
| one-to-many / many-to-many | `selectinload` |
| huge collection, need filter/paging | separate query, not a relationship load |

Set `lazy="raise"` on relationships (or `raiseload("*")` per query) so N+1 fails in tests instead of in production metrics. Log SQL during development with `create_engine(..., echo=True)`.

## 12. Bulk insert and upsert

```python
from sqlalchemy import insert, update
from sqlalchemy.dialects.postgresql import insert as pg_insert

rows = [{"customer_id": 1, "total": Decimal("10.00"), "status": "paid"} for _ in range(10_000)]

with SessionLocal.begin() as session:
    # ORM bulk INSERT: executemany, no per-object overhead (2.0+)
    session.execute(insert(Order), rows)

    # bulk UPDATE by primary key: list of dicts including "id"
    session.execute(update(Order), [{"id": 1, "status": "shipped"}, {"id": 2, "status": "shipped"}])

    # Postgres upsert with RETURNING
    stmt = pg_insert(Customer).values([
        {"email": "ada@example.com", "name": "Ada King"},
        {"email": "grace@example.com", "name": "Grace Hopper"},
    ])
    stmt = stmt.on_conflict_do_update(
        index_elements=[Customer.email],
        set_={"name": stmt.excluded.name},
    ).returning(Customer.id, Customer.email)
    for id_, email in session.execute(stmt):
        print(id_, email)
```

SQLite equivalent: `from sqlalchemy.dialects.sqlite import insert` (same `on_conflict_do_update`). For millions of rows on Postgres, use COPY (§15).

## 13. Core for reporting queries

Core returns rows, not tracked objects: no identity map, no flush, cheaper for reports.

```python
import datetime as dt

from sqlalchemy import Date, case, cast, func, select

from app.db import engine
from app.models import Customer, Order

since = dt.datetime(2026, 1, 1, tzinfo=dt.UTC)
month = func.date_trunc("month", Order.created_at).label("month")

monthly = (
    select(
        month,
        func.count(Order.id).label("orders"),
        func.sum(Order.total).label("revenue"),
        func.count(Order.id).filter(Order.status == "cancelled").label("cancelled"),  # FILTER (WHERE ...)
        func.avg(case((Order.status == "paid", Order.total))).label("avg_paid"),
    )
    .where(Order.created_at >= since)
    .group_by(month)
    .cte("monthly")
)

report = select(
    cast(monthly.c.month, Date).label("month"),
    monthly.c.orders,
    monthly.c.revenue,
    (monthly.c.revenue - func.lag(monthly.c.revenue).over(order_by=monthly.c.month)).label("mom_delta"),
).order_by(monthly.c.month)

top_customers = (
    select(
        Customer.email,
        func.sum(Order.total).label("ltv"),
        func.rank().over(order_by=func.sum(Order.total).desc()).label("rank"),
    )
    .join(Order)
    .group_by(Customer.id)
    .limit(20)
)

with engine.connect() as conn:
    for row in conn.execute(report):
        print(row.month, row.orders, row.revenue, row.mom_delta)   # attribute access by label
    as_dicts = [r._asdict() for r in conn.execute(top_customers)]
```

Raw SQL when it's clearer; still parametrized:

```python
from sqlalchemy import text

stmt = text("SELECT status, count(*) AS n FROM orders WHERE created_at >= :since GROUP BY status")
with engine.connect() as conn:
    counts = dict(conn.execute(stmt, {"since": since}).tuples().all())
```

## 14. Async SQLAlchemy with asyncpg

```python
import asyncio
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine
from sqlalchemy.orm import selectinload

from app.models import Customer, Order

engine = create_async_engine(
    "postgresql+asyncpg://shop:***@localhost:5432/shop",
    pool_size=10, max_overflow=5, pool_pre_ping=True,
)
SessionLocal = async_sessionmaker(engine, expire_on_commit=False)

async def customer_with_orders(session: AsyncSession, customer_id: int) -> Customer | None:
    stmt = (
        select(Customer)
        .where(Customer.id == customer_id)
        .options(selectinload(Customer.orders))   # mandatory: lazy loads can't run under await
    )
    return await session.scalar(stmt)

async def place_order(customer_id: int, total: Decimal) -> int:
    async with SessionLocal.begin() as session:
        order = Order(customer_id=customer_id, total=total)
        session.add(order)
        await session.flush()          # INSERT now -> order.id populated
        return order.id

async def main() -> None:
    try:
        order_id = await place_order(1, Decimal("49.90"))
        async with SessionLocal() as session:
            customer = await customer_with_orders(session, 1)
            if customer:
                print(order_id, [o.id for o in customer.orders])
    finally:
        await engine.dispose()

asyncio.run(main())
```

One `AsyncSession` per task; never share it across `TaskGroup` children. Implicit lazy loads raise `MissingGreenlet`: eager-load, or add `AsyncAttrs` to `Base` and `await obj.awaitable_attrs.orders`.

## 15. PostgreSQL with psycopg 3

```python
from dataclasses import dataclass
from decimal import Decimal
import datetime as dt

from psycopg.rows import class_row, dict_row
from psycopg_pool import ConnectionPool

pool = ConnectionPool(
    "postgresql://shop@localhost:5432/shop",   # password via PGPASSWORD / ~/.pgpass, not in code
    min_size=2, max_size=10,
    kwargs={"row_factory": dict_row},
    open=False,
)
pool.open(wait=True)                           # fail fast at startup if DB is unreachable

@dataclass(slots=True)
class OrderSummary:
    id: int
    status: str
    total: Decimal
    created_at: dt.datetime

# pool.connection(): commit on success, rollback on exception, return to pool
with pool.connection() as conn:
    conn.execute("UPDATE orders SET status = %s WHERE id = %s", ("shipped", 42))

    with conn.cursor(row_factory=class_row(OrderSummary)) as cur:
        orders = cur.execute(
            "SELECT id, status, total, created_at FROM orders WHERE customer_id = %(cid)s",
            {"cid": 1},
        ).fetchall()                            # list[OrderSummary]

    with conn.transaction():                    # nested -> SAVEPOINT
        conn.execute("INSERT INTO audit_log (event) VALUES (%s)", ("orders.shipped",))

pool.close()
```

Placeholders are `%s` / `%(name)s` for every type (never `'%s'` in quotes). psycopg 3 binds server-side, and `executemany` uses pipeline mode automatically.

COPY for bulk load (orders of magnitude faster than INSERT):

```python
import csv
from pathlib import Path

def load_orders(path: Path) -> int:
    with pool.connection() as conn, conn.cursor() as cur:
        with cur.copy("COPY orders (customer_id, status, total, created_at) FROM STDIN") as copy:
            with path.open(encoding="utf-8", newline="") as f:
                for row in csv.DictReader(f):
                    copy.write_row((row["customer_id"], row["status"], row["total"], row["created_at"]))
        return cur.rowcount

# export
query = "COPY (SELECT * FROM orders WHERE created_at >= %s) TO STDOUT (FORMAT CSV, HEADER)"
with (
    pool.connection() as conn,
    conn.cursor() as cur,
    cur.copy(query, (dt.date(2026, 12, 1),)) as copy,
    Path("orders-dec.csv").open("wb") as out,
):
    for chunk in copy:                          # raw CSV bytes
        out.write(chunk)
```

Load into a staging table with COPY, then `INSERT ... SELECT ... ON CONFLICT` for upsert semantics.

Server-side (named) cursor streams large results without loading them into memory:

```python
with pool.connection() as conn:
    with conn.cursor(name="export_orders") as cur:   # named -> DECLARE CURSOR on the server
        cur.itersize = 5_000                         # rows per network round trip
        cur.execute("SELECT id, customer_id, total FROM orders ORDER BY id")
        for row in cur:
            process(row)
```

Dynamic identifiers with `psycopg.sql` (never f-strings):

```python
from psycopg import Connection, sql
from psycopg.rows import DictRow

ALLOWED_TABLES = frozenset({"orders", "customers"})
ALLOWED_SORT = frozenset({"created_at", "total", "id"})

def list_rows(conn: Connection[DictRow], table: str, columns: list[str], sort: str) -> list[DictRow]:
    if table not in ALLOWED_TABLES or sort not in ALLOWED_SORT:   # Identifier quotes, it doesn't authorize
        raise ValueError(f"unsupported table/sort: {table!r}, {sort!r}")
    query = sql.SQL("SELECT {cols} FROM {table} ORDER BY {sort} DESC LIMIT %s").format(
        cols=sql.SQL(", ").join(map(sql.Identifier, columns)),
        table=sql.Identifier("public", table),      # -> "public"."orders"
        sort=sql.Identifier(sort),
    )
    return conn.execute(query, (100,)).fetchall()
```

Async: same API with `psycopg.AsyncConnection` and `psycopg_pool.AsyncConnectionPool` (`async with pool.connection() as conn: await conn.execute(...)`).

## 16. Transactions and isolation

| Level (Postgres) | Prevents | Typical use |
|---|---|---|
| `READ COMMITTED` (default) | dirty reads | most OLTP; each statement sees fresh snapshot |
| `REPEATABLE READ` | + non-repeatable reads (snapshot per tx) | reports needing a consistent snapshot |
| `SERIALIZABLE` | + write skew; may abort with `40001` | invariants across rows (balances, inventory, booking) |

```python
# SQLAlchemy: per engine or per connection
reporting_engine = engine.execution_options(isolation_level="REPEATABLE READ")
with engine.connect().execution_options(isolation_level="SERIALIZABLE") as conn: ...

# psycopg: set outside a transaction
import psycopg
conn.isolation_level = psycopg.IsolationLevel.SERIALIZABLE
```

Pessimistic locking and work queues:

```python
# lock the row for the rest of the transaction
order = session.scalars(select(Order).where(Order.id == 42).with_for_update()).one()

# job queue: concurrent workers grab different rows, no blocking
batch = session.scalars(
    select(Order)
    .where(Order.status == "paid")
    .order_by(Order.id)
    .limit(100)
    .with_for_update(skip_locked=True)
).all()
```

Retry serialization failures and deadlocks; the whole transaction must be re-run:

```python
import random
import time
from collections.abc import Callable

from sqlalchemy.exc import DBAPIError
from sqlalchemy.orm import Session, sessionmaker

from app.db import engine

SerializableSession = sessionmaker(
    engine.execution_options(isolation_level="SERIALIZABLE"), expire_on_commit=False
)
RETRYABLE_SQLSTATES = frozenset({"40001", "40P01"})   # serialization_failure, deadlock_detected

def run_in_tx[T](fn: Callable[[Session], T], *, attempts: int = 5) -> T:
    for attempt in range(1, attempts + 1):
        try:
            with SerializableSession.begin() as session:
                return fn(session)
        except DBAPIError as e:
            sqlstate = getattr(e.orig, "sqlstate", None)       # psycopg exposes .sqlstate
            if sqlstate not in RETRYABLE_SQLSTATES or attempt == attempts:
                raise
            time.sleep(min(2.0, 0.05 * 2**attempt) * random.random())   # full jitter
    raise AssertionError("unreachable")

def reserve_stock(session: Session) -> None:
    ...   # read stock, check, decrement; no side effects outside the DB in here

run_in_tx(reserve_stock)
```

Keep transactions short; never await HTTP calls or user input inside one. Send emails/events after commit (or via an outbox table written in the same transaction).

## 17. Idempotent writes

Client sends an `Idempotency-Key`; the unique constraint makes retries safe:

```sql
CREATE TABLE payments (
    id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    idempotency_key uuid NOT NULL UNIQUE,
    order_id        bigint NOT NULL REFERENCES orders(id),
    amount          numeric(12,2) NOT NULL,
    created_at      timestamptz NOT NULL DEFAULT now()
);
```

```python
import uuid
from decimal import Decimal

from psycopg import Connection
from psycopg.rows import DictRow

def record_payment(conn: Connection[DictRow], key: uuid.UUID, order_id: int, amount: Decimal) -> int:
    with conn.transaction():
        row = conn.execute(
            """
            INSERT INTO payments (idempotency_key, order_id, amount)
            VALUES (%s, %s, %s)
            ON CONFLICT (idempotency_key) DO NOTHING
            RETURNING id
            """,
            (key, order_id, amount),
        ).fetchone()
        if row is None:                            # duplicate request -> return original result
            row = conn.execute(
                "SELECT id FROM payments WHERE idempotency_key = %s", (key,)
            ).fetchone()
        assert row is not None
        return row["id"]
```

Other idempotent shapes: `UPDATE orders SET status = 'shipped' WHERE id = %s AND status = 'paid'` (check `rowcount`), and upserts keyed on natural keys (`external_event_id`).

## 18. Optimistic locking (version column)

With `version_id_col` (§9), SQLAlchemy emits `UPDATE ... SET version = 3 WHERE id = ? AND version = 2`; 0 rows matched raises `StaleDataError`.

```python
from sqlalchemy.orm.exc import StaleDataError

from app.db import SessionLocal
from app.models import Order

class ConflictError(Exception):
    def __init__(self, current_version: int | None) -> None:
        super().__init__(f"order changed concurrently (current version: {current_version})")
        self.current_version = current_version

def cancel_order(order_id: int, expected_version: int) -> None:
    try:
        with SessionLocal.begin() as session:
            order = session.get_one(Order, order_id)
            if order.version != expected_version:      # client sent stale ETag
                raise ConflictError(order.version)
            order.status = "cancelled"
    except StaleDataError:
        raise ConflictError(None) from None             # concurrent writer won between read and write
```

Plain SQL equivalent, e.g. behind an HTTP `If-Match` header:

```sql
UPDATE orders SET status = 'cancelled', version = version + 1
WHERE id = %(id)s AND version = %(expected)s
RETURNING version;          -- no row -> 409 Conflict / 412 Precondition Failed
```

| Strategy | When |
|---|---|
| optimistic (version column) | low contention, user edits with think time, HTTP ETags |
| `SELECT ... FOR UPDATE` | high contention, short server-side critical sections |
| `SERIALIZABLE` + retry | multi-row invariants that are hard to express as locks |
| atomic `UPDATE ... SET qty = qty - 1 WHERE qty > 0` | counters and stock; best when it fits |

## 19. Alembic migrations

```bash
alembic init -t async migrations       # templates: generic, async, multidb, pyproject
# migrations/env.py: from app.models import Base; target_metadata = Base.metadata
alembic revision --autogenerate -m "add orders.channel"
alembic upgrade head
alembic downgrade -1
alembic upgrade head --sql > migrate.sql   # offline: emit SQL for DBA review
alembic check                              # CI: fail if models and migrations diverge
alembic history --verbose; alembic current
```

Autogenerate is a draft. Review every file. It does not detect: table/column renames (shows drop + add = data loss), changes to server defaults reliably, enum value changes, or data migrations.

Online-safe pattern for a new `NOT NULL` column on a big table (expand, backfill, contract):

```python
# migrations/versions/2026_12_24_add_orders_channel.py
import sqlalchemy as sa
from alembic import op

revision = "a1b2c3d4e5f6"
down_revision = "f6e5d4c3b2a1"

def upgrade() -> None:
    op.execute("SET lock_timeout = '3s'")   # fail fast instead of queueing behind long queries

    # 1. expand: nullable column = metadata-only change, no table rewrite
    op.add_column("orders", sa.Column("channel", sa.String(20), nullable=True))

    # autocommit_block commits the migration tx; each statement below commits on its own,
    # so locks are released between steps (one big tx would hold every lock to the end)
    with op.get_context().autocommit_block():
        # 2. backfill in batches: short row locks, no giant tx
        conn = op.get_bind()
        while True:
            result = conn.execute(sa.text("""
                UPDATE orders SET channel = 'web'
                WHERE id IN (SELECT id FROM orders WHERE channel IS NULL LIMIT 10000)
            """))
            if result.rowcount == 0:
                break

        # 3. NOT NULL without a long ACCESS EXCLUSIVE scan
        op.execute("ALTER TABLE orders ADD CONSTRAINT ck_orders_channel_nn "
                   "CHECK (channel IS NOT NULL) NOT VALID")                     # instant
        op.execute("ALTER TABLE orders VALIDATE CONSTRAINT ck_orders_channel_nn")  # scans, writes allowed
        op.alter_column("orders", "channel", nullable=False)  # PG 12+ uses the valid check, no scan
        op.drop_constraint("ck_orders_channel_nn", "orders", type_="check")

        # 4. CONCURRENTLY can't run inside a transaction
        op.create_index("ix_orders_channel", "orders", ["channel"],
                        postgresql_concurrently=True, if_not_exists=True)

def downgrade() -> None:
    with op.get_context().autocommit_block():
        op.drop_index("ix_orders_channel", "orders", postgresql_concurrently=True, if_exists=True)
    op.drop_column("orders", "channel")
```

Very large backfills belong in a separate job, not a migration that blocks deploys.

| Change | Safe approach |
|---|---|
| rename column | add new, dual-write, backfill, switch reads, drop old (multiple deploys) |
| drop column | stop using it in code first, deploy, then drop |
| add FK | `ADD CONSTRAINT ... NOT VALID`, then `VALIDATE CONSTRAINT` |
| add index | `CREATE INDEX CONCURRENTLY` |
| change type | new column + backfill; in-place `ALTER TYPE` rewrites the table |
| default on new column | fine on PG 11+ (no rewrite for non-volatile defaults) |

Code and schema must be compatible both ways during a rolling deploy: old code on new schema, new code on old schema.

## 20. Indexing and EXPLAIN

```sql
CREATE INDEX CONCURRENTLY ix_orders_customer_created ON orders (customer_id, created_at DESC);
-- serves: WHERE customer_id = ? ORDER BY created_at DESC LIMIT 20

CREATE INDEX CONCURRENTLY ix_orders_pending ON orders (created_at) WHERE status = 'pending';  -- partial
CREATE INDEX CONCURRENTLY ix_customers_email_lower ON customers (lower(email));               -- expression
CREATE INDEX CONCURRENTLY ix_orders_cust_cover ON orders (customer_id) INCLUDE (total, status); -- index-only scan
CREATE INDEX CONCURRENTLY ix_orders_meta ON orders USING gin (meta jsonb_path_ops);          -- meta @> '{...}'
```

| Rule | Why |
|---|---|
| equality columns first, then range/sort column | composite B-tree is usable left to right |
| index every FK column you join or cascade on | Postgres doesn't create them automatically |
| query must match the expression (`lower(email) = ?`) | `WHERE email ILIKE ?` won't use `lower(email)` index |
| avoid indexing low-selectivity columns alone (`status`) | use a partial index instead |
| every index slows writes | drop unused ones (`pg_stat_user_indexes.idx_scan = 0`) |

```sql
EXPLAIN (ANALYZE, BUFFERS)        -- executes the query: wrap DML in BEGIN ... ROLLBACK; PG 18 adds BUFFERS by default
SELECT id, total FROM orders WHERE customer_id = 42 ORDER BY created_at DESC LIMIT 20;
```

| Plan node / sign | Meaning |
|---|---|
| `Seq Scan` on a big table with selective filter | missing or unusable index |
| `Index Scan` / `Index Only Scan` | good; Index Only needs `INCLUDE`d columns + vacuumed table |
| `Bitmap Heap Scan` | many matching rows; often fine |
| estimated `rows=` far from actual | stale statistics: `ANALYZE orders` |
| `Sort` with `external merge Disk` | `work_mem` too low or missing index for ORDER BY |
| `Nested Loop` with large outer side | missing index on inner join column |

From Python:

```python
from sqlalchemy import text

with engine.connect() as conn:
    plan = conn.execute(
        text("EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) "
             "SELECT id, total FROM orders WHERE customer_id = :cid ORDER BY created_at DESC LIMIT 20"),
        {"cid": 42},
    ).scalar_one()                       # list[dict]; plan[0]["Plan"]["Node Type"], ["Execution Time"]
```

SQLite: `EXPLAIN QUERY PLAN SELECT ...` shows `SEARCH orders USING INDEX ...` vs `SCAN orders`. Postgres: enable `pg_stat_statements` to find the queries worth optimizing.

## 21. Testing databases

Transaction-per-test fixture: every test runs inside an outer transaction that is rolled back, even if the code under test calls `commit()`:

```python
# tests/conftest.py
from collections.abc import Iterator
from decimal import Decimal

import pytest
from sqlalchemy import Engine, create_engine
from sqlalchemy.orm import Session
from testcontainers.postgres import PostgresContainer

from app.models import Base, Customer, Order

@pytest.fixture(scope="session")
def engine() -> Iterator[Engine]:
    with PostgresContainer("postgres:18-alpine", driver="psycopg") as pg:
        engine = create_engine(pg.get_connection_url())
        Base.metadata.create_all(engine)       # or run `alembic upgrade head` to test migrations too
        yield engine
        engine.dispose()

@pytest.fixture
def session(engine: Engine) -> Iterator[Session]:
    with engine.connect() as conn:
        outer = conn.begin()
        session = Session(bind=conn, join_transaction_mode="create_savepoint")  # commit() -> savepoint
        try:
            yield session
        finally:
            session.close()
            outer.rollback()

def test_cancel_bumps_version(session: Session) -> None:
    customer = Customer(email="t@example.com", name="Test")
    order = Order(customer=customer, total=Decimal("10.00"))
    session.add(order)
    session.commit()
    order.status = "cancelled"
    session.commit()
    assert order.version == 2
```

For plain `sqlite3` code, a fresh in-memory DB per test is fast enough:

```python
import sqlite3
from collections.abc import Iterator

import pytest

from app.store import SCHEMA

@pytest.fixture
def db() -> Iterator[sqlite3.Connection]:
    conn = sqlite3.connect(":memory:", autocommit=True, detect_types=sqlite3.PARSE_DECLTYPES)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    conn.executescript(SCHEMA)
    yield conn
    conn.close()
```

| Test DB | Pros | Cons |
|---|---|---|
| SQLite in-memory for a Postgres app | instant, no infra | different types, no `jsonb`/`FOR UPDATE`/`ON CONFLICT` nuances, lax typing; hides real bugs |
| real Postgres via testcontainers | same engine as prod, migrations testable | needs Docker; ~2s startup per session |
| shared CI Postgres service | no Docker-in-Docker | test isolation is on you (rollback fixture) |

Run `alembic upgrade head` then `alembic downgrade base` once in CI to catch broken migrations. More fixture patterns: "Python 3 Testing Guide".

## 22. DuckDB

For analytical queries over Parquet/CSV or large local datasets, use DuckDB instead of SQLite or Postgres: see "Python 3 Data Processing". DuckDB can also attach SQLite or Postgres databases and query them directly.

## 23. Cheat sheet

```python
# sqlite3
conn = sqlite3.connect(path, autocommit=True, timeout=5, detect_types=sqlite3.PARSE_DECLTYPES)
conn.row_factory = sqlite3.Row
conn.executescript("PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; PRAGMA busy_timeout=5000;")
conn.execute("BEGIN IMMEDIATE"); ...; conn.execute("COMMIT")   # commit() is a no-op in autocommit=True
conn.executemany("INSERT INTO t VALUES (?, ?)", rows)
conn.execute("INSERT ... ON CONFLICT (k) DO UPDATE SET v = excluded.v RETURNING id")
conn.backup(dst_conn); conn.execute("VACUUM INTO ?", (dest,))

# SQLAlchemy 2.0
id: Mapped[int] = mapped_column(primary_key=True)
note: Mapped[str | None]
orders: Mapped[list["Order"]] = relationship(back_populates="customer", lazy="raise")
with SessionLocal.begin() as s: s.add(obj)
s.get(Order, 1); s.scalar(select(Order).where(...)); s.scalars(stmt).all(); s.execute(stmt).all()
select(Customer).options(selectinload(Customer.orders))      # collections
select(Order).options(joinedload(Order.customer))            # many-to-one
s.execute(insert(Order), list_of_dicts)                      # bulk insert
select(Order).with_for_update(skip_locked=True)              # work queue

# psycopg 3
with pool.connection() as conn: conn.execute("... %s", (v,))
with cur.copy("COPY t (a, b) FROM STDIN") as cp: cp.write_row((a, b))
with conn.cursor(name="big") as cur: ...                     # server-side cursor
sql.SQL("SELECT * FROM {}").format(sql.Identifier(table))
```

Checklist:

- [ ] Parameters always bound (`?`, `%s`, `:name`); identifiers whitelisted or composed with `psycopg.sql`
- [ ] SQLite: WAL, `foreign_keys=ON`, `busy_timeout`, PRAGMAs before any transaction, explicit datetime adapters
- [ ] Money as `Decimal`/`numeric` or integer cents, timestamps as `timestamptz` / aware UTC
- [ ] Constraints in the DB (`NOT NULL`, `UNIQUE`, `CHECK`, FKs), not only in Python
- [ ] Every FK column indexed; queries checked with `EXPLAIN (ANALYZE, BUFFERS)`
- [ ] Eager loading chosen per query; `lazy="raise"` catches N+1
- [ ] Short transactions; no network calls inside; retries for `40001`/`40P01`
- [ ] Concurrency strategy per write: atomic UPDATE, version column, `FOR UPDATE`, or SERIALIZABLE
- [ ] Idempotency keys on externally triggered writes
- [ ] Migrations reviewed, expand/contract, `CONCURRENTLY`, `lock_timeout`, tested up and down in CI
- [ ] Pool sized (`pool_size + max_overflow` × instances < `max_connections`), `pool_pre_ping=True`
- [ ] Tests run against real Postgres with a rollback-per-test fixture
