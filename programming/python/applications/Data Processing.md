# Python 3 Data Processing

Dec 24, 2026

Tabular data with Polars (expressions, lazy engine) and DuckDB (SQL over files), Parquet as the storage format, Arrow as the glue; pandas appears only as a translation table. Assumes Polars 1.x and DuckDB 1.x. Databases in general: see the Databases and SQL guide.

## Contents

- [1. Pick the tool](#1-pick-the-tool)
- [2. Polars basics: reading data](#2-polars-basics-reading-data)
- [3. Expressions](#3-expressions)
- [4. Aggregation, joins, reshaping](#4-aggregation-joins-reshaping)
  - [group_by](#group_by)
  - [Joins](#joins)
  - [Window functions: `.over()`](#window-functions-over)
  - [pivot / unpivot](#pivot--unpivot)
  - [Concatenation](#concatenation)
- [5. Strings, datetimes, nulls](#5-strings-datetimes-nulls)
  - [`.str`](#str)
  - [Parsing and `.dt`](#parsing-and-dt)
  - [Nulls vs NaN](#nulls-vs-nan)
- [6. Lazy API](#6-lazy-api)
  - [Larger than memory](#larger-than-memory)
  - [Debugging a lazy query](#debugging-a-lazy-query)
- [7. Writing Parquet](#7-writing-parquet)
- [8. DuckDB: SQL over files](#8-duckdb-sql-over-files)
- [9. DuckDB with Polars, persistence, export](#9-duckdb-with-polars-persistence-export)
- [10. Arrow and pandas interop](#10-arrow-and-pandas-interop)
- [11. Schema checks and validation](#11-schema-checks-and-validation)
- [12. Stdlib alternatives for small data](#12-stdlib-alternatives-for-small-data)
- [13. End-to-end pipeline: e-commerce orders](#13-end-to-end-pipeline-e-commerce-orders)
- [14. Performance](#14-performance)
- [15. Cheat sheet](#15-cheat-sheet)

## 1. Pick the tool

| Data / task | Use | Why |
|---|---|---|
| < ~10k rows, one-off script | stdlib `csv`, `statistics` | no dependencies (§12) |
| 10 MB - tens of GB, transformations in code | Polars (lazy) | expressions, multi-threaded, streaming engine |
| ad-hoc analysis, joins across many files, SQL fluency | DuckDB | SQL directly over Parquet/CSV/JSON, out-of-core |
| existing pandas code, sklearn/matplotlib interop | pandas at the edges | convert with `to_pandas()` only at the boundary |
| row-level validation of untrusted input | pydantic | per-record errors (§13) |

Install: `uv add polars duckdb pyarrow` (pyarrow: for pandas/Arrow interop; some DuckDB↔Polars conversions use it too).

## 2. Polars basics: reading data

```python
import polars as pl

orders = pl.read_csv(
    "orders.csv",
    schema_overrides={"order_id": pl.Int64, "customer_id": pl.String, "sku": pl.Categorical},
    null_values=["", "NULL", "N/A"],
    try_parse_dates=True,               # ISO dates/datetimes only; otherwise parse with .str (§5)
    encoding="utf8",
)

events = pl.read_ndjson("events.ndjson")        # one JSON object per line
prices = pl.read_parquet("prices.parquet", columns=["sku", "price"])   # column pruning at read time

print(orders.schema)        # Schema({'order_id': Int64, ...})
print(orders.describe())    # count, mean, std, min, quartiles, max
print(orders.head(5))
print(orders.estimated_size("mb"))
```

Inference reads a sample (`infer_schema_length=100` by default); wrong guesses on sparse columns are common. Fix with `schema_overrides=` or `infer_schema_length=None` (full scan) or `infer_schema=False` (everything as `String`, cast explicitly).

From Python objects:

```python
df = pl.DataFrame(
    {"sku": ["A1", "B2", "A1"], "qty": [2, 1, 5], "price": [9.99, 24.5, 9.99]},
    schema={"sku": pl.String, "qty": pl.Int32, "price": pl.Float64},
)
rows = df.to_dicts()                  # list[dict[str, Any]]
df2 = pl.from_dicts(rows)
```

## 3. Expressions

An expression describes a computation; the context (`select`, `with_columns`, `filter`, `group_by().agg()`) executes it. No `df["a"] = ...` mutation, no row loops.

```python
import polars as pl

df = pl.read_parquet("orders.parquet")

out = (
    df
    .filter(pl.col("status") == "paid", pl.col("qty") > 0)   # multiple predicates = AND
    .with_columns(
        revenue=pl.col("qty") * pl.col("unit_price"),          # kwargs name the output column
        sku=pl.col("sku").str.to_uppercase(),
    )
    .with_columns(
        tier=pl.when(pl.col("revenue") >= 1_000).then(pl.lit("large"))
              .when(pl.col("revenue") >= 100).then(pl.lit("medium"))
              .otherwise(pl.lit("small")),
    )
    .select("order_id", "customer_id", "revenue", "tier")
    .sort("revenue", descending=True)
)
```

All expressions in one `with_columns`/`select` call run in parallel and cannot see each other's outputs; chain calls when one depends on another.

Selectors and bulk operations:

```python
import polars.selectors as cs

df.select(cs.numeric())                                  # by dtype
df.select(cs.starts_with("amount_"))
df.with_columns(cs.string().str.strip_chars())           # trim every string column
df.with_columns(pl.col("price", "tax").round(2))
df.with_columns((cs.numeric() / 100).name.suffix("_pct"))   # derive renamed copies
```

Useful expression methods:

```python
pl.col("x").cast(pl.Int64, strict=False)       # strict=False: failures become null
pl.col("x").is_in(["a", "b"])
pl.col("x").is_between(10, 20)
pl.col("x").clip(0, 100)
pl.col("x").n_unique()
pl.col("x").quantile(0.95)
pl.col("x").rank("dense", descending=True)
pl.col("x").shift(1)                           # previous row
pl.col("x").diff()
pl.col("x").cum_sum()
pl.concat_str(["first", "last"], separator=" ")
pl.col("tags").list.len()                      # list namespace; .list.explode via df.explode("tags")
pl.col("meta").struct.field("country")         # struct namespace (nested JSON)
```

## 4. Aggregation, joins, reshaping

### group_by

```python
summary = (
    df.group_by("customer_id")                              # no ordering guarantee unless maintain_order=True
    .agg(
        pl.len().alias("orders"),                           # pl.len(), not pl.count()
        pl.col("revenue").sum().alias("total"),
        pl.col("revenue").mean().alias("avg"),
        pl.col("revenue").max().alias("largest"),
        pl.col("sku").n_unique().alias("distinct_skus"),
        pl.col("status").filter(pl.col("status") == "refunded").len().alias("refunds"),
    )
    .sort("total", descending=True)
    .head(20)                                               # or df.top_k(20, by="total")
)
```

Time buckets (input must be sorted on the key):

```python
hourly = (
    df.sort("ts")
    .group_by_dynamic("ts", every="1h", group_by="region")  # "1d", "1w", "1mo" also valid
    .agg(pl.len().alias("n"), pl.col("revenue").sum())
)
```

### Joins

```python
customers = pl.read_parquet("customers.parquet")

joined = df.join(customers, on="customer_id", how="left")                  # inner | left | right | full | semi | anti | cross
joined = df.join(customers, left_on="cust", right_on="id", how="inner", validate="m:1")   # assert uniqueness
no_profile = df.join(customers, on="customer_id", how="anti")              # rows without a match
```

`validate="m:1"` (also `"1:1"`, `"1:m"`) raises when the right side has duplicate keys, which prevents silent row explosion. Overlapping non-key column names get `_right` suffix (`suffix=` to change).

`join_asof`: match each row to the nearest earlier row (both frames sorted on `on`):

```python
from datetime import timedelta

trades = pl.read_parquet("trades.parquet").sort("ts")        # ts, symbol, qty
quotes = pl.read_parquet("quotes.parquet").sort("ts")        # ts, symbol, bid, ask

enriched = trades.join_asof(
    quotes,
    on="ts",
    by="symbol",                     # match within each symbol
    strategy="backward",             # last quote at or before the trade
    tolerance=timedelta(seconds=5),  # no quote within 5s -> null
)
```

### Window functions: `.over()`

Aggregate or rank per group without collapsing rows:

```python
df = df.with_columns(
    customer_total=pl.col("revenue").sum().over("customer_id"),
    share=pl.col("revenue") / pl.col("revenue").sum().over("customer_id"),
    rank_in_cust=pl.col("revenue").rank("dense", descending=True).over("customer_id"),
    running=pl.col("revenue").cum_sum().over("customer_id", order_by="ts"),
    prev_ts=pl.col("ts").shift(1).over("customer_id", order_by="ts"),
)

# latest row per customer
latest = df.filter(pl.col("ts") == pl.col("ts").max().over("customer_id"))
# or: df.sort("ts").group_by("customer_id").last()
# dedupe: df.unique(subset=["order_id"], keep="last", maintain_order=True)

# rolling windows by time
df.sort("ts").with_columns(
    rev_7d=pl.col("revenue").rolling_sum_by("ts", window_size="7d"),
)
```

### pivot / unpivot

```python
wide = df.pivot(on="status", index="customer_id", values="revenue", aggregate_function="sum")
# columns: customer_id, paid, refunded, ...  (missing combinations -> null)

long = wide.unpivot(index="customer_id", on=["paid", "refunded"],
                    variable_name="status", value_name="revenue")
```

`pivot` is used eagerly: the output columns depend on the data. Collect first, or in a lazy query pass the expected columns explicitly (newer Polars releases only).

### Concatenation

```python
pl.concat([jan, feb, mar])                         # vertical, schemas must match
pl.concat([a, b], how="diagonal")                  # union columns, fill missing with null
pl.concat([a, b], how="horizontal")                # same height
```

## 5. Strings, datetimes, nulls

### `.str`

```python
df.with_columns(
    email=pl.col("email").str.strip_chars().str.to_lowercase(),
    domain=pl.col("email").str.extract(r"@(.+)$", group_index=1),
    is_gmail=pl.col("email").str.ends_with("@gmail.com"),
    phone=pl.col("phone").str.replace_all(r"[^\d+]", ""),
    has_promo=pl.col("coupon").str.contains(r"^SAVE\d{2}$"),
    first_name=pl.col("name").str.split(" ").list.first(),
    code=pl.col("code").str.zfill(6),
)
```

### Parsing and `.dt`

```python
logs = pl.DataFrame({"raw": ["2026-12-24 08:15:02", "2026-12-24 09:01:59", "garbage"]})

logs = logs.with_columns(
    ts=pl.col("raw").str.to_datetime("%Y-%m-%d %H:%M:%S", time_zone="UTC", strict=False),
)                                              # "garbage" -> null with strict=False

logs.with_columns(
    day=pl.col("ts").dt.date(),
    hour=pl.col("ts").dt.hour(),
    dow=pl.col("ts").dt.weekday(),             # Monday=1 ... Sunday=7
    bucket=pl.col("ts").dt.truncate("15m"),
    local=pl.col("ts").dt.convert_time_zone("Europe/Warsaw"),
    age_h=(pl.col("ts").max() - pl.col("ts")).dt.total_hours(),   # hours behind the newest row
)

# epoch seconds -> datetime
pl.from_epoch(pl.col("epoch_s"), time_unit="s")
```

`dt.replace_time_zone("UTC")` attaches a zone to naive values; `dt.convert_time_zone(...)` converts an aware value.

### Nulls vs NaN

Null = missing (any dtype); NaN is a float value. They are different: `is_null()` does not find NaN.

```python
df.null_count()                                        # per-column null counts
df.filter(pl.col("email").is_null())
df.drop_nulls(subset=["order_id", "ts"])
df.with_columns(
    country=pl.col("country").fill_null("unknown"),
    price=pl.col("price").fill_null(strategy="forward"),
    shipping=pl.coalesce("ship_cost", "default_ship", pl.lit(0.0)),
    ratio=(pl.col("a") / pl.col("b")).fill_nan(None),   # NaN -> null
)
# null in comparisons propagates: null == 1 -> null, and filter drops null rows
pl.col("x").eq_missing(1)                              # null-safe equality
```

## 6. Lazy API

`scan_*` builds a query plan; `collect()` runs it after optimization (predicate pushdown, projection pushdown, common subexpression elimination). Prefer lazy for anything read from files.

```python
import polars as pl

lf = (
    pl.scan_parquet("data/orders/*.parquet")        # glob; nothing is read yet
    .filter(pl.col("ts") >= pl.datetime(2026, 1, 1))     # pushed into the Parquet reader (row-group skipping)
    .group_by("sku")
    .agg(pl.col("revenue").sum())
    .sort("revenue", descending=True)
    .head(10)
)

print(lf.explain())              # optimized plan; look for PROJECT 2/12 COLUMNS and the filter inside the scan
print(lf.explain(optimized=False))
df = lf.collect()                # in-memory result
```

Other scanners: `pl.scan_csv(path, schema_overrides=...)`, `pl.scan_ndjson(path)`, `pl.scan_ipc(path)`.

Schema without running the query:

```python
lf.collect_schema()              # prefer over lf.schema, which is expensive on LazyFrame
```

### Larger than memory

```python
# streaming engine: processes in batches
df = lf.collect(engine="streaming")

# write straight to disk without materializing the result
(
    pl.scan_csv("raw/2026-*.csv", schema_overrides={"order_id": pl.Int64})
    .filter(pl.col("status") != "test")
    .with_columns(pl.col("created").str.to_datetime("%Y-%m-%dT%H:%M:%S%z"))
    .sink_parquet("clean/orders.parquet", compression="zstd")
)
```

`collect(engine="streaming")` replaces the old `collect(streaming=True)`. Not every operation has a streaming implementation yet; unsupported ones fall back to the in-memory engine for that part of the plan.

### Debugging a lazy query

```python
lf.profile()                     # (result, timings DataFrame per node)
lf.head(5).collect()             # cheap sanity check on a slice
lf.show_graph()                  # graphviz plan (needs graphviz installed)
```

## 7. Writing Parquet

```python
df.write_parquet("out/orders.parquet", compression="zstd", compression_level=3)
df.write_csv("out/orders.csv")
df.write_ndjson("out/orders.ndjson")

# Hive-partitioned dataset: out/orders/day=2026-12-24/....parquet
df.with_columns(day=pl.col("ts").dt.date()).write_parquet(
    "out/orders",
    partition_by="day",
)

# read it back; partition column restored from the path
pl.scan_parquet("out/orders/**/*.parquet", hive_partitioning=True)
```

Rules of thumb:

- Parquet over CSV for anything you read twice: typed, compressed 5-10x, column pruning, row-group statistics for filter pushdown.
- Target 100 MB - 1 GB per file; partition by low-cardinality columns you filter on (day, region), never by id.
- Sort by the column you filter on most before writing: min/max statistics then skip row groups.
- `partition_by` in `write_parquet` is relatively new; on older 1.x releases use DuckDB's `COPY ... PARTITION_BY` (§9) or loop over `df.partition_by("day", as_dict=True)`.

## 8. DuckDB: SQL over files

DuckDB runs in-process (no server) and queries files directly.

```python
import duckdb

top = duckdb.sql("""
    SELECT sku, sum(qty * unit_price) AS revenue, count(*) AS orders
    FROM 'data/orders/*.parquet'
    WHERE status = 'paid' AND ts >= TIMESTAMP '2026-01-01'
    GROUP BY ALL
    ORDER BY revenue DESC
    LIMIT 10
""")                       # lazy relation; nothing runs until you materialize

top.show()                 # pretty-print
rows = top.fetchall()      # list[tuple]
df = top.pl()              # Polars DataFrame
tbl = top.fetch_arrow_table()   # pyarrow.Table
```

Table functions for other formats:

```python
duckdb.sql("SELECT * FROM read_csv('raw/*.csv', header = true, dateformat = '%Y-%m-%d') LIMIT 5")
duckdb.sql("SELECT * FROM read_csv('raw/*.csv', types = {'order_id': 'BIGINT'}, nullstr = 'N/A')")
duckdb.sql("SELECT * FROM read_json('events.ndjson', format = 'newline_delimited')")
duckdb.sql("SELECT * FROM read_parquet('data/**/*.parquet', hive_partitioning = true)")
duckdb.sql("DESCRIBE SELECT * FROM 'orders.parquet'")       # column names and types
duckdb.sql("SUMMARIZE SELECT * FROM 'orders.parquet'")      # per-column stats in one call
```

Parameters: always bind values, never f-string them (see Secure Coding guide).

```python
duckdb.execute(
    "SELECT * FROM 'orders.parquet' WHERE customer_id = ? AND ts >= ?",
    ["c-1042", "2026-12-01"],
).pl()
```

SQL features worth knowing:

```sql
-- QUALIFY filters on window results (no subquery)
SELECT * FROM 'orders.parquet'
QUALIFY row_number() OVER (PARTITION BY customer_id ORDER BY ts DESC) = 1;

-- column selection helpers
SELECT * EXCLUDE (internal_note) FROM 'orders.parquet';
SELECT * REPLACE (lower(email) AS email) FROM 'customers.parquet';
SELECT COLUMNS('amount_.*') FROM 'orders.parquet';

-- percentile, ASOF join
SELECT quantile_cont(latency_ms, 0.95) FROM 'access.parquet';
SELECT t.*, q.bid FROM trades t ASOF LEFT JOIN quotes q ON t.symbol = q.symbol AND t.ts >= q.ts;

-- PIVOT
PIVOT 'orders.parquet' ON status USING sum(revenue) GROUP BY customer_id;
```

## 9. DuckDB with Polars, persistence, export

Polars DataFrames (and Arrow tables, pandas frames) in scope are queryable by variable name (replacement scan):

```python
import duckdb
import polars as pl

orders = pl.read_parquet("orders.parquet")
customers = pl.read_parquet("customers.parquet")

result: pl.DataFrame = duckdb.sql("""
    SELECT c.country, count(*) AS n, sum(o.revenue) AS revenue
    FROM orders o JOIN customers c USING (customer_id)
    GROUP BY c.country
    ORDER BY revenue DESC
""").pl()
```

Polars can also run SQL on its own frames, handy for simple cases:

```python
pl.SQLContext(orders=orders).execute("SELECT sku, sum(revenue) FROM orders GROUP BY sku", eager=True)
```

Lazy Polars frames to DuckDB: `lf.collect()` first, or write Parquet and query that. Use `pl.from_arrow(...)` for zero-copy exchange.

Persistent database and explicit connections:

```python
import duckdb

con = duckdb.connect("warehouse.duckdb")             # file created on first write
con.execute("""
    CREATE OR REPLACE TABLE orders AS
    SELECT * FROM read_parquet('clean/orders/**/*.parquet', hive_partitioning = true)
""")
con.execute("CREATE INDEX IF NOT EXISTS ix_orders_cust ON orders (customer_id)")  # only helps point lookups

print(con.sql("SELECT count(*) FROM orders").fetchone())
con.register("fresh", pl.DataFrame({"order_id": [1], "revenue": [9.5]}))   # expose a frame under a name
con.execute("INSERT INTO orders (order_id, revenue) SELECT * FROM fresh")
con.close()

# context manager form
with duckdb.connect("warehouse.duckdb", read_only=True) as ro:   # many readers, one writer process
    df = ro.sql("SELECT sku, sum(revenue) AS r FROM orders GROUP BY sku").pl()
```

Limits: `duckdb.sql` on the default module-level connection is shared and not thread-safe for concurrent use; give each thread its own `con.cursor()`.

Export (`COPY ... TO`):

```python
duckdb.sql("""
    COPY (
        SELECT *, CAST(ts AS DATE) AS day FROM read_csv('raw/*.csv')
    ) TO 'clean/orders' (FORMAT parquet, PARTITION_BY (day), COMPRESSION zstd, OVERWRITE_OR_IGNORE)
""")
duckdb.sql("COPY (SELECT * FROM orders) TO 'orders.csv' (HEADER, DELIMITER ',')")
duckdb.sql("COPY orders TO 'orders.parquet' (FORMAT parquet, ROW_GROUP_SIZE 500000)")
```

Tuning for big jobs:

```python
con = duckdb.connect()
con.execute("SET memory_limit = '8GB'")
con.execute("SET threads = 8")
con.execute("SET temp_directory = '/var/tmp/duckdb'")   # spill-to-disk location
```

## 10. Arrow and pandas interop

Arrow is the in-memory columnar format shared by Polars, DuckDB, and pandas; conversions are usually zero-copy for numeric columns.

```python
import polars as pl
import pyarrow as pa
import pyarrow.parquet as pq

df = pl.read_parquet("orders.parquet")

tbl: pa.Table = df.to_arrow()
df_again = pl.from_arrow(tbl)

pdf = df.to_pandas()                  # needs pandas + pyarrow
df_from_pd = pl.from_pandas(pdf)

# Arrow dataset: file-level scan with filters, no pandas/Polars needed
import pyarrow.dataset as ds
dataset = ds.dataset("out/orders", format="parquet", partitioning="hive")
tbl = dataset.to_table(filter=ds.field("day") == "2026-12-24", columns=["order_id", "revenue"])

# Parquet metadata without reading data
meta = pq.ParquetFile("orders.parquet").metadata
print(meta.num_rows, meta.num_row_groups, meta.row_group(0).column(0).statistics)
```

pandas translation:

| pandas | Polars |
|---|---|
| `pd.read_csv(p)` | `pl.read_csv(p)` / `pl.scan_csv(p)` |
| `df["a"]` / `df[["a","b"]]` | `df["a"]` / `df.select("a", "b")` |
| `df.loc[df.x > 1]` | `df.filter(pl.col("x") > 1)` |
| `df["c"] = df.a * 2` | `df.with_columns(c=pl.col("a") * 2)` |
| `df.assign(c=lambda d: d.a + 1)` | `df.with_columns(c=pl.col("a") + 1)` |
| `df.groupby("k").agg(s=("v", "sum"))` | `df.group_by("k").agg(s=pl.col("v").sum())` |
| `df.groupby("k").size()` | `df.group_by("k").agg(pl.len())` |
| `df.groupby("k")["v"].transform("sum")` | `pl.col("v").sum().over("k")` |
| `df.merge(o, on="k", how="left")` | `df.join(o, on="k", how="left")` |
| `pd.merge_asof(a, b, on="t")` | `a.join_asof(b, on="t")` |
| `df.sort_values("a", ascending=False)` | `df.sort("a", descending=True)` |
| `df.drop_duplicates(["k"])` | `df.unique(subset=["k"], keep="first", maintain_order=True)` |
| `df.rename(columns={"a": "b"})` | `df.rename({"a": "b"})` |
| `df.drop(columns=["a"])` | `df.drop("a")` |
| `df.fillna(0)` | `df.fill_null(0)` |
| `df.isna().sum()` | `df.null_count()` |
| `df.astype({"a": "int64"})` | `df.cast({"a": pl.Int64})` |
| `df.melt(...)` | `df.unpivot(...)` |
| `df.pivot_table(index=, columns=, values=, aggfunc=)` | `df.pivot(on=, index=, values=, aggregate_function=)` |
| `df.apply(f, axis=1)` | avoid; express with `pl.when`/expressions, or `map_elements` as a last resort |
| `s.str.lower()` / `s.dt.hour` | `pl.col("s").str.to_lowercase()` / `.dt.hour()` |
| `pd.to_datetime(s)` | `pl.col("s").str.to_datetime()` |
| `df.resample("1h", on="t").sum()` | `df.sort("t").group_by_dynamic("t", every="1h").agg(...)` |
| `df.shift(1)` / `df.cumsum()` | `pl.col(...).shift(1)` / `.cum_sum()` |
| `df.head()` / `df.shape` | `df.head()` / `df.shape` |

Habit differences: no index (use columns), no in-place mutation, no implicit alignment, nullable dtypes by default, strict types (an `Int64` column never becomes float because of a missing value).

## 11. Schema checks and validation

Cheap structural checks with Polars alone:

```python
import polars as pl

EXPECTED: dict[str, pl.DataType] = {
    "order_id": pl.Int64,
    "customer_id": pl.String,
    "qty": pl.Int32,
    "unit_price": pl.Float64,
    "ts": pl.Datetime("us", "UTC"),
}

def check_schema(df: pl.DataFrame, expected: dict[str, pl.DataType] = EXPECTED) -> None:
    actual = dict(df.schema)
    missing = expected.keys() - actual.keys()
    mismatched = {c: (expected[c], actual[c]) for c in expected.keys() & actual.keys() if expected[c] != actual[c]}
    if missing or mismatched:
        raise ValueError(f"schema drift: missing={sorted(missing)} mismatched={mismatched}")

def check_rules(df: pl.DataFrame) -> None:
    bad = df.filter(
        (pl.col("qty") <= 0) | pl.col("unit_price").is_null() | (pl.col("unit_price") < 0)
    )
    if df["order_id"].is_duplicated().any():
        raise ValueError("duplicate order_id")
    if not bad.is_empty():
        raise ValueError(f"{bad.height} invalid rows, sample:\n{bad.head(5)}")
```

Operator precedence: `|` and `&` bind tighter than comparisons, so parenthesize every comparison (`(pl.col("qty") <= 0) | ...`).

Declarative validation with pandera (Polars backend):

```python
import pandera.polars as pa
import polars as pl

class OrderSchema(pa.DataFrameModel):
    order_id: int = pa.Field(unique=True, ge=1)
    customer_id: str = pa.Field(str_matches=r"^c-\d+$")
    qty: int = pa.Field(gt=0)
    unit_price: float = pa.Field(ge=0, nullable=False)

validated = OrderSchema.validate(df, lazy=True)     # lazy=True: collect all failures, not just the first
```

Row-level validation of untrusted records (API payloads, a few thousand rows) with pydantic:

```python
from datetime import datetime
from pydantic import BaseModel, Field, TypeAdapter

class Order(BaseModel):
    order_id: int = Field(ge=1)
    customer_id: str
    qty: int = Field(gt=0)
    unit_price: float = Field(ge=0)
    ts: datetime

orders = TypeAdapter(list[Order]).validate_python(df.to_dicts())   # ValidationError lists every bad row
```

Pydantic is too slow for millions of rows; use Polars/pandera there.

## 12. Stdlib alternatives for small data

```python
import csv
import statistics
from collections import defaultdict
from itertools import groupby
from operator import itemgetter
from pathlib import Path

with Path("orders.csv").open(newline="", encoding="utf-8") as f:
    rows = list(csv.DictReader(f))                        # all values are str

for r in rows:
    r["revenue"] = int(r["qty"]) * float(r["unit_price"])

# group + aggregate: defaultdict for unsorted data
by_customer: defaultdict[str, list[float]] = defaultdict(list)
for r in rows:
    by_customer[r["customer_id"]].append(r["revenue"])
totals = {c: sum(v) for c, v in by_customer.items()}

# itertools.groupby needs input sorted by the same key
key = itemgetter("sku")
for sku, grp in groupby(sorted(rows, key=key), key=key):
    revenues = [r["revenue"] for r in grp]
    print(sku, len(revenues), statistics.fmean(revenues), statistics.median(revenues))

lat = [float(r["latency_ms"]) for r in rows]
p95 = statistics.quantiles(lat, n=20)[-1]                 # 95th percentile
```

Write with `csv.DictWriter(f, fieldnames=[...])`, `writeheader()`, `writerows(...)`. Switch to Polars when the data no longer fits comfortably in a list of dicts (roughly > 100k rows) or when you need joins.

## 13. End-to-end pipeline: e-commerce orders

Raw `orders/*.csv` and `customers.ndjson` in, validated Parquet out, report printed. Lazy where possible; schema fixed up front.

```python
import logging
from dataclasses import dataclass
from pathlib import Path

import duckdb
import polars as pl

log = logging.getLogger("orders_pipeline")

ORDER_SCHEMA: dict[str, pl.DataType] = {
    "order_id": pl.Int64,
    "customer_id": pl.String,
    "sku": pl.String,
    "qty": pl.Int32,
    "unit_price": pl.Float64,
    "status": pl.String,
    "created": pl.String,           # parsed explicitly in clean()
}

@dataclass(frozen=True, slots=True)
class Paths:
    raw_orders: Path
    raw_customers: Path
    clean_dir: Path

def ingest(p: Paths) -> tuple[pl.LazyFrame, pl.LazyFrame]:
    orders = pl.scan_csv(
        p.raw_orders / "*.csv",
        schema_overrides=ORDER_SCHEMA,
        null_values=["", "NULL"],
    )
    customers = pl.scan_ndjson(p.raw_customers)           # fields: customer_id, country, segment, email
    return orders, customers

def clean(orders: pl.LazyFrame, customers: pl.LazyFrame) -> pl.LazyFrame:
    orders = (
        orders
        .with_columns(
            ts=pl.col("created").str.to_datetime("%Y-%m-%dT%H:%M:%S%z", strict=False)
                .dt.convert_time_zone("UTC"),
            status=pl.col("status").str.strip_chars().str.to_lowercase(),
            sku=pl.col("sku").str.strip_chars().str.to_uppercase(),
        )
        .drop("created")
        .drop_nulls(["order_id", "customer_id", "ts"])
        .filter(pl.col("qty") > 0, pl.col("unit_price") >= 0, pl.col("status") != "test")
        .unique(subset=["order_id"], keep="last", maintain_order=True)   # reruns/duplicates in exports
        .with_columns(revenue=pl.col("qty") * pl.col("unit_price"), day=pl.col("ts").dt.date())
    )
    dim = customers.select("customer_id", "country", "segment").unique("customer_id")
    return orders.join(dim, on="customer_id", how="left", validate="m:1").with_columns(
        country=pl.col("country").fill_null("unknown"),
        segment=pl.col("segment").fill_null("unknown"),
    )

def validate(lf: pl.LazyFrame) -> None:
    stats = lf.select(
        rows=pl.len(),
        no_ts=pl.col("ts").is_null().sum(),
        neg_revenue=(pl.col("revenue") < 0).sum(),
        unknown_customers=(pl.col("country") == "unknown").sum(),
    ).collect().row(0, named=True)
    log.info("validation stats: %s", stats)
    if stats["rows"] == 0:
        raise ValueError("no rows after cleaning")
    if stats["unknown_customers"] / stats["rows"] > 0.05:
        raise ValueError(f"too many orders without customer match: {stats}")

def write(lf: pl.LazyFrame, out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    df = lf.collect(engine="streaming")
    df.write_parquet(out, partition_by="day", compression="zstd")
    log.info("wrote %d rows to %s", df.height, out)

def report(clean_dir: Path) -> pl.DataFrame:
    return duckdb.sql(f"""
        WITH daily AS (
            SELECT day, country, sum(revenue) AS revenue, count(*) AS orders
            FROM read_parquet('{clean_dir.as_posix()}/**/*.parquet', hive_partitioning = true)
            WHERE status = 'paid'
            GROUP BY day, country
        )
        SELECT *, avg(revenue) OVER (PARTITION BY country ORDER BY day ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS revenue_7d_avg
        FROM daily
        QUALIFY day = max(day) OVER ()
        ORDER BY revenue DESC
        LIMIT 10
    """).pl()

def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    paths = Paths(Path("raw/orders"), Path("raw/customers.ndjson"), Path("clean/orders"))
    orders, customers = ingest(paths)
    cleaned = clean(orders, customers)
    validate(cleaned)
    write(cleaned, paths.clean_dir)
    with pl.Config(tbl_rows=20, tbl_cols=10, fmt_str_lengths=40):
        print(report(paths.clean_dir))

if __name__ == "__main__":
    main()
```

Notes:

- The f-string in `report` interpolates a path you control, not user input; user-supplied values go through `?` parameters (§8).
- `validate` runs the full plan once, then `write` runs it again; cache with `cleaned.collect().lazy()` when the sources are slow, or restructure to collect once and validate the DataFrame.
- Idempotent reruns: write to `clean/orders` after removing it (or use DuckDB `OVERWRITE_OR_IGNORE`), never append blindly.
- Schedule with cron or a workflow runner (Toolbox guide, scheduling); tests: build small `pl.DataFrame`s and compare with `polars.testing.assert_frame_equal`.

Testing a transformation:

```python
import polars as pl
from polars.testing import assert_frame_equal

def test_unique_keeps_last() -> None:
    orders = pl.LazyFrame({
        "order_id": [1, 1], "customer_id": ["c1", "c1"], "sku": ["a", "a"],
        "qty": [1, 2], "unit_price": [5.0, 5.0], "status": ["paid", "paid"],
        "created": ["2026-12-24T10:00:00+0000"] * 2,
    })
    customers = pl.LazyFrame({"customer_id": ["c1"], "country": ["PL"], "segment": ["b2c"]})
    out = clean(orders, customers).collect()
    assert_frame_equal(out.select("order_id", "qty", "revenue"),
                       pl.DataFrame({"order_id": [1], "qty": [2], "revenue": [10.0]}),
                       check_dtype=False)
```

## 14. Performance

| Tip | Detail |
|---|---|
| Lazy + Parquet | `scan_parquet` lets Polars skip columns and row groups |
| Select early | project only needed columns; the optimizer does it for scans, not for `read_*` |
| Avoid `map_elements` | calls Python per row; use built-in expressions, `pl.when`, `.str`/`.dt`/`.list` |
| Avoid `iter_rows` / `to_dicts` loops | go through expressions; if unavoidable, `iter_rows(named=True)` |
| Categorical / Enum | `pl.Enum([...])` or `pl.Categorical` for low-cardinality strings; faster joins/group_by |
| Narrow dtypes | `Int32`, `Float32`, `Date` instead of `Int64`, `Float64`, `Datetime` where precision allows |
| Join on integers | cheaper than long strings; `semi`/`anti` joins instead of `is_in` over big lists |
| Sorted data | sort once on the key; `group_by_dynamic`, `join_asof`, rolling ops need it anyway |
| Streaming | `collect(engine="streaming")` or `sink_parquet` for results bigger than RAM |
| Parallelism | Polars uses all cores; limit with env `POLARS_MAX_THREADS` (set before import) |
| DuckDB | `SET threads`, `SET memory_limit`; one `.parquet` read per query, not per row |
| File layout | few large Parquet files beat thousands of small ones; sort by filter key |
| Import time | `lazy import polars as pl` (module level, 3.15) keeps CLI `--help` fast |

Measure, don't guess:

```python
import time
import polars as pl

lf = pl.scan_parquet("data/orders/*.parquet").group_by("sku").agg(pl.col("revenue").sum())
t0 = time.perf_counter()
df = lf.collect()
print(f"{time.perf_counter() - t0:.2f}s, {df.height} rows")

_, timings = lf.profile()      # per-node time in microseconds
print(timings)
```

Profiling Python-side overhead: `python -m profiling.sampling run pipeline.py` (Toolbox guide, profiling).

## 15. Cheat sheet

```text
# --- read / write
pl.read_csv(p, schema_overrides={...}, null_values=[...])   pl.scan_csv(p)
pl.read_parquet(p)      pl.scan_parquet("dir/**/*.parquet", hive_partitioning=True)
pl.read_ndjson(p)       pl.scan_ndjson(p)
df.write_parquet(p, compression="zstd", partition_by="day")
lf.sink_parquet(p)      lf.collect(engine="streaming")      lf.explain()

# --- transform
df.select(...)                    df.with_columns(x=expr)        df.filter(cond1, cond2)
df.group_by("k").agg(pl.len(), pl.col("v").sum())              df.sort("v", descending=True)
df.join(o, on="k", how="left|inner|full|semi|anti")            df.join_asof(o, on="ts", by="k")
pl.col("v").sum().over("k")       df.pivot(on=, index=, values=) df.unpivot(index=, on=)
pl.when(c).then(a).otherwise(b)   pl.col("s").str.to_datetime(fmt)
df.unique(subset=[...])           df.drop_nulls()                df.null_count()

# --- DuckDB
duckdb.sql("SELECT ... FROM 'x/*.parquet' ... GROUP BY ALL").pl()
duckdb.sql("SELECT * FROM polars_df_variable")
duckdb.connect("db.duckdb")       COPY (SELECT ...) TO 'out' (FORMAT parquet, PARTITION_BY (day))
```

Checklist:

- [ ] Explicit schema (`schema_overrides`) on every CSV/NDJSON ingest; dates parsed with a format
- [ ] Lazy scan and `explain()` checked for pushdown on big inputs
- [ ] Joins use `validate="m:1"` (or similar) to catch key duplication
- [ ] Parentheses around every comparison combined with `&` / `|`
- [ ] `pl.len()`, `group_by`, `unpivot`, `engine="streaming"`: current names, no deprecated aliases
- [ ] Nulls handled deliberately (`fill_null`, `drop_nulls`, `eq_missing`)
- [ ] Output is partitioned Parquet with zstd, not CSV
- [ ] Validation step fails the pipeline loudly (schema + row-count + business rules)
- [ ] Values passed to DuckDB SQL are bound parameters
- [ ] Reruns are idempotent (overwrite or dedupe, never blind append)
