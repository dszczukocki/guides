# Migration safety rules (PostgreSQL)

The skill loads this only when a risky change is involved. Every rule says why it exists, so edge cases can be reasoned from it.

| Change | Safe approach | Why |
|---|---|---|
| Rename column | Expand/contract: add the new column, dual-write in code, backfill, switch reads, drop the old column in a later release | The old app version is still running during a rolling deploy, so an in-place rename breaks it |
| Drop column | First release: stop reading and writing it in code. Later release: drop it | Same rolling-deploy reason. Also, Hibernate `validate` fails if the entity still maps the column |
| Change column type | New column + backfill + switch, or confirm the cast is binary-compatible | `ALTER TYPE` usually rewrites the table under an ACCESS EXCLUSIVE lock |
| Add NOT NULL column | PG 11+: `ADD COLUMN ... NOT NULL DEFAULT <constant>` is metadata-only, so it's fast. Otherwise add the column as nullable, backfill in batches, then enforce NOT NULL | **Before PG 11, any default rewrote the whole table.** On every version, a *volatile* default (`now()`, `gen_random_uuid()`) still rewrites it |
| Enforce NOT NULL on an existing column | PG 12+: `ADD CONSTRAINT c CHECK (col IS NOT NULL) NOT VALID` → `VALIDATE CONSTRAINT c` → `SET NOT NULL` (skips the scan because the validated CHECK proves it) → drop the CHECK. Before PG 12: a plain `SET NOT NULL` in a low-traffic window | `SET NOT NULL` takes an ACCESS EXCLUSIVE lock and scans the whole table. Only PG 12+ can use a validated CHECK to skip that scan |
| Add index on a large table | `CREATE INDEX CONCURRENTLY` in its **own** migration, marked non-transactional | `CONCURRENTLY` can't run inside a transaction, and a plain `CREATE INDEX` blocks writes for the whole build. If it fails, it leaves an INVALID index: `DROP INDEX CONCURRENTLY` it before retrying |
| Add foreign key | `ADD CONSTRAINT ... NOT VALID`, then `VALIDATE CONSTRAINT` in a separate step | Validation takes a lighter lock when it's split out |
| Any DDL on a hot table | `SET lock_timeout = '5s'` at the top | Waiting for a lock queues every later query behind yours, so failing fast beats a stall |

Flyway specifics [verify for your version]:
- Use per-script config or `-- flyway:executeInTransaction=false` for `CONCURRENTLY`.
- Never edit an applied script. Its checksum is validated on startup.
