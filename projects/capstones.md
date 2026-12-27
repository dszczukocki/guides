# System design capstones

A backend developer in 2026/2027 is paid for system design. Money must not vanish. Traffic spikes must not break the database. Partner servers fail in strange ways, and your system must survive this. These three capstones combine many smaller topics (databases, concurrency, caching, retries, security, observability) into one working system each. Every capstone has one rule: you do not only build the system, you also try to break it, measure it and write down what you learn.

Do the smaller prerequisite projects first if a topic is new to you. Each capstone links to them.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [Double-entry ledger service](#1-double-entry-ledger-service) | M | ★★☆ | Money modelling, invariants, idempotency, isolation levels, race tests, reconciliation |
| 2 | [Flash-sale ticketing under load](#2-flash-sale-ticketing-under-load) | L | ★★★ | Oversell prevention, reservation holds, cache stampede, backpressure, load testing, postmortem |
| 3 | [Multi-tenant webhook delivery platform](#3-multi-tenant-webhook-delivery-platform) | L | ★★★ | HMAC signing, retries with jitter, fairness, circuit breaking, DLQ and replay, SSRF defence |

---

## 1. Double-entry ledger service

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Java 25, SQL, JDBC or Spring. Helpful: [Postgres slow-query clinic](databases-data.md#1-postgres-slow-query-clinic), [REST API enterprise pitfalls](../rest-api-enterprise-pitfalls.md) (idempotency).

### Description
You build a small HTTP service that records money movements in a double-entry ledger. Every business event (a transfer, a fee, a refund) becomes one **journal entry**. Each entry has two or more **postings**. A posting adds or removes an amount on one **account**. The sum of all postings in an entry must be zero for each currency. Money never appears or disappears. It only moves.

This is the core of every payment system, wallet, marketplace and bank. Real examples: Stripe's and Square's internal ledgers, Modern Treasury's Ledgers API, Formance, TigerBeetle (a database built only for this problem), and Square's Books (described in their engineering blog). Accountants have used the same model for centuries because it makes errors visible.

### Why this project is worth it
- You learn the difference between "update a balance column" (fragile) and "append immutable facts, derive the balance" (auditable). Interviewers for payment and fintech roles ask about this.
- You see isolation levels fail in practice. Many developers know the names READ COMMITTED, REPEATABLE READ and SERIALIZABLE. Few have seen a **write skew** or a lost update in their own test output.
- You practise the three defences that every money API needs: database constraints, idempotency keys and consistent lock order.
- The skills transfer to any system with counters or inventory (stock, quotas, credits).

### Suggested tech stack
- Java 25 with virtual threads — you use them to create many concurrent writers in the race test.
- Spring Boot (or Javalin) with plain JDBC or `JdbcClient` — you must see the SQL. Avoid hiding transactions behind an ORM in this project.
- PostgreSQL (recent version) — strong constraints, constraint triggers, `SERIALIZABLE` implemented as SSI.
- Flyway — versioned schema migrations, including the constraint trigger.
- Testcontainers + JUnit Jupiter (JUnit 5 or 6) — tests run against a real Postgres, not H2. H2 behaves differently under concurrency.
- jqwik (optional) — property-based tests for the "sum = 0" invariant.
- TLA+ with the TLC model checker (optional) — a small formal model of a transfer.

### Expected outcomes
- A service with `POST /transfers`, `GET /accounts/{id}/balance`, `GET /accounts/{id}/postings` and a reconciliation command.
- A schema where an unbalanced journal entry cannot be committed, even if the application code has a bug.
- A test suite that runs 50 or more concurrent transfers across 10 accounts and proves: total balance stays 0, no customer account goes negative, no duplicate entry exists after retries.
- A short written comparison of `READ COMMITTED`, `REPEATABLE READ` and `SERIALIZABLE` for your overdraft check, with a failing test for each unsafe case.
- At the end you can explain: why money is stored as integer minor units, why a ledger is append-only, what an idempotency key protects against, what a write skew is, why consistent lock order prevents deadlock, and what reconciliation finds.

### Plan of actions
1. **[Mandatory]** Design the schema: `accounts` (id, currency, type, `allow_negative` flag), `journal_entries` (id, idempotency_key, request_hash, created_at, description), `postings` (id, entry_id, account_id, amount `BIGINT`, currency). Store amounts as integer minor units (cents). — Done when the migration runs and a diagram of the tables is in your README.
2. **[Mandatory]** Enforce the invariant in the database. Add a `DEFERRABLE INITIALLY DEFERRED` constraint trigger on `postings` that checks `SUM(amount) = 0` per entry and currency at commit time. Add a `CHECK` that a posting amount is not zero. — Done when a plain SQL `INSERT` of unbalanced postings fails at `COMMIT`.
3. **[Mandatory]** Make the ledger append-only. Revoke `UPDATE` and `DELETE` on `journal_entries` and `postings` from the application role. Fix mistakes with a new reversing entry, not an edit. Store the idempotent response in a place that the application role can still write: for example a separate `idempotency_keys` table, or a column that you write once in the same `INSERT` on `journal_entries`. Do not plan to `UPDATE` `journal_entries` after commit. — Done when an `UPDATE` from the application role fails with a permission error.
4. **[Mandatory]** Implement `POST /transfers` with an `Idempotency-Key` header. Store a hash of the request body next to the key. Same key and same body: return the stored result. Same key and different body: return `422`. Use a `UNIQUE` constraint on the key. Insert the key with `INSERT ... ON CONFLICT (idempotency_key) DO NOTHING RETURNING id`. If no row comes back, the key already exists: read the stored request hash and response, then compare the hashes. (Alternatives: a savepoint, or a rollback and a read in a new transaction.) — Done when 20 parallel calls with one key create exactly one entry and all 20 get the same response.
5. **[Mandatory]** Implement the balance. Keep a `balance` column on `accounts` that you update in the same transaction as the postings. Lock rows with `SELECT ... FOR UPDATE` in ascending account id order. Reject a transfer that would make a non-negative account negative. — Done when a transfer that overdraws returns an error and writes nothing.
6. **[Mandatory]** Write the race test. Start 50 virtual threads that move random amounts among 10 accounts, with some deliberate duplicate keys. At the end assert: sum of all balances is 0; no account is below its limit; each `balance` equals the sum of its postings. Run it 20 times. — Done when the test passes 20 times in a row.
7. **[Mandatory]** Break it on purpose. Make a variant that does not update the `balance` column and does not use `FOR UPDATE`. Compute the overdraft check from `SELECT SUM(amount) FROM postings WHERE account_id = ?` and insert only postings. (With a `balance` column `UPDATE`, `REPEATABLE READ` detects the conflict as a lost update, so the write skew is not visible.) Run the race test at `READ COMMITTED` and at `REPEATABLE READ`. Record which invariants fail and which transactions get SQLSTATE `40001`. Then switch to `SERIALIZABLE`, catch SQLSTATE `40001`, and retry the transaction. — Done when you have a table "isolation level × approach × result" from real runs.
8. **[Mandatory]** Write a reconciliation command. It recomputes every balance from postings and compares it with the `balance` column. It also compares the ledger with an "external bank statement" CSV that you generate and then corrupt by hand. — Done when the command lists exactly the corrupted rows.
9. **[Optional]** Add multi-currency entries: one entry may contain several currencies, and the sum is zero per currency. Add a "FX clearing" account per currency to balance conversions. — Done when a USD-to-EUR conversion balances in both currencies.
10. **[Optional]** Write a small TLA+ model of two concurrent transfers with and without row locks. Let TLC find the overdraft interleaving. — Done when TLC prints a counter-example for the unlocked version and passes for the locked one.

### Pitfalls and tips
- **Never use `double` or `float` for money.** Binary floating point cannot represent 0.10 exactly. Use `long` minor units. Use `BigDecimal` only at the edges (parsing, display). Remember that currencies have different minor-unit digits (JPY has 0, KWD has 3). `java.util.Currency#getDefaultFractionDigits` gives this value.
- **Postgres `REPEATABLE READ` is snapshot isolation.** It prevents lost updates on the same row (the second writer gets an error). It does not prevent write skew: two transactions read different rows, each sees enough money, and both commit. Only `SERIALIZABLE` (or an explicit lock) stops it. This is the most valuable result of the project.
- **A constraint error aborts the whole Postgres transaction.** After a unique violation, each next statement fails with SQLSTATE `25P02` until you roll back (or roll back to a savepoint). Do not catch the exception and then `SELECT` in the same transaction.
- **Lock in a fixed order.** Transfer A→B and transfer B→A at the same time deadlock if each locks its source first. Sort the account ids before you lock. Postgres detects deadlocks and aborts one transaction, but retries cost time.
- **An idempotency key is not enough without a request hash.** A client bug that reuses a key for a different payment would silently return the wrong result. The hash turns this bug into a clear `422`.
- **The database is the last line of defence.** Application checks are fast and give nice messages. Constraints are the check that still works when the next developer adds a second code path.
- **Do not store only the balance.** A single changing number cannot tell you why it changed. The postings are the history. The balance is a cache that you can rebuild.

### Stretch goals
- Add "pending" and "posted" states for card-style authorisations (hold, then capture or release).
- Add a daily balance snapshot table and compute balances at a past date efficiently.
- Publish ledger events through a transactional outbox: [Transactional outbox with Debezium CDC](kafka-distributed.md#1-transactional-outbox-with-debezium-cdc).
- Read about how TigerBeetle models debits and credits, and compare the design with yours.

---

## 2. Flash-sale ticketing under load

**Size:** L · **Difficulty:** ★★★ · **Prerequisites:** Strong SQL and one backend language (Java 25 or Go). Basic Redis. Helpful: [Postgres slow-query clinic](databases-data.md#1-postgres-slow-query-clinic), [Prometheus metrics tutorial](../prometheus-metrics-tutorial.md) and [PromQL and Grafana tutorial](../promql-grafana-socratic-tutorial.md) (metrics, dashboards, percentiles), and step 9 of [L7 reverse proxy and load balancer](go.md#3-l7-reverse-proxy-and-load-balancer) (a first Prometheus instrumentation exercise in Go). OpenTelemetry is optional here (stretch goal on tracing).

### Description
You build a ticket-sales system for one popular event: 10,000 seats and 100,000 simulated buyers who all arrive within a few minutes. The rules are simple and strict. No seat is sold twice. A buyer can hold a seat for five minutes while they pay. An abandoned hold expires and the seat becomes free again. The system must stay up, and it must tell excess buyers "wait" instead of crashing.

You start with the naive version. You break it with a load test. You then fix one problem at a time and measure each fix. At the end you write a postmortem of your own system.

This problem is real. Ticketmaster, airline booking, limited sneaker drops, concert sales and Black Friday deals all use the same patterns: virtual waiting rooms, short-lived holds, and caches that protect the database. Public postmortems of failed sales almost always show the same causes.

### Why this project is worth it
- You learn to reason about **capacity** with numbers (arrival rate, latency, pool size, Little's law) and not with feelings.
- You see **hot-row contention**, **cache stampede** and **retry storms** in your own graphs. You will recognise them at work.
- You learn what Redis is good for here (speed, expiry, queues) and what it is not good for (it must not be the only record of who owns a seat).
- You practise the senior habit that matters most in interviews: state the invariant, prove it with a test, and show measurements.
- You produce a postmortem with real data. This is a strong portfolio piece.

### Suggested tech stack
- Java 25 (virtual threads, Spring Boot or Javalin) or Go — pick the language you want to stretch. Both handle this load on a laptop.
- PostgreSQL — the source of truth for seats and orders. Unique constraints and row locks guarantee "no oversell".
- Redis — seat-map cache, short-lived holds, waiting-room queue, rate limit counters.
- k6 — load generator. Use arrival-rate executors (`constant-arrival-rate`, `ramping-arrival-rate`). See the pitfalls below for why.
- Prometheus + Grafana (and optionally OpenTelemetry) — latency percentiles, error rate, pool saturation, queue depth.
- Docker Compose — one command starts the whole lab.

### Expected outcomes
- A running system with these endpoints: seat map, create hold, confirm order (with a fake payment step), release hold, and a "join queue / check position" pair for the waiting room.
- A verification SQL script that proves, after every test run: sold seats ≤ 10,000, no seat has two orders, no expired hold is counted as sold.
- A results table with the same k6 scenario run against 4 or more versions of the system (naive, with constraint, with cache protection, with backpressure). The table has p50/p95/p99 latency, error rate, and throughput.
- A written postmortem (timeline, impact, root causes, measurements, fixes, follow-up actions).
- At the end you can explain: how to prevent oversell with and without Redis, why holds need expiry, what a cache stampede is and three ways to stop it, what backpressure and load shedding mean, why open-model load tests are more honest than closed-model tests, and what to do when the database is the bottleneck.

### Plan of actions
1. **[Mandatory]** Create the schema and the naive service. Table `seats` (event_id, seat_id, status, hold_id, hold_until) and `orders`. The naive hold does `SELECT` the seat, checks `status = 'free'` in code, then `UPDATE`s it. Seed 10,000 seats. — Done when one buyer can hold and buy a seat by `curl`.
2. **[Mandatory]** Write the k6 scenario with `ramping-arrival-rate`: 100,000 buyers arrive over about 60 to 120 seconds (scale down if your laptop cannot generate this; state the real numbers). Each buyer reads the seat map, picks a random free seat, tries to hold, then confirms with 70% probability. — Done when the script runs and prints success and failure counts per step.
3. **[Mandatory]** Write `verify.sql` and run it after every test. Run the naive version. Show the oversell (two orders for one seat). — Done when you have a saved output that shows the bug.
4. **[Mandatory]** Fix correctness first, in Postgres. Use one atomic statement: `UPDATE seats SET status='held', hold_id=?, hold_until=now()+interval '5 minutes' WHERE seat_id=? AND (status='free' OR (status='held' AND hold_until < now()))`, and check that exactly one row changed. Add a `UNIQUE` constraint so one seat can have only one confirmed order. — Done when `verify.sql` passes after a full run, even with duplicate client retries.
5. **[Mandatory]** Add the hold-expiry job. A background task (or lazy expiry in the hold statement above) frees expired holds. Test with a short hold time, for example 5 seconds. — Done when expired seats return to the pool and a late "confirm" for an expired hold fails with a clear error.
6. **[Mandatory]** Fix the read path. Cache the seat map in Redis. Reproduce a **stampede**: let the key expire during load and watch the database queries spike. Fix it with request coalescing (one rebuild, others wait), TTL with random jitter, and optionally "serve stale while one request refreshes". — Done when a graph shows database queries during cache expiry before and after the fix.
7. **[Mandatory]** Add backpressure. Limit the connection pool and the number of in-flight requests. Return `429` or `503` with `Retry-After` when the limit is reached. Use bounded queues only. — Done when overload produces fast, clean rejections and p99 latency of accepted requests stays below your target (for example 500 ms).
8. **[Mandatory]** Write the postmortem. Include a timeline of your experiments, a table of measurements per version, the top three bottlenecks you found, and what you would change next. — Done when another developer can read it and repeat your main result.
9. **[Optional]** Build a waiting room. Buyers get a queue token. A background admitter lets in N buyers per second, based on database health. The client polls its position. — Done when the sale API never receives more than your chosen concurrent buyers, regardless of arrival rate.
10. **[Optional]** Add Redis holds as a fast path: `SET hold:{seat} {buyer} NX PX 300000` first, Postgres second. Kill Redis during the test and prove that no oversell happens because Postgres still decides. — Done when the Redis kill test passes `verify.sql`.

### Pitfalls and tips
- **Use an open workload model.** A closed model (fixed number of virtual users, each waits for its response) slows down when your server slows down. Real buyers do not slow down. They keep arriving. This effect hides the worst latency (it is called **coordinated omission**). Arrival-rate executors in k6 keep the arrival rate fixed.
- **Check the load generator too.** If k6 uses 100% of your CPU, you measure k6. Watch CPU of both sides. Run the database and the generator on different machines (a VM or cheap VPS) if you can.
- **Redis is a cache and a coordination helper, not the ledger of seat ownership.** A failover or restart can lose recent writes. If Redis says "free" but Postgres says "sold", Postgres wins. The `UPDATE ... WHERE status='free'` pattern keeps correctness in one place.
- **Hot rows serialise.** If every buyer wants "seat 1", all transactions wait for one row lock, and your throughput is the speed of one row. For "best available" you can use `SELECT ... FOR UPDATE SKIP LOCKED LIMIT 1` so each buyer takes a different free seat.
- **Retries multiply load.** A client that retries three times on timeout turns 100k buyers into 300k requests exactly when you are slow. Add jitter and a retry limit in your k6 script, and compare with no retries.
- **Little's law is your friend.** Concurrent requests = arrival rate × latency. If you accept 2,000 requests per second at 100 ms, you need about 200 in flight. A pool of 20 database connections then becomes the limit. Compute this before you test, then compare with the measurement.
- **Percentiles, not averages.** Report p95 and p99. Do not average percentiles across runs.

### Stretch goals
- Add payment-failure simulation and a saga that releases the hold after a failed payment.
- Add distributed tracing and find the slowest span in a bad run.
- Shard seats by section to reduce contention, and measure the gain.
- Use the [double-entry ledger](#1-double-entry-ledger-service) as the payment record for confirmed orders.

---

## 3. Multi-tenant webhook delivery platform

**Size:** L · **Difficulty:** ★★★ · **Prerequisites:** Go or Java, Postgres, HTTP basics. Recommended: [Postgres-backed job queue](go.md#4-postgres-backed-job-queue) (you reuse or adapt its claim, lease, retry and dead-state code in steps 2 and 4). Helpful: [Threat model and attack/fix lab for an API](security.md#3-threat-model-and-attackfix-lab-for-an-api), [HTTP security guide](../http-guideline-for-web-developers-security.md).

### Description
You build the platform that a SaaS company uses to send webhooks to its customers. Tenants (your "customers") register endpoint URLs. Your system receives events through an API and delivers each event to each subscribed endpoint with an HTTP `POST`. The platform signs each request, retries failures, stops hammering dead endpoints, keeps one tenant from slowing down all others, keeps a delivery log, and lets tenants replay failed events.

Real products do exactly this: Svix, Stripe's webhook system, GitHub webhooks, Shopify and Twilio. The [Standard Webhooks](https://www.standardwebhooks.com/) specification describes a common signature format.

Receiving servers are unreliable. They are slow, return 500, go offline for days, or point to private addresses on purpose. A webhook platform is a good lesson in building reliable software on top of unreliable, and sometimes hostile, systems.

### Why this project is worth it
- It is a complete tour of **at-least-once delivery**: queueing, retries, idempotency, backoff with jitter, dead-letter handling.
- You face a **multi-tenant fairness** problem. One tenant with 1 million queued events must not delay a tenant with 10 events. This problem appears in every shared platform (queues, CI systems, API gateways).
- You implement **SSRF protection** correctly. A server that fetches user-supplied URLs is one of the most common cloud attack paths (for example, reading cloud metadata at `169.254.169.254`). Many "block localhost" fixes fail. You will learn why.
- You build the operational features that decide if a platform is usable: delivery logs, replay, per-endpoint health.
- The result is a portfolio project that maps directly onto a well-known product category.

### Suggested tech stack
- Go (`net/http`, `pgx`, `context`) or Java 25 (virtual threads) — both fit this I/O-heavy worker well. Go has a very direct hook for SSRF checks (see below). In Java, use an HTTP client that lets you plug in the DNS resolver: OkHttp (`Dns` interface) or Apache HttpClient 5 (`DnsResolver`). `java.net.http.HttpClient` has no such hook. Go is the easier choice for this capstone.
- PostgreSQL — event store, delivery queue (`FOR UPDATE SKIP LOCKED`), delivery attempts, endpoint state. One database keeps the project finishable.
- A small receiver app (any language) — your test target. It can be slow, fail on demand, or reject bad signatures.
- Prometheus metrics — delivery latency, success rate, queue lag, per-tenant backlog. See the [Prometheus metrics tutorial](../prometheus-metrics-tutorial.md).
- Toxiproxy or your own chaos receiver (optional) — inject latency and resets.
- Smokescreen (Stripe's open-source egress proxy; optional) — a deployment-level SSRF defence you can compare with your in-process checks.

### Expected outcomes
- An API: create tenant, register endpoint (URL, event types, secret), publish event, list deliveries, replay delivery.
- A delivery worker that signs, sends, records and schedules retries.
- A reference verifier (about 30 lines) that a receiver can copy to verify your signatures.
- A test report showing: fair delivery between a noisy and a quiet tenant, a dead endpoint that gets circuit-broken, and a blocked SSRF attempt for each address class you test.
- At the end you can explain: why you sign `timestamp + body` and not only the body, why exponential backoff needs jitter, what at-least-once delivery means for receivers, how per-tenant fairness works, how a circuit breaker protects both sides, and why URL validation alone does not stop SSRF.

### Plan of actions
1. **[Mandatory]** Create the data model: `tenants`, `endpoints` (url, secret, event_types, state, consecutive_failures), `events` (id, tenant_id, type, payload, created_at), `deliveries` (id, event_id, endpoint_id, state, attempt_count, next_attempt_at, lease_until), and `attempts` (delivery_id, started_at, status_code, latency_ms, error, response_snippet). — Done when publishing one event creates one delivery row per subscribed endpoint, in one transaction.
2. **[Mandatory]** Write the delivery worker. Reuse or adapt the claim and lease code from your [job queue](go.md#4-postgres-backed-job-queue); if you skip that project, build it here (this adds about a weekend). Claim due rows with `SELECT ... FOR UPDATE SKIP LOCKED` and a lease (`lease_until`) so a crashed worker does not lose work. Commit the claim transaction (it sets `lease_until`) before the HTTP call. Do not hold the row lock during the send. Send the `POST` with a timeout (for example 10 s), no automatic redirects, and a body size limit on the response. Treat any `2xx` as success. — Done when events reach your receiver and a `kill -9` of the worker mid-send leads to a re-delivery, not a lost event.
3. **[Mandatory]** Sign every request. Follow Standard Webhooks: headers `webhook-id`, `webhook-timestamp`, `webhook-signature`. Compute HMAC-SHA256 over `id.timestamp.body` with the endpoint secret. Write the reference verifier: check the timestamp window (for example 5 minutes), compare with a constant-time function, and accept two secrets during rotation. — Done when a tampered body, an old timestamp and a wrong secret are all rejected by tests.
4. **[Mandatory]** Add retries. Reuse or adapt the retry and `failed` state logic from your job queue, and add what is new here: `Retry-After` handling and a fake-clock schedule test. Use exponential backoff with **full jitter**: wait a random time between 0 and `min(cap, base × 2^attempt)`. Honour `Retry-After` on `429` and `503`. Stop after N attempts (for example 8 over about 1 day) and mark the delivery `failed`. — Done when a unit test with a fake clock shows the schedule, and the jitter spread is visible in a histogram.
5. **[Mandatory]** Add per-tenant fairness. Limit concurrent deliveries per tenant and per endpoint. Change the claim query so one tenant cannot take all worker slots, for example by ranking due rows with `ROW_NUMBER() OVER (PARTITION BY tenant_id ORDER BY next_attempt_at)` and taking at most K per tenant per batch. Tip: PostgreSQL does not allow `FOR UPDATE` in the same query level as window functions. Rank the candidate ids with `ROW_NUMBER` in a CTE or subquery, then run `SELECT ... WHERE id IN (...) FOR UPDATE SKIP LOCKED` in the outer query. — Done when tenant A with 100,000 queued events does not delay tenant B's single event by more than a few seconds.
6. **[Mandatory]** Add a per-endpoint circuit breaker. After N consecutive failures, set the endpoint to `open`: do not send new attempts; probe once per interval (half-open). After a long failure period (for example 3 days), disable the endpoint and notify the tenant. — Done when a dead receiver gets a bounded number of requests per hour, and recovers automatically when it returns.
7. **[Mandatory]** Add SSRF protection (see pitfalls). Validate the URL scheme and port at registration. At delivery time, resolve the host yourself, reject blocked IP ranges, and connect only to the checked IP (in Java, through a custom resolver, see the pitfall). Disable redirects. — Done when tests against your own local listener confirm that loopback, private ranges, link-local (`169.254.0.0/16`), IPv6 loopback, IPv4-mapped IPv6 and a hostname that resolves to `127.0.0.1` are all blocked.
8. **[Mandatory]** Add the delivery log and replay. `GET /deliveries` shows all attempts with status, latency and a truncated response body. `POST /deliveries/{id}/replay` creates a new delivery of the same event. — Done when a failed delivery can be fixed on the receiver side and replayed successfully.
9. **[Optional]** Add Prometheus metrics: delivery success ratio, attempt latency histogram, age of the oldest due delivery (queue lag), backlog per tenant. Write an alert for queue lag. — Done when a Grafana panel shows lag rising during a receiver outage and falling after recovery.
10. **[Optional]** Add a bulk replay ("replay all failed since time T"). Rate-limit it so a replay cannot overload the receiver or starve live traffic. — Done when a replay of 10,000 events runs at the configured rate while new events still flow.

### Pitfalls and tips
- **Sign the timestamp too.** If you sign only the body, an attacker who captures one valid request can replay it forever. A signed timestamp lets the receiver reject old requests. The receiver must still dedupe by event id, because *your* retries also send the same event more than once.
- **Jitter prevents herds.** If 10,000 deliveries fail at the same moment (receiver outage), pure exponential backoff retries all 10,000 at the same later moments. The receiver comes back and is knocked down again. Random jitter spreads the load.
- **At-least-once means duplicates.** You cannot achieve exactly-once over HTTP: a receiver can process the event and crash before it answers. Document that receivers must be idempotent, and send a stable `webhook-id` for each event. See [Idempotent payment event processor](kafka-distributed.md#2-idempotent-payment-event-processor) for the receiving side.
- **SSRF: check the connection, not only the string.** A check of the URL at registration is not enough: the DNS name can resolve to a public address then, and to `127.0.0.1` at delivery (DNS rebinding). Redirects can also lead to internal addresses. Resolve once, check the resulting IP, and connect to that IP. In Go, the `net.Dialer.Control` function sees the final address before the connection opens. In Go, `http.Transport` uses `ProxyFromEnvironment` by default. With an HTTP proxy configured, `Dialer.Control` sees the proxy address, not the target. Set `Proxy: nil` on the delivery transport. In Java, plug in a resolver, for example OkHttp's `Dns` interface or Apache HttpClient 5's `DnsResolver`. Your resolver returns only the checked addresses, and TLS still verifies the hostname. Or install a JVM-wide `java.net.spi.InetAddressResolverProvider` (JEP 418, Java 18+). Do not connect to the IP literal with `java.net.http.HttpClient` for HTTPS: hostname verification and SNI fail, and `Host` is a restricted header. Also check IPv4-mapped IPv6 (`::ffff:127.0.0.1`), `0.0.0.0`, and the carrier-grade NAT range `100.64.0.0/10`. A network-level egress rule or an egress proxy is the second layer.
- **Test SSRF only against your own machine and lab.** Never point the test at a third-party server or at real cloud metadata of an account you do not own. A local listener on `127.0.0.1` and a second one on a private address in your VM is enough.
- **Do not log secrets or full payloads carelessly.** Payloads can hold personal data. Truncate response bodies and keep the signing secret out of logs.
- **Leases need a clock plan.** Set `lease_until` longer than the request timeout, or two workers can send the same delivery at the same time.
- **Tests need a fake clock.** Retry schedules take hours. Pass a clock interface into your scheduler so tests run in milliseconds.

### Stretch goals
- Add event-type filtering and payload transformation per endpoint.
- Add an "ordering key" feature: events with the same key are delivered in order, one at a time. Explain the cost to throughput.
- Add asymmetric signatures (Ed25519) as an alternative to HMAC, so receivers cannot forge messages.
- Move the queue from Postgres to Kafka and compare complexity and throughput.
