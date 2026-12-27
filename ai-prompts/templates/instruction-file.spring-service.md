<!--
TEMPLATE: project instruction file. Copy to ./CLAUDE.md, or to ./AGENTS.md and put "@AGENTS.md" in CLAUDE.md.
Replace {{placeholders}}. Delete any line that isn't true for your repo. A wrong line does more harm than a missing one.
Budget: stay under ~150 lines. Every line should answer "what went wrong without this?".
Maintain it with CTX-02 (instruction-file distiller) in ../context-engineering.md.
-->

# {{service_name}}: Spring Boot {{boot_version}}, Java {{java_version}}, {{build_tool}}, PostgreSQL, Kafka

## Verify your work before saying "done"
- Fast loop: `{{fast_test_cmd e.g. mvn -q -pl <module> test -Dtest=<Class>}}`
- Full: `{{full_verify_cmd e.g. mvn -q verify}}` (unit + ArchUnit + format check + Testcontainers ITs)
- Format: `{{format_cmd e.g. mvn spotless:apply}}`. Don't hand-format; the formatter decides.
- ITs need Docker. If Docker isn't available here, say which ITs you couldn't run. Don't report them as passing.
- In your final summary, list what you ran and what you didn't.

## Map
- `api/`: REST controllers and DTOs (records). Entities never leave the service layer.
- `domain/`: plain Java, no Spring imports (ArchUnit enforces this).
- `infra/`: JPA repositories, Kafka producers and consumers, external clients.
- Migrations: `{{migration_path}}`. Use the `flyway-migration` skill.

## Conventions the code doesn't make obvious
- Money: `BigDecimal` plus a currency code. `double` rounding has caused reconciliation diffs.
- Time: `Instant` in UTC with an injected `Clock`, so tests can control time and reports join correctly across time zones.
- Transaction boundaries belong on application-service methods. That's our layering convention: one use case is one transaction. Controllers stay transaction-free. Repositories only carry what Spring Data needs (e.g. `@Transactional` with `@Modifying` queries).
- `@Transactional` has no effect on private methods or on calls from inside the same class (self-invocation), because the call bypasses the Spring proxy. Put it on a public method that's called from another bean.
- Kafka consumers must be idempotent. Dedupe on `{{idempotency_key}}`. Commit offsets after the DB write, because a rebalance can redeliver.
- Never send to Kafka or make HTTP calls inside a DB transaction that can roll back. Use the outbox (`{{outbox_table}}`).
- New endpoints get a `@WebMvcTest` slice test. Use `@SpringBootTest` only for end-to-end ITs, because it's slow.

## Ask first
- Adding a dependency. Each one adds upgrade and supply-chain cost.
- Changing a public API, event schema or metric name. Dashboards, alerts and consumers depend on them.
- Anything touching `application-prod.yml` or CI workflows.

## Don't
- Edit a migration that's already on main. Add a new one instead; applied migrations are checksummed.
- Weaken or delete a failing test to get green. Stop and explain the failure instead.

## When unsure
Ask, with at most 3 questions. If a question isn't blocking, state your assumption and continue.
