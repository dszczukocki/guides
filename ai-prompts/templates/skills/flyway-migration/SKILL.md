---
name: flyway-migration
description: Create a new Flyway SQL migration for this repo's PostgreSQL schema. It picks the next version number, names the file, and applies the safety rules (expand/contract, concurrent indexes, no destructive change in one step). Use when the user asks to add, alter or drop a table, column, index or constraint, to "change the schema", or to "write a migration". Not for editing an already-applied migration, for seeding test data, or for JPA entity changes that need no schema change.
allowed-tools: Read, Grep, Glob, Bash(ls *)
---
<!-- TEMPLATE. Copy to .claude/skills/flyway-migration/. Frontmatter fields docs-checked 2026-12 (https://code.claude.com/docs/en/skills). `allowed-tools` takes permission-rule syntax; the exact pattern form `Bash(ls *)` vs `Bash(ls:*)` is equivalent per the permissions docs.
Write is left out on purpose: a bare `Write` here would pre-approve writes to any path, so file writes still prompt. To pre-approve only migrations, add a path-scoped rule such as `Write({{migration_path}}/**)` [verify the rule form for your version].
Optional: add scripts/next_version.sh to compute the version deterministically. The model then runs the script instead of guessing.
The description follows a set order: what the skill does, then "Use when" with the user's own phrasings, then "Not for" with near-misses. -->

# Flyway migration

1. **Next version.** List `{{migration_path}}` and take the highest `V<n>__*.sql`, then add 1. If `scripts/next_version.sh` exists, run it instead. Never guess the number. Duplicate versions fail at startup.
2. **File name:** `{{migration_path}}/V<n>__<snake_case_intent>.sql`, for example `V42__add_order_status_index.sql`.
3. **Safety rules.** Read [references/safety-rules.md](references/safety-rules.md) if the change:
   - drops, renames, or changes the type of a column;
   - adds a NOT NULL column, or enforces NOT NULL on an existing column;
   - adds an index to a large table ({{large_table_threshold e.g. >1M rows}});
   - touches a table on the hot write path.
4. **Entity.** Update the JPA entity in the same change, so that `spring.jpa.hibernate.ddl-auto=validate` stays green.
5. **Verify:** `{{migration_it_cmd e.g. mvn -q -pl infra test -Dtest=FlywayMigrationIT}}`. This needs Docker. If Docker isn't available, say so. Don't report it as passing.

Output:
- the migration path and SQL;
- which expand/contract step it is, if any, and what the follow-up migration must do;
- what you could not verify.

Done when the migration file exists with the next free version, the entity matches it, and the migration IT passed (or you said why it could not run).
