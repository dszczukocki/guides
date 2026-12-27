# Databases and data engineering

Almost every backend system keeps its value in a database. In 2026 a mid or senior developer must do more than write queries. You must read query plans, change a schema while users are online, choose between row and column storage, and know how search works inside. The four projects below use real tools (Postgres, Parquet, Apache Iceberg, DuckDB) on data sizes where mistakes become visible. Each project asks you to measure before and after every change.

Background guides in this repository:
[Python 3 Databases and SQL](../programming/python/Python%203%20Databases%20and%20SQL.md),
[Python 3 Data Processing](../programming/python/Python%203%20Data%20Processing.md).

All projects run on your own machine, with your own generated data. Do not use production data or real customer data.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [Postgres slow-query clinic](#1-postgres-slow-query-clinic) | M | ★★☆ | `EXPLAIN (ANALYZE, BUFFERS)`, index types, `pg_stat_statements`, MVCC bloat, autovacuum, N+1 queries |
| 2 | [Zero-downtime schema migrations under load](#2-zero-downtime-schema-migrations-under-load) | M | ★★☆ | expand/contract, lock queue, `lock_timeout`, `CREATE INDEX CONCURRENTLY`, `NOT VALID` constraints, batch backfill |
| 3 | [Laptop lakehouse with PyIceberg and DuckDB](#3-laptop-lakehouse-with-pyiceberg-and-duckdb) | M | ★★☆ | Parquet, partitioning, Iceberg snapshots, time travel, schema evolution, row vs column storage |
| 4 | [Mini search engine with BM25](#4-mini-search-engine-with-bm25) | M | ★★☆ | inverted index, tokenization, BM25, phrase queries, posting-list compression, snippets (optional) |

---

## 1. Postgres slow-query clinic

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** good SQL; one ORM (JPA/Hibernate, SQLAlchemy or similar); Postgres 18 or newer on your machine, in a container or from Homebrew. See [Python 3 Databases and SQL](../programming/python/Python%203%20Databases%20and%20SQL.md) for the Python side.

### Description
Build a "sick" application and then cure it. First you create a Postgres database with an e-commerce style schema: `customers`, `orders`, `order_items`, `products`, `events`. You fill it with more than 10 million rows of synthetic data. Then you write a small HTTP service with 6 to 8 endpoints. You plant a different performance problem in each endpoint. Examples: a missing index, a function on an indexed column, a `LIKE '%text%'` search, a sort on a large result, an N+1 pattern in the ORM, a table with heavy bloat after many updates.

Then you act as the doctor. You find each problem from evidence, not from guessing. You fix it. You prove the fix with numbers: the plan before and after, the buffer counts and the latency under a small load.

Every team with a Postgres database has these problems. A senior developer who can diagnose them in an hour is valuable in any backend team.

### Why this project is worth it
- You learn to read plans. `EXPLAIN (ANALYZE, BUFFERS)` shows the plan nodes, the real row counts, the time and the number of pages read. After this project you can say why the planner chose a sequential scan.
- You learn that each index type solves a different problem. B-tree, partial, covering (`INCLUDE`), GIN and BRIN indexes each have a cost in disk space and in write speed.
- You learn the MVCC model by seeing its side effect: dead tuples and table bloat. This is the "why" behind VACUUM, which many developers use but do not understand.
- You find N+1 queries from the database side (`pg_stat_statements` shows the same statement with a huge call count). This skill transfers directly to Java and Python ORM work.

### Suggested tech stack
- Postgres 18 or newer (a supported release). All features in this project exist in older versions too, but use a supported one.
- A data generator in Python or SQL (`generate_series`) — fast and repeatable. Use a fixed random seed.
- A small service in your best language (Java with Spring Boot and JPA is a good choice) — the N+1 problem is easiest to show with an ORM.
- `pg_stat_statements` extension — shows total time, calls and mean time per normalized statement. It needs `shared_preload_libraries = 'pg_stat_statements'` and a server restart.
- `pgbench` or `k6` — a small, repeatable load for before/after numbers.
- `auto_explain` (optional) — logs plans of slow statements from the running service.
- `pageinspect` or `pgstattuple` extensions (optional) — look at bloat directly.

### Expected outcomes
- A repository with the schema, the generator, the service and a `PROBLEMS.md` file. For each endpoint it contains the symptom, the evidence (plan and statistics), the cause, the fix and the measured result.
- A table of before/after latency (p50 and p95) for each endpoint.
- At the end you can explain: why the planner ignores an index; the difference between an Index Scan, an Index Only Scan and a Bitmap Heap Scan; what a dead tuple is; what autovacuum does and when it falls behind; why `SELECT *` can prevent an index-only scan.

### Plan of actions
1. **[Mandatory]** Start Postgres. Create the schema with primary keys and foreign keys, but with only the indexes that the primary keys need. Load more than 10 million rows into `orders` and `order_items` with a fixed seed. Run `VACUUM (ANALYZE)` — done when `SELECT count(*)` shows the target row counts and `pg_stats` has data for each column. Tip: plain `ANALYZE` does not set the visibility map. Without it, the covering-index test in step 5 shows an Index Only Scan with many `Heap Fetches`. Check `Heap Fetches` in the plan.
2. **[Mandatory]** Enable `pg_stat_statements`. Write the service with at least 6 endpoints and plant one problem in each. Keep a private list of the planted problems and do not look at it during step 4 — done when every endpoint works and at least 3 are slower than 500 ms.
3. **[Mandatory]** Run a mixed load for 2 minutes. Reset the statistics first with `pg_stat_statements_reset()`. Sort the statements by total time — done when you have a ranked list of the worst statements.
4. **[Mandatory]** Diagnose each slow statement with `EXPLAIN (ANALYZE, BUFFERS)`. Write down the plan node that costs the most and the cause — done when each cause is written in one sentence, with a plan line as evidence.
5. **[Mandatory]** Fix the problems. Use at least four different tools: a B-tree index with the right column order, a partial index, a covering index with `INCLUDE`, and a rewrite of the query (for example, remove the function from the indexed column). Run `ANALYZE` after each change — done when each fixed plan changes as you predicted. Write the prediction before you run the plan.
6. **[Mandatory]** Find and fix the N+1 problem. Show it in `pg_stat_statements` as one statement with a very high `calls` value. Fix it with a join fetch or a batch query — done when the endpoint sends a constant number of statements for any page size.
7. **[Mandatory]** Create bloat. Update every row of one big table several times, with autovacuum switched off for that table (`ALTER TABLE ... SET (autovacuum_enabled = false)`). Measure the table size (`pg_total_relation_size`), `n_dead_tup` and the scan time (pages read in `BUFFERS`) at three points: after the updates, after plain `VACUUM`, and after `VACUUM FULL` — done when you can show that plain `VACUUM` removes the dead tuples but keeps the file size (the free space shows in `pgstattuple`), and that `VACUUM FULL` makes the file smaller but takes an `ACCESS EXCLUSIVE` lock.
8. **[Mandatory]** Fill the before/after table and write `PROBLEMS.md` — done when another developer can repeat one fix from your notes.
9. **[Optional]** Add a GIN index for a `jsonb` filter or a full-text search column. Add a BRIN index on an insert-ordered timestamp column. Compare size and speed with a B-tree — done when you have a table with the three index sizes.
10. **[Optional]** Tune autovacuum for one hot table (`autovacuum_vacuum_scale_factor`, cost limits). Watch `n_dead_tup` during a write load — done when dead tuples stay below a limit that you set.

### Pitfalls and tips
- The planner uses statistics, not the real data. After a bulk load or a big change, run `ANALYZE`. Wrong row estimates are the most common root cause of a bad plan. Compare "rows=" (estimate) with "actual rows" in each plan node.
- A small table or a small result often uses a sequential scan, and this is correct. Do not "fix" it. To test the planner, use a large table, and use `SET enable_seqscan = off` only as an experiment in a session. Never keep it as a fix.
- `EXPLAIN ANALYZE` runs the statement for real. For `UPDATE` and `DELETE` use `BEGIN; EXPLAIN (ANALYZE, BUFFERS) ...; ROLLBACK;`.
- From Postgres 18, `EXPLAIN ANALYZE` includes `BUFFERS` by default. Writing `(ANALYZE, BUFFERS)` is still correct and makes your notes clear on any version.
- Run each query twice. The first run may read from disk and the second from the cache. `BUFFERS` shows `shared hit` (cache) and `read` (disk). Compare the buffer counts, not only the time.
- An index costs space and slows every write. Check `pg_stat_user_indexes` (`idx_scan`) and drop an index that no query uses.
- Plain `VACUUM` makes space reusable for new rows. It does not return the space to the operating system, except for empty pages at the end of the file. Only `VACUUM FULL` or `pg_repack` makes the file smaller, and `VACUUM FULL` blocks all access to the table while it runs.
- A long-running transaction stops VACUUM from removing dead tuples. Remember this when you test bloat: close all open transactions.

### Stretch goals
- Partition the `events` table by month. Show partition pruning in the plan.
- Add a streaming read replica. Show which of your queries can run on the replica, and watch the replication lag during the bloat test.

---

## 2. Zero-downtime schema migrations under load

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Postgres basics; the database from project 1 (reuse it, to save time) or any table with a few million rows; a load tool (`k6`, `pgbench` or a small script).

### Description
Run a steady load against a Postgres table. While the load runs, apply a set of risky schema changes without a single failed request. The changes are: add a column with a default value, add a `NOT NULL` constraint, create an index, add a foreign key, rename a column, and change a column type. For each change you first apply the naive command and see the damage. Then you apply the safe procedure.

This is a daily problem. A naive `ALTER TABLE` can take an `ACCESS EXCLUSIVE` lock. All other queries then wait behind it, and the application stops. The tools `pg-osc` and `pgroll` exist because of this, and `squawk` checks migrations for it. Flyway and Liquibase run versioned migrations; they do not make a migration safe by themselves.

### Why this project is worth it
- You learn the Postgres lock queue. One waiting `ALTER TABLE` blocks all later queries on the table, even simple `SELECT` statements. This is the main surprise for most developers.
- You learn the expand/contract pattern. Every incompatible change becomes several compatible deploy steps. This is how teams deploy a schema change with rolling application updates.
- You get a proof method: a load generator that counts errors and latency spikes during the change. "Zero downtime" becomes a measured claim.

### Suggested tech stack
- Postgres 18 or newer — see which operations rewrite the table in the release notes of your version.
- `k6` or a small Python/Go/Java load script — it runs reads and writes in a loop and counts errors and p99 latency.
- `psql` and plain SQL migration files — you see each lock and each statement.
- `pg_locks` and `pg_stat_activity` views — show who waits for whom.
- Flyway or Liquibase (optional) — shows how a migration tool runs statements in a transaction.
- `squawk` (optional) — a linter for risky migrations. Check its rules after you finish the manual work.

### Expected outcomes
- A set of migration scripts, each in a "naive" and a "safe" version, and a report with the error count and the p99 latency during each run.
- A short runbook: "Checklist for a safe migration" for your team.
- At the end you can explain: why `lock_timeout` is needed; why `CREATE INDEX CONCURRENTLY` cannot run in a transaction and what an invalid index is; how a `NOT VALID` constraint and `VALIDATE CONSTRAINT` avoid a long lock; why a backfill runs in batches; why a column rename needs expand/contract.

### Plan of actions
1. **[Mandatory]** Create a table with at least 5 million rows. Write the load generator: 80% reads and 20% writes, with a constant rate. It counts failed requests and records p99 latency every second — done when the load runs for 5 minutes with zero errors and a stable p99.
2. **[Mandatory]** Cause the lock queue on purpose. In one session, open a transaction that reads the table and does not finish. In another session, run `ALTER TABLE ... ADD COLUMN`. Watch the load stop — done when you see the waiting `ALTER` and the blocked queries in `pg_stat_activity`.
3. **[Mandatory]** Add the guard. Set `lock_timeout` (for example 2 s) before every DDL statement. Write a retry loop around the migration — done when the same experiment makes the `ALTER` fail fast and the load continues.
4. **[Mandatory]** Add a column with a default, then add a `NOT NULL` column in three steps: add the nullable column, backfill in batches of 5 000 to 10 000 rows with a short pause, then enforce the rule. Use `ADD CONSTRAINT ... CHECK (col IS NOT NULL) NOT VALID`, then `VALIDATE CONSTRAINT`, then `SET NOT NULL` — done when the load shows no error and `SET NOT NULL` does not scan the table again (check the lock time). Postgres 18 can also add a `NOT NULL` constraint as `NOT VALID` directly, then `VALIDATE CONSTRAINT`. The `CHECK` route above works on older versions too, so keep it as the main method. After `SET NOT NULL`, drop the helper `CHECK` constraint, because it is now redundant.
5. **[Mandatory]** Create an index with `CREATE INDEX CONCURRENTLY`. Compare it with a plain `CREATE INDEX` under load. Make one concurrent build fail (for example, with a unique violation) and find the invalid index in `pg_index` (`indisvalid`) — done when you can drop the invalid index and build it again.
6. **[Mandatory]** Add a foreign key with `NOT VALID`, then `VALIDATE CONSTRAINT` — done when the load shows no error.
7. **[Mandatory]** Rename a column with expand/contract: add the new column, write to both columns (a trigger or application code), backfill, switch the reads, stop the old writes, drop the old column. The load generator is the "application" here. Keep two versions of it (one uses the old column name, one uses the new name). Run the old version until the switch step, then the new version — done when no request fails in any step.
8. **[Mandatory]** Write the report and the checklist — done when each risky command has a safe alternative in the checklist.
9. **[Optional]** Change a column type from `integer` to `bigint` with the same expand/contract pattern. Compare with the direct `ALTER COLUMN TYPE`, which rewrites the table — done when you can show the lock time of both ways.
10. **[Optional]** Run `squawk` on your naive scripts — done when it flags the problems that you found by hand.

### Pitfalls and tips
- The lock queue is the real danger, not the duration of the statement. A statement that needs only a short lock can still stop the application if it waits behind a long transaction. So always set `lock_timeout`, and retry.
- `CREATE INDEX CONCURRENTLY` can fail and leave an invalid index. It takes more time and two table scans. Always check `indisvalid` after it.
- `VALIDATE CONSTRAINT` takes a weaker lock than the first `ADD CONSTRAINT`, so the table stays readable and writable. The `NOT VALID` part makes the constraint apply to new rows at once.
- Adding a column with a constant default is fast in current Postgres versions, but a volatile default (for example `random()`) can rewrite the table. Test your case with the load running.
- A big single `UPDATE` for the backfill holds locks, creates many dead tuples and makes replication lag. Use small batches and watch the lag.
- Run the migrations in a database that has the same size as production. A test on 100 rows proves nothing.

### Stretch goals
- Write the migration runner as a small tool that sets `lock_timeout`, retries, and stops when replication lag is high.
- Test the same changes with `pgroll` and compare the model with your manual work.

---

## 3. Laptop lakehouse with PyIceberg and DuckDB

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** SQL and Python; the Postgres database from project 1 (or any table with a few million rows); read [Python 3 Data Processing](../programming/python/Python%203%20Data%20Processing.md). This project uses Python 3.15. The binary packages of `pyarrow`, `duckdb` and `pyiceberg` can be late for a new Python release. If `uv` cannot install them, use the newest Python version that they support, and note it in your report.

### Description
Build a small data lakehouse on one laptop. You take event data from a Postgres table (an OLTP source) and export it to partitioned Parquet files. Then you create an Apache Iceberg table over the data with PyIceberg. The catalogue is a local SQLite file (PyIceberg `SqlCatalog`), and the files are in a local folder. You query the table with DuckDB. You append new data, change the schema, and read old snapshots (time travel).

Finally you run the same analytic queries on Postgres and on DuckDB and compare them. The goal is to see for yourself why column storage wins for analytics.

This pattern is used in industry: the table format (Iceberg, Delta Lake, Hudi) sits on cheap object storage, and many engines (Spark, Trino, DuckDB, Snowflake) read the same table. Your laptop version uses the same ideas at a small scale.

### Why this project is worth it
- You learn what a table format adds to Parquet files: a metadata layer with snapshots, a schema with column IDs, partition specs and atomic commits.
- You learn the practical effects: time travel, safe schema evolution and partition pruning.
- You learn row versus column storage with a measurement, not a slogan. You see compression, column pruning and row-group statistics.
- You meet a modern data stack on a scale you can inspect. Every file and every metadata JSON is on your disk.

### Suggested tech stack
- Python 3.15 and `uv` — project and dependency management.
- PyIceberg with the SQL catalogue extra (`pyiceberg[sql-sqlite,pyarrow]`) — creates and reads Iceberg tables. Check the current docs for the extra names.
- PyArrow — Arrow tables, Parquet reading and writing.
- DuckDB — fast analytic SQL on Parquet and Arrow data. It can read Iceberg through its `iceberg` extension (from a metadata JSON path, not from the SQLite catalogue), or you pass the PyIceberg scan to DuckDB as an Arrow table. The extension download needs Internet access. Use the Arrow route if the download fails.
- `psycopg` — read from Postgres. Use a server-side cursor or `COPY` for large exports.
- Postgres — the source and the baseline for the benchmark.
- `hyperfine` or `time.perf_counter_ns` — timing.

### Expected outcomes
- A pipeline script that exports Postgres data to Parquet files with Hive-style partitions (for example `event_date=2026-03-01/`), then loads them into an Iceberg table.
- Iceberg operations that you can run and explain: append, list snapshots, read an older snapshot, add a column, and show a plan that scans only some partitions.
- A benchmark table for 4 or 5 analytic queries on Postgres and on DuckDB (cold and warm), with the data sizes (Postgres table, Parquet, Iceberg).
- At the end you can explain: the Parquet layout (row groups, column chunks, pages, statistics); what an Iceberg snapshot, manifest list and manifest are; why a schema change in Iceberg does not rewrite data files; what a catalogue does; why this is not a replacement for Postgres in OLTP work.

### Plan of actions
1. **[Mandatory]** Prepare the source: a table `events` with at least 20 million rows (`event_time`, `user_id`, `event_type`, `country`, `amount`, a JSON payload). Spread the events over 60 days, so that one day has about 330 000 rows. Use the generator from project 1 or write a new one — done when you can run an aggregate query on Postgres and record its time.
2. **[Mandatory]** Export the table to Parquet in chunks, partitioned by day. Use zstd compression. Do not load the whole table in memory. The next steps write the data a second time into Iceberg. This is on purpose: you compare raw Parquet with Iceberg — done when the peak memory stays below a limit that you set, and the folder structure shows one folder per day.
3. **[Mandatory]** Inspect one Parquet file with PyArrow (`ParquetFile.metadata`). Write down the row group count, the encodings and the min/max statistics of one column — done when you can say how a reader can skip a row group.
4. **[Mandatory]** Create a local SQLite-based `SqlCatalog` and an Iceberg table with the schema and a partition spec (a day transform on `event_time`). Append the data with PyIceberg in batches (for example one day per append), so that the 20 million rows are never all in memory. Writes to a table with a day-transform partition need a recent PyIceberg, because older versions wrote only identity partitions; check your version. `add_files` can register existing Parquet files without a rewrite, but it has limits (for example, the files must match the table schema and partition layout), so use it only as an alternative — done when `table.scan().to_arrow()` returns the expected row count.
5. **[Mandatory]** Query the table with DuckDB. The DuckDB `iceberg` extension cannot read a PyIceberg `SqlCatalog` (the SQLite file). It reads a table through the path of its metadata JSON file (`iceberg_scan('.../metadata/xxx.metadata.json')`; get the path from `table.metadata_location`) or through a REST catalogue. Use a filter on the partition column and show that the scan reads only some data files (main check: count the files from `table.scan(...).plan_files()` or the DuckDB `iceberg_metadata()` function; extra check: the DuckDB `EXPLAIN ANALYZE`, which may not show the data-file count clearly) — done when the file count for a one-day query is much lower than the total.
6. **[Mandatory]** Do time travel. Append a second batch, list `table.snapshots()`, then read the table at the first snapshot (`snapshot_id` in `scan`) — done when the old read returns the old row count and the new read returns the new count.
7. **[Mandatory]** Evolve the schema: add a column with `table.update_schema()`. Read old data and see `null` in the new column. Rename a column and check that old files still work — done when you can explain which files changed (none of the data files).
8. **[Mandatory]** Run the benchmark. For 4 or 5 analytic queries (group by, top N, a filtered scan, a distinct count), measure Postgres, DuckDB over Parquet and DuckDB over the Iceberg table. Use 1 warm-up run and at least 5 measured runs. Record the hardware — done when the table has medians and sizes, and you can explain the largest difference.
9. **[Optional]** Make small appends many times, so that many small files exist. Compare the query time before and after a compaction (rewrite into larger files). PyIceberg write and maintenance features change by version, so check what your version supports — done when you can show the small-file problem with numbers.
10. **[Optional]** Switch to a REST catalogue (a local open source REST catalogue server) and read the same table with DuckDB — done when two different clients read the same table.

### Pitfalls and tips
- Verify the tool facts in the docs of your versions. PyIceberg, the DuckDB `iceberg` extension and Iceberg features (writes, deletes, partition evolution) grow quickly. Do not copy old blog posts without a check.
- A benchmark of row versus column storage is easy to make unfair. Give Postgres its fair chance: indexes that help, `ANALYZE`, enough `shared_buffers`, and parallel query on. Report what you changed.
- Many small files hurt both the write and the read side. Write chunks of at least 100 MB or a few hundred thousand rows each. The exact size is a result of your experiment.
- A catalogue in a SQLite file is for learning. It has no concurrent writers at scale and no access control. Production uses a catalogue service.
- Time travel is not a backup. Snapshots exist until someone expires them, and old data files can be deleted by maintenance.
- Do not use partition columns with very high cardinality (for example `user_id` as an identity partition). You will create millions of tiny files.

### Stretch goals
- Add a `DELETE` or an `UPDATE` through Iceberg and read the result. Explain copy-on-write versus merge-on-read.
- Build a small incremental job that reads only the new rows from Postgres (by an `id` or time watermark) and appends them to the table.

---

## 4. Mini search engine with BM25

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** finish one small Go project in [Go](go.md) first (or the Rust equivalent), so that you have already written one complete program; basic data structures (hash maps, sorting, binary files); Postgres for the final comparison.

### Description
Build a search engine from scratch for a few hundred thousand to a few million short texts. The data is English Wikipedia articles. You take the first paragraph of each article as its abstract. The engine builds an inverted index, tokenizes text, ranks results with BM25, answers phrase queries with word positions, and can optionally show result snippets with the matched words. You then compress the posting lists and measure the gain. At the end you compare results and speed with Postgres full-text search on the same data.

This is the core of Lucene, Elasticsearch, OpenSearch, Tantivy and Meilisearch. Almost every backend developer uses search, but few know what happens inside it.

### Why this project is worth it
- You learn the data structure behind all search engines: the inverted index with posting lists.
- You learn what relevance means in a formula. BM25 combines term frequency, inverse document frequency and document length. After this project you can explain why one document ranks above another.
- You learn an engineering trade-off with numbers: index size versus speed, compression versus decode cost.
- It is a base for later work: a later RAG project (retrieval over engineering docs, in the AI engineering topic) uses the same ideas (keyword search plus vector search).

### Suggested tech stack
- Go or Rust — fast enough for millions of documents, and good tools for tests and benchmarks (`testing` with `go test -bench`, or `criterion` for Rust).
- The Hugging Face dataset `wikimedia/wikipedia` (English Parquet files, one article per row) — real text, free licence (CC BY-SA). Take the first paragraph of the article text as the abstract. Another source is the Wikipedia CirrusSearch dumps (JSON lines) from dumps.wikimedia.org. The old abstracts dump (`enwiki-latest-abstract.xml.gz`) may no longer exist, so use it only if it is still there. Check the file names and the format on the sites. Use a sample of 200 000 to 1 million abstracts if memory is limited.
- A simple tokenizer written by you — lower case, split on non-letter and non-digit characters, a small stop-word list. Add a stemmer (for example Porter) as an option.
- A binary index file format written by you — one file for the dictionary and one for the postings. Use varint and delta encoding for the compression step.
- Postgres full-text search (`tsvector`, `to_tsquery`, GIN index) — the comparison baseline.
- A small HTTP or command-line interface — `search "quick brown fox"` prints the top 10 results.

### Expected outcomes
- A search tool with these commands: `index <input file>` and `search <query>`. The query syntax has plain words and quoted phrases (`"new york" city`).
- A test set of 20 to 30 queries with the ranked results that you checked by hand, and unit tests for the tokenizer and the BM25 scores (check at least one score by hand).
- A benchmark: indexing time, index size (before and after compression), query latency (median and p99) on about 200 queries.
- A comparison with Postgres full-text search: latency, index size and a short discussion of the differences in the ranking.
- At the end you can explain: what an inverted index is; the BM25 formula and the meaning of `k1` and `b`; how positions give phrase queries; why delta encoding makes numbers small; why a posting-list intersection is fast with sorted lists.

### Plan of actions
1. **[Mandatory]** Download one or a few files of the dataset and write the reader. A Go Parquet library (for example the Apache Arrow Go module) adds friction. An easier first step: convert the abstracts to JSON lines with DuckDB or a short Python script, and read only the JSON lines in your engine. Read the file as a stream, one batch or one line at a time, because the data is large. Extract the title, the URL or id, and the first paragraph of each article — done when you print the count of documents and the first 3 documents.
2. **[Mandatory]** Write the tokenizer and test it with edge cases: punctuation, apostrophes, digits, Unicode letters, empty text — done when the unit tests pass.
3. **[Mandatory]** Build an in-memory inverted index: for each term, a sorted list of (document id, term frequency). Store the document lengths. Answer a query with several words using a union (OR) and an intersection (AND) of the lists — done when a known query returns the expected documents.
4. **[Mandatory]** Add BM25 ranking: `score = sum over terms of IDF(t) * tf * (k1 + 1) / (tf + k1 * (1 - b + b * len / avglen))`, with `k1 = 1.2` and `b = 0.75` as starting values. Use a heap to keep the top 10 — done when a hand-calculated score for a tiny corpus matches your code.
5. **[Mandatory]** Store the word positions in the postings. Implement phrase queries: find documents that contain all words, then check that the positions are consecutive — done when `"new york"` does not return a document that has only "york new".
6. **[Optional]** Write the snippet generator: find the best window of about 30 words with the most query terms, and mark the matches — done when each result prints a readable snippet.
7. **[Mandatory]** Write the index to disk, and read it back. A plain buffered read is enough; a memory-mapped file is optional. Compress the posting lists with delta encoding and varint. Measure the size before and after — done when the size drops and the search results are identical.
8. **[Mandatory]** Load the same abstracts in Postgres with a `tsvector` column and a GIN index. Run the same 200 queries. Compare latency and index size. Look at the top 10 for 10 queries and describe the differences — done when the comparison table and the notes exist. Note that `ts_rank` is not BM25.
9. **[Optional]** Add skip pointers or block-max information, so that AND queries skip parts of long lists — done when the benchmark shows a gain for queries with one rare word and one common word.
10. **[Optional]** Add a stemmer and a field boost (the title counts more than the abstract). Measure the effect on your 20 to 30 test queries — done when you can show queries that improve and queries that get worse.

### Pitfalls and tips
- Do the simplest in-memory version first, and make it correct. Then add the disk format and the compression. If you start with the disk format, you will debug two things at once.
- Use the same tokenizer for indexing and for queries. A difference here is the most common reason for "missing" results.
- Compute IDF and the average document length from the whole corpus, not from the part that matches the query. Check the sign of IDF for very common words. The classic formula can give negative values, and a common fix adds 1 inside the logarithm.
- For phrase queries, store the positions of each document next to its doc id in the posting list, in increasing order, and delta-encode them per document (restart from zero for each document).
- BM25 gives you a ranking, not a truth. To judge quality, you need your own judged queries. Without them, "better" is only an opinion.
- Respect the CC BY-SA licence of the data in your report, and do not publish the data files.

### Stretch goals
- Add fuzzy matching for typos (edit distance 1 with a trie or n-grams) and compare the cost.
- Add a segment design: write small immutable segments, then merge them, like Lucene. Compare with the storage-engine ideas in the Rust catalogue (see the storage-engine project in [Rust](rust.md#3-storage-engine-kv-store-with-wal-and-crash-recovery)).
