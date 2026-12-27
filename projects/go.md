# Go

Go is the language of cloud infrastructure. Docker, Kubernetes, Prometheus, Terraform and etcd are written in Go. A backend developer who knows Java can read this code after a few weeks of practice. The four projects below teach the Go concurrency model, the standard library, and the way Go services run in production. Use the current stable Go release for all projects.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [gitq: multi-repo status CLI](#1-gitq-multi-repo-status-cli) | S | ★☆☆ | Go tooling, worker pool, `os/exec`, JSON output, cross-compilation |
| 2 | [Concurrent link checker](#2-concurrent-link-checker-for-docs-sites) | S | ★★☆ | goroutines, channels, `context`, errgroup, rate limit, race detector |
| 3 | [L7 reverse proxy and load balancer](#3-l7-reverse-proxy-and-load-balancer) | M | ★★☆ | `net/http`, health checks, retries, TLS, graceful shutdown, metrics, pprof |
| 4 | [Postgres-backed job queue](#4-postgres-backed-job-queue) | M | ★★☆ | SQL locking, transactions, leases, retries, integration tests |

Recommended order: 1, 2, then 3 or 4. Project 1 is the first Go project. Projects 3 and 4 are independent.

---

## 1. gitq: multi-repo status CLI

**Size:** S (plan a full weekend if you have no Go experience) · **Difficulty:** ★☆☆ · **Prerequisites:** Git at user level. Basic Bash. No Go experience needed.

### Description
Build `gitq`, a command-line tool. It scans a directory tree for Git repositories. For each repository it reports four things: uncommitted changes, commits not pushed to the upstream branch, the current branch, and local branches that have no commit for a long time (stale branches). The output is a table for people and JSON for scripts.

Developers with many repositories have this problem every day. Tools such as `mr`, `gita` and `ghq` solve parts of it.

### Why this project is worth it
- You learn the Go toolchain: modules, `go build`, `go test`, `go vet`, `gofmt`. In Java you need GraalVM native-image for a single native binary, and it cannot cross-compile. Go does it with two environment variables.
- You learn the Go error model (`error` values, wrapping with `%w`, `errors.Is`) instead of exceptions.
- You write your first worker pool. The work is I/O bound (one `git` process per repository), so the benefit is easy to measure.
- You ship a real binary for macOS and Linux. This is a portfolio item that other people can install.

### Suggested tech stack
- Go standard library: `os/exec`, `flag`, `encoding/json`, `text/tabwriter`, `io/fs`, `sync`, `testing`.
- The `git` binary, called through `os/exec` — simple and exact. It matches what the user sees in a terminal.
- `cobra` (optional) — a widely used third-party CLI library, instead of `flag`.
- GoReleaser — builds release archives for many platforms from one config file.
- GitHub Actions — runs tests and releases.

### Expected outcomes
- A tool `gitq status ~/code` that scans 100 repositories in a few seconds.
- A `--json` flag with stable field names, and a non-zero exit code with `--fail-on-dirty`.
- Binaries for `darwin/arm64`, `linux/amd64` and `linux/arm64` built from your Mac.
- At the end you can explain: how Go packages and modules work, how `error` wrapping works, why a worker pool limits the number of child processes, and how cross-compilation works with `GOOS` and `GOARCH`.

### Plan of actions
1. **[Mandatory]** Create the module with `go mod init`. Write a `main` function that prints the version. — done when `go run .` prints it and `go vet ./...` is clean.
2. **[Mandatory]** Write a function that walks a directory with `filepath.WalkDir` and returns the paths of all repositories (directories that contain `.git`). Skip `node_modules` and the inside of found repositories. — done when a unit test with a temporary directory tree passes.
3. **[Mandatory]** Write `Inspect(ctx, path) (RepoStatus, error)`. Run `git status --porcelain=v2 --branch` and parse the output. Fill in branch, upstream, ahead count, behind count and dirty file count. — done when tests with real temporary repositories (created in the test with `git init`) pass.
4. **[Mandatory]** Add stale-branch detection. Run `git for-each-ref` for local branches and compare the commit date with a `--stale-after` duration. — done when a test with a commit that has an old date reports one stale branch.
5. **[Mandatory]** Add a worker pool. Start N goroutines (default: number of CPUs). Send paths through a channel and collect results through another channel. Sort the results by path before output. — done when the output order is the same on every run.
6. **[Mandatory]** Print a table with `text/tabwriter`. Add `--json`. Add `--fail-on-dirty` that sets exit code 1. — done when a shell script can use the JSON with `jq`.
7. **[Mandatory]** Add a timeout per repository with `context.WithTimeout`. A broken repository must not block the run. Set `cmd.WaitDelay` (for example 1 s) as well. Make the path of the `git` binary configurable, so that tests can use a fake script. In the fake script, use `exec sleep 60` so that no child process remains. — done when a test with a hanging fake `git` shows a timeout error for one repository and normal results for the others.
8. **[Mandatory]** Build for three platforms with `GOOS` and `GOARCH`. — done when `file` shows the correct format for each binary.
9. **[Optional]** Add a GoReleaser config and a GitHub Actions workflow that publishes binaries on a Git tag.
10. **[Optional]** Add `gitq fetch`, which runs `git fetch` in parallel with a lower worker limit.

### Pitfalls and tips
- Use `--porcelain=v2` and not the normal `git status` text. Porcelain output is a stable format for programs. Human output changes with the Git version and the user language.
- Set `cmd.Env = append(os.Environ(), "LC_ALL=C")`. Do not replace the whole environment: `git` needs `PATH` and `HOME`.
- Use `exec.CommandContext`. Without the context, a hanging `git` process lives after a timeout. Also set `cmd.WaitDelay`: when the context kills the process, a child process can keep the output pipe open, and `Wait` then blocks without `WaitDelay`.
- Do not start one goroutine per repository without a limit. A directory with 5000 repositories starts 5000 `git` processes. The worker pool is the limit.
- Never write to one shared slice or map from many goroutines. Send results through a channel and merge them in one goroutine. Run `go test -race ./...` from the first test.
- Go has no exceptions. Return errors with context: `fmt.Errorf("inspect %s: %w", path, err)`. One failed repository must produce an error row, not a stopped program.

### Stretch goals
- Read a config file with ignored paths.
- Add an interactive mode with the Bubble Tea library.
- Compare your `gitq` run time with a simple Bash loop. Explain the difference.

---

## 2. Concurrent link checker for docs sites

**Size:** S · **Difficulty:** ★★☆ · **Prerequisites:** Project 1 (or basic Go). Basic HTTP knowledge.

### Description
Build a command-line tool that crawls a documentation site and reports broken links. The tool starts at one URL. It follows links on the same host, requests external links with a `HEAD` request (and `GET` when `HEAD` fails), and prints each broken link with the page that contains it. In CI it returns exit code 1 when it finds broken links.

This is a real problem: broken links in docs lower the quality of the docs, and a CI check finds them early. Existing tools are `lychee` (Rust) and `muffet` (Go). `muffet` is a good model for the architecture.

### Why this project is worth it
- You learn the core Go concurrency tools in one small program: goroutines, channels, `sync`, `context` and `errgroup`.
- You learn to bound concurrency and to respect a remote server (per-host rate limit, `robots.txt`).
- You use the race detector on real code. The race detector is a Go feature with no simple Java equal.
- You build the same crawl logic that is behind search indexers and security scanners.

### Suggested tech stack
- `net/http` with one shared `http.Client` and explicit timeouts — the default client has no timeout.
- `golang.org/x/net/html` — a tolerant HTML tokenizer and parser, used to extract `href` and `src`.
- `golang.org/x/sync/errgroup` — a group of goroutines with a shared context and `SetLimit`.
- `golang.org/x/time/rate` — a token-bucket rate limiter.
- `github.com/temoto/robotstxt` or a small own parser — for `robots.txt`.
- `net/http/httptest` — a local test server with planted broken links.

### Expected outcomes
- A tool `linkcheck https://example.org/docs/` with flags `--concurrency`, `--rate`, `--timeout`, `--exclude` and `--format json`.
- A test site served by `httptest` with known good links, 404 links, redirect chains, slow responses and a link loop. The tool reports exactly the planted problems.
- A passing `go test -race ./...`.
- At the end you can explain: why a crawler needs a visited set, how `context` cancellation reaches all goroutines, how a bounded worker pool differs from unbounded goroutines, and why `HEAD` is not always reliable.

### Plan of actions
1. **[Mandatory]** Write `fetch(ctx, url) (Result, error)`. Use a shared client with a timeout and a redirect limit. Return status, final URL and elapsed time. — done when tests against `httptest` pass for 200, 404, 301 and a timeout.
2. **[Mandatory]** Write a link extractor with `x/net/html`. Resolve relative URLs with `base.ResolveReference(ref)` (a method of `*url.URL`). Remove the fragment (`#...`). Ignore `mailto:` and `javascript:`. — done when table-driven tests pass for relative, absolute and fragment links.
3. **[Mandatory]** Write a sequential crawler with a queue and a visited set. — done when it finds all planted broken links on the test site.
4. **[Mandatory]** Make it concurrent. Use `errgroup` with `SetLimit(n)`. Protect the visited set with a mutex, or use one coordinator goroutine that owns it. With `SetLimit(n)`, `g.Go` blocks when all n slots are busy. If workers call `g.Go` for the links they find, all workers block and the crawl deadlocks. Let the coordinator call `g.Go`, or use `TryGo`. — done when `go test -race` is clean and the run is faster than the sequential version.
5. **[Mandatory]** Add termination logic. The crawl ends when the queue is empty and no worker is active. — done when the tool never hangs on the test site, including the link loop.
6. **[Mandatory]** Pass `context.Context` to every request. Cancel it on `SIGINT` (`signal.NotifyContext`). — done when Ctrl-C stops the tool in under one second and prints a partial report.
7. **[Mandatory]** Add a per-host rate limiter with `x/time/rate`. Fetch and obey `robots.txt` for the start host. — done when a test counts requests per second on the test server and it stays under the limit.
8. **[Mandatory]** Print a report (text and JSON). Return exit code 1 when broken links exist. — done when a shell test shows both exit codes.
9. **[Optional]** Add a retry for `429` and `5xx` responses. Respect the `Retry-After` header. Use a small attempt limit. — done when a test server that returns `429` with `Retry-After` once, and then `200`, gives no broken link and the tool waits the requested time.
10. **[Optional]** Cache results of external URLs in a file between runs.
11. **[Optional]** Add a GitHub Actions workflow that runs the tool against a docs build.

### Pitfalls and tips
- Always close the response body, and read it (`io.Copy(io.Discard, ...)`) before you close it. If you do not, the connection is not reused and you leak file descriptors.
- Set `http.Client.Timeout` and also use the request context. The default `http.DefaultClient` waits without limit.
- Deadlock is the most common bug. If workers add new URLs to the same channel that they read from, a full channel blocks everyone. Use a coordinator that owns the queue, or an unbounded slice protected by a mutex.
- Do not test against real websites. Use `httptest`. Real sites change and block bots. When you run the tool on a real site, send a clear `User-Agent` and use a low rate.
- Some servers return `405` or wrong results for `HEAD`. Fall back to `GET` for these status codes.
- Check only sites that you own or have permission to crawl.

### Stretch goals
- Check anchors (`#section`) inside HTML pages.
- Use `testing/synctest` for tests of the retry timing without real sleeps.
- Add a sitemap.xml source for the start URLs.

---

## 3. L7 reverse proxy and load balancer

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** [Project 2](#2-concurrent-link-checker-for-docs-sites) (or equal Go experience). Good HTTP knowledge. Basic TLS knowledge.

### Description
Build an HTTP reverse proxy that spreads requests over a pool of backend servers. The proxy reads a config file, selects a backend with round-robin or least-connections, checks backend health, retries failed idempotent requests on another backend, terminates TLS, and exposes Prometheus metrics. It stops without dropping requests that are in flight.

This is the job of Envoy, HAProxy, NGINX and Traefik. Traefik and Caddy are written in Go. You build a small version and learn why each feature exists.

### Why this project is worth it
- You see how an L7 proxy works: hop-by-hop headers, `X-Forwarded-*` headers, connection pooling to backends, streaming of bodies.
- You learn production service practice in Go: graceful shutdown, timeouts, metrics, profiling.
- You learn the hard parts of retries: which requests are safe, and why the body must be buffered.
- You can explain load balancing, health checks and failure handling in system design interviews with first-hand experience.
- You apply the Kubernetes and Prometheus knowledge you already have to a component you wrote yourself.

### Suggested tech stack
- `net/http/httputil.ReverseProxy` — the standard proxy core. Use the `Rewrite` hook (not the older `Director`), the `ModifyResponse` hook and the `ErrorHandler` hook.
- `net/http` `Server` with explicit `ReadHeaderTimeout`, `IdleTimeout` and `Shutdown` — safe server defaults.
- `http.Transport` with tuned `MaxIdleConnsPerHost` — controls the connection pool to backends.
- `github.com/prometheus/client_golang` — metrics endpoint. A local Prometheus (binary or container) scrapes the proxy. The repo has [a Prometheus tutorial](../prometheus-metrics-tutorial.md) and [a PromQL guide](../promql-grafana-socratic-tutorial.md).
- `net/http/pprof` — CPU, heap and goroutine profiles. Bind it to a separate local port.
- `log/slog` — structured logs.
- A load generator: `hey`, `wrk` or `k6`. A test backend: your own small Go server with `/slow` and `/fail` endpoints.
- A local TLS certificate from `mkcert` or from `openssl`.

### Expected outcomes
- A proxy `lbproxy --config lb.yaml` in front of three local backends.
- Measured result: when you stop one backend during a load test, the number of client errors stays near zero after the health check detects it.
- A `/metrics` endpoint with request count, latency histogram and backend state per backend.
- A graceful shutdown that finishes in-flight requests on `SIGTERM`.
- At the end you can explain: difference between round-robin and least-connections and when each is better, active versus passive health checks, why only idempotent requests are retried, what hop-by-hop headers are, and how graceful shutdown works.

### Plan of actions
1. **[Mandatory]** Write a minimal proxy for one backend with `httputil.ReverseProxy`. Set the `X-Forwarded-*` headers in `Rewrite` with `ProxyRequest.SetXForwarded()`. `Rewrite` removes inbound `X-Forwarded-*` headers, so the proxy does not trust values sent by the client. — done when `curl` through the proxy returns the backend response, and the backend sees the client address in the header.
2. **[Mandatory]** Add a backend pool with round-robin selection. Use an atomic counter. Load backends from a YAML config. — done when 300 requests spread evenly over three backends.
3. **[Mandatory]** Add least-connections selection. Track active requests per backend with atomic counters. Make the algorithm selectable in the config. — done when a test with one slow backend shows that it receives fewer requests.
4. **[Mandatory]** Add active health checks. A goroutine per backend requests `/healthz` every few seconds. Mark a backend down after N failures and up after M successes. — done when a stopped backend gets no traffic within the configured detection time.
5. **[Mandatory]** Add passive health checks. Count connection errors in the `ErrorHandler`. Count 5xx responses in the `ModifyResponse` hook (or in a wrapping `http.RoundTripper`). `ErrorHandler` does not run for a backend 5xx response, because it is a normal response. Take a backend out of rotation for a cool-down time after repeated failures. — done when a backend that returns 500, and a backend that refuses connections, are both removed before the next active check.
6. **[Mandatory]** Add retries. Retry only `GET`, `HEAD`, `OPTIONS` and similar idempotent methods, only on connection errors or on a response that you have not started to send. Use a small attempt limit. `ReverseProxy` has no built-in retry. Do the retry in a custom `RoundTripper` that picks another backend, or in `ErrorHandler`, which runs before any response byte goes to the client. — done when a test shows a transparent retry for `GET` and no retry for `POST`.
7. **[Mandatory]** Add TLS termination with `ListenAndServeTLS`. Set server timeouts. — done when `curl --cacert` works over HTTPS and `openssl s_client` shows the expected certificate.
8. **[Mandatory]** Add graceful shutdown. On `SIGTERM`, call `Server.Shutdown(ctx)` with a deadline. — done when a 5-second request that runs during shutdown still finishes and new connections are refused.
9. **[Mandatory]** Add Prometheus metrics: requests by backend and status, a latency histogram, active connections, and backend up/down. — done when a PromQL query shows the p95 latency per backend during a load test.
10. **[Optional]** Expose `pprof` on a local port. Find the cost of the proxy under load with a CPU profile. Compare the result with NGINX as a baseline.
11. **[Optional]** Add hot reload of the config on `SIGHUP`, without dropping connections.

### Pitfalls and tips
- A request body is a stream. After the first attempt it is consumed. To retry a `GET` you do not need it. For other methods you must buffer the body, and a retry of a non-idempotent request can run an action twice (a double payment). Retry only when the request is idempotent, or when you know that the backend never received it.
- Never retry after you have sent part of the response to the client. The client has already seen bytes.
- Hop-by-hop headers (`Connection`, `Keep-Alive`, `Transfer-Encoding`, `Upgrade` and others) apply to one connection and must not pass through the proxy. `ReverseProxy` removes them, but you must understand why. Test with an `Upgrade` request (WebSocket) if you want to support it.
- A new `http.Transport` for each request kills connection reuse and exhausts ports. Create one transport per proxy and tune it.
- Health state is shared between goroutines. Use atomics or a mutex. Run `go test -race ./...` and a load test with `-race` enabled.
- Set `ReadHeaderTimeout` on the server. Without it, a slow client (Slowloris) can hold connections open forever.
- Run the proxy only on your own machine or your own network, with your own backends.

### Stretch goals
- Add weighted round-robin and consistent hashing for sticky routing.
- Add a per-client rate limit.
- Add a circuit breaker per backend.
- Add HTTP/2 to the backends and compare the throughput.
- Compare the design with an Envoy configuration for the same setup. See also [the networking projects](networking.md).
- Put it behind the metrics and traces of [OpenTelemetry observability stack with SLOs](kubernetes-platform.md#4-opentelemetry-observability-stack-with-slos) and define SLOs for it.

---

## 4. Postgres-backed job queue

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** SQL and transactions at working level. [Project 2](#2-concurrent-link-checker-for-docs-sites) or equal Go experience. Docker for tests (testcontainers needs a Docker-compatible runtime).

### Description
Build a background job queue library and a worker service that use only PostgreSQL. A producer inserts a job in the same database transaction as its business data. Workers claim jobs with `SELECT ... FOR UPDATE SKIP LOCKED`, run them, and mark them done. If a worker crashes, the job comes back after a lease timeout. Failed jobs retry with exponential backoff. After the maximum number of attempts, a job moves to a dead-letter state.

Real systems use this design: River (Go), pg-boss (Node.js), Oban (Elixir), GoodJob (Ruby) and Solid Queue (Rails). For many teams it removes the need for a separate broker.

### Why this project is worth it
- You learn what `SKIP LOCKED` does and why it makes a table a safe work queue for many concurrent consumers.
- You learn the transactional outbox idea in its simplest form: the job exists if and only if the business transaction commits.
- You learn delivery semantics in practice: at-least-once delivery, leases and idempotent handlers. These ideas are the same in Kafka and in SQS. See [the payment processor project](kafka-distributed.md#2-idempotent-payment-event-processor) and [the webhook delivery capstone](capstones.md#3-multi-tenant-webhook-delivery-platform).
- You practise Go with a database (`pgx`), concurrent workers, and integration tests with a real database.

### Suggested tech stack
- PostgreSQL 15 or newer — the database. `SKIP LOCKED` exists since 9.5.
- `github.com/jackc/pgx/v5` with `pgxpool` — the standard Go Postgres driver.
- `github.com/testcontainers/testcontainers-go` (Postgres module) — a real database in tests.
- `golang-migrate` or plain SQL files — schema migrations.
- `log/slog` and optional Prometheus metrics — observability.

### Expected outcomes
- A library with `Enqueue(ctx, tx, kind, payload, opts)` and a worker runner with a registry of handlers by job kind.
- A test that starts 10 workers and 10 000 jobs and shows that each job finishes exactly once when no worker fails.
- A test that kills a worker in the middle of a job and shows that another worker runs it after the lease expires.
- A throughput measurement (jobs per second) with 1, 4 and 16 workers.
- At the end you can explain: what `FOR UPDATE SKIP LOCKED` does, how a lease (visibility timeout) works, why delivery is at-least-once, why handlers must be idempotent, and what the cost of a polling queue is compared to `LISTEN/NOTIFY`.

### Plan of actions
1. **[Mandatory]** Design the `jobs` table: `id`, `kind`, `payload` (`jsonb`), `state`, `attempt`, `max_attempts`, `run_at`, `locked_until`, `locked_by`, `last_error`, `created_at`. Add a partial index on `run_at` for runnable jobs. — done when migrations run in a test container.
2. **[Mandatory]** Write `Enqueue` so that it accepts a `pgx.Tx`. — done when a test shows that a rolled-back transaction leaves no job, and a committed transaction leaves one.
3. **[Mandatory]** Write the claim query. In one statement, select runnable jobs with `FOR UPDATE SKIP LOCKED` and `LIMIT n`, and update them to `running` with a new `locked_until` (use a CTE: `WITH c AS (SELECT id ... FOR UPDATE SKIP LOCKED LIMIT n) UPDATE jobs SET ... FROM c WHERE jobs.id = c.id RETURNING ...`; the subquery then runs once). — done when a test with 8 concurrent claimers never gives the same job to two workers.
4. **[Mandatory]** Write the worker loop. It claims a batch, runs handlers in goroutines with a concurrency limit, and marks each job `done`. Poll with a short sleep when no job is available. — done when 10 000 jobs finish exactly once in a test.
5. **[Mandatory]** Add retries. On a handler error, increase `attempt` and set `run_at` with exponential backoff plus jitter. After `max_attempts`, set the state to `dead` (the dead-letter state). — done when a test with an always-failing handler shows the expected delays and the final `dead` state.
6. **[Mandatory]** Add leases. Reclaim `running` jobs whose `locked_until` has passed. While a handler runs, extend the lease with a heartbeat. Pass a `context` to handlers and cancel it when the lease is lost. Every update by a worker (heartbeat, done, retry, release) must include `WHERE id = $1 AND locked_by = $2 AND state = 'running'` and check the affected row count. When 0 rows change, the worker has lost the lease: cancel the handler context and do not write a result. Optionally, add an attempt number or lease token as a fencing value. — done when a test that kills a worker mid-job shows a second worker finishing the job, and a second test expires A's lease, lets B claim the job, then lets A try to mark it done, and shows that A's update changes 0 rows.
7. **[Mandatory]** Add graceful drain. On `SIGTERM`, stop claiming new jobs, wait for running jobs up to a deadline, then release the rest. — done when no job stays in `running` after a normal shutdown.
8. **[Mandatory]** Write an idempotent example handler (for example, "send email" with a dedupe key). Run a test where the same job runs twice. — done when the side effect happens once.
9. **[Optional]** Add `LISTEN/NOTIFY` so that idle workers wake up at once on a new job. Keep polling as the fallback.
10. **[Optional]** Add priorities, unique jobs (deduplication by key) and a small admin command that lists dead jobs and re-queues them.

### Pitfalls and tips
- Do the claim in one statement and keep transactions short. A transaction that stays open while the handler runs holds a connection and holds back the xmin horizon, so `VACUUM` cannot remove dead rows. Use the lease (`locked_until`) instead of a long transaction.
- A job can run twice: a worker can finish the work but crash before it marks `done`. Delivery is at-least-once. Write handlers that are safe to repeat. Exactly-once delivery is not possible for external side effects. (A handler whose only side effect is in the same Postgres transaction as the `done` update has an exactly-once effect.)
- Dead rows build up in a table with many updates. Tune autovacuum for the `jobs` table and delete or archive finished jobs.
- Heartbeats and clocks: use the database time (`now()`) for `run_at` and `locked_until`, not the worker clock. Worker clocks can differ.
- Each worker needs a database connection while it claims. Size the `pgxpool` for the number of workers, and do not hold a connection during a handler run.
- Use a real Postgres in tests. A mock cannot show locking behaviour.

### Stretch goals
- Compare your queue with River. Read its schema and list the differences.
- Add a scheduled (cron-like) job source with leader election through an advisory lock.
- Measure the point where polling load hurts, and show how `LISTEN/NOTIFY` helps.
- Read [the slow-query clinic](databases-data.md#1-postgres-slow-query-clinic) to tune the table and indexes with `EXPLAIN`.

---

## Next Go projects
- [Raft consensus from scratch](kafka-distributed.md#3-raft-consensus-from-scratch) — Go is a good language for it.
- The mini search engine and the regex engine in the catalogue can use Go or Rust.
- [Mini container runtime in Go](containers-sandboxing.md#3-mini-container-runtime-in-go) and [Kubernetes operator in Go](kubernetes-platform.md#1-kubernetes-operator-in-go) are Go projects.
- [OCI image puller and layer inspector](containers-sandboxing.md#2-oci-image-puller-and-layer-inspector) and [Admission control and policy as code](kubernetes-platform.md#2-admission-control-and-policy-as-code) (its webhook is written in Go) also build on this one.
