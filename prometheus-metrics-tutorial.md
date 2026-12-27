# Prometheus Metrics by Example — Building a Mental Model

A hands-on tutorial. You build one small microservice, instrument it, then read every
metric it produces until Prometheus stops looking like magic.

No statistics background needed. Every formula is explained in plain words first.

---

## Contents

- [0. How to use this](#0-how-to-use-this)
- [1. The example system](#1-the-example-system)
- [2. Project setup](#2-project-setup)
  - [2.1 pom.xml](#21-pomxml-the-only-three-dependencies-that-matter)
  - [2.2 application.yml](#22-srcmainresourcesapplicationyml)
  - [2.3 prometheus.yml](#23-prometheusyml)
  - [2.4 docker-compose.yml](#24-docker-composeyml)
- [3. The service code](#3-the-service-code)
  - [3.1 Custom metrics](#31-custom-metrics--the-business-ones)
  - [3.2 Byte counters](#32-byte-counters--inboundoutbound-traffic-volume)
  - [3.3 Controller](#33-controller)
- [4. Anatomy of the raw output](#4-anatomy-of-the-raw-output)
- [5. Mental model I — data model](#5-mental-model-i--the-data-model)
- [6. Inbound traffic](#6-inbound-traffic--the-queries-that-matter)
  - [6.1 Request rate](#61-request-rate-throughput)
  - [6.2 Error rate](#62-error-rate)
  - [6.3 Latency](#63-latency)
  - [6.4 SLO-friendly alternative](#64-the-slo-friendly-alternative)
  - [6.5 Bytes in / out](#65-bytes-in--out)
- [7. Outbound traffic](#7-outbound-traffic--your-dependencies)
- [8. Comparing in and out](#8-comparing-in-and-out--where-time-goes)
- [9. Uptime and availability](#9-uptime-and-availability)
  - [9.1 up](#91-up--can-prometheus-reach-you)
  - [9.2 process_uptime_seconds](#92-process_uptime_seconds--how-long-the-jvm-has-been-alive)
  - [9.3 Restart detection](#93-restart-detection)
  - [9.4 Target vanished](#94-the-target-vanished-entirely)
  - [9.5 Health as a metric](#95-health-as-a-metric)
- [10. JVM metrics](#10-jvm-metrics)
  - [10.1 Heap](#101-heap)
  - [10.2 Garbage collection](#102-garbage-collection)
  - [10.3 Memory leak detection](#103-memory-leak-detection)
  - [10.4 Threads and CPU](#104-threads-and-cpu)
  - [10.5 Everything else](#105-everything-else-you-get-free)
- [11. Custom business metrics](#11-custom-business-metrics)
- [12. Mental model II — PromQL cheat sheet](#12-mental-model-ii--the-promql-cheat-sheet)
- [13. Dashboard recipes](#13-dashboard-recipes)
- [14. Recording and alerting rules](#14-recording-and-alerting-rules)
- [15. Gotchas](#15-gotchas-that-cost-people-days)
- [16. Exercises](#16-exercises)
- [17. One-page summary](#17-the-one-page-summary)

---

## 0. How to use this

Work top to bottom. Each section follows the same rhythm:

1. **What we measure** — the real-world thing.
2. **How the service exposes it** — the code.
3. **What the raw metric looks like** — the text Prometheus scrapes.
4. **Queries** — from trivial to useful.
5. **Mental model** — the sentence to remember.

If you only have 20 minutes: read §5 (data model), §6 (traffic in), §12 (cheat sheet),
§15 (gotchas).

---

## 1. The example system

We build `orders-api`: a small Spring Boot service.

```
   client ──HTTP──▶  orders-api  ──HTTP──▶  payments  (downstream, simulated)
                         │
                         └── internal work queue (in-memory)
```

That gives us all four things you asked to monitor:

| Concern | Where it comes from |
|---|---|
| Inbound traffic | HTTP server metrics (requests, bytes, latency, status) |
| Outbound traffic | HTTP client metrics (calls to `payments`) |
| Uptime / availability | Prometheus' own `up` + JVM start time |
| JVM health | heap, GC, threads, CPU |
| Business truth | orders created, order value, queue depth |

---

## 2. Project setup

### 2.1 `pom.xml` (the only three dependencies that matter)

```xml
<dependencies>
  <dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-web</artifactId>
  </dependency>
  <dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-actuator</artifactId>
  </dependency>
  <!-- this one turns Micrometer into a Prometheus endpoint -->
  <dependency>
    <groupId>io.micrometer</groupId>
    <artifactId>micrometer-registry-prometheus</artifactId>
    <scope>runtime</scope>
  </dependency>
</dependencies>
```

### 2.2 `src/main/resources/application.yml`

```yaml
spring:
  application:
    name: orders-api          # becomes the `application` label on every metric

management:
  endpoints:
    web:
      exposure:
        include: health,info,prometheus
  endpoint:
    prometheus:
      access: read-only
  metrics:
    tags:
      # constant labels glued onto every metric this process emits
      env: dev
      region: eu-central-1
    distribution:
      # WITHOUT this you get only count+sum, no buckets, so no percentiles
      percentiles-histogram:
        http.server.requests: true
        http.client.requests: true
      slo:
        http.server.requests: 50ms,100ms,250ms,500ms,1s,2s,5s
```

> `[UNCERTAIN]` The `management.endpoint.prometheus.access` key replaced the older
> `...enabled` form in recent Spring Boot 3.x releases. If your version rejects it,
> just delete those two lines — the endpoint is on by default once exposed.

### 2.3 `prometheus.yml`

```yaml
global:
  scrape_interval: 15s        # remember this number, it constrains every [range] later
  evaluation_interval: 15s

scrape_configs:
  - job_name: orders-api
    metrics_path: /actuator/prometheus
    static_configs:
      - targets: ['orders-api:8080']
        labels:
          team: checkout       # labels you attach at scrape time, not in code

  - job_name: prometheus       # Prometheus scraping itself — always useful
    static_configs:
      - targets: ['localhost:9090']

rule_files:
  - /etc/prometheus/rules.yml
```

### 2.4 `docker-compose.yml`

```yaml
services:
  orders-api:
    build: .
    ports: ["8080:8080"]

  prometheus:
    image: prom/prometheus:latest
    ports: ["9090:9090"]
    volumes:
      - ./prometheus.yml:/etc/prometheus/prometheus.yml
      - ./rules.yml:/etc/prometheus/rules.yml

  grafana:
    image: grafana/grafana:latest
    ports: ["3000:3000"]
    environment:
      GF_SECURITY_ADMIN_PASSWORD: admin
```

Bring it up, then open `http://localhost:9090/targets`. If your service shows **UP**,
you already have your first metric — see §9.

---

## 3. The service code

### 3.1 Custom metrics — the business ones

```java
@Component
public class OrderMetrics {

    private final MeterRegistry registry;
    private final AtomicInteger queueDepth = new AtomicInteger(0);

    public OrderMetrics(MeterRegistry registry) {
        this.registry = registry;

        // GAUGE: a value that goes up and down. Micrometer holds a weak reference
        // to the object and reads it at scrape time.
        Gauge.builder("orders.queue.depth", queueDepth, AtomicInteger::get)
             .description("Orders waiting to be processed")
             .baseUnit("orders")
             .register(registry);
    }

    // COUNTER: monotonically increasing. Tag with LOW-cardinality values only.
    public void orderCreated(String status, String channel) {
        Counter.builder("orders.created")
               .description("Orders accepted by the API")
               .tag("status", status)      // paid | rejected | pending  -> 3 values
               .tag("channel", channel)    // web | mobile | partner     -> 3 values
               .register(registry)
               .increment();
    }

    // DISTRIBUTION SUMMARY: like a histogram, but for non-time values.
    public void recordOrderValue(double euros) {
        DistributionSummary.builder("order.value")
               .baseUnit("euros")
               .publishPercentileHistogram()   // emits _bucket series
               .register(registry)
               .record(euros);
    }

    // TIMER: histogram of durations.
    public <T> T timePaymentCall(Supplier<T> call) {
        return Timer.builder("payment.gateway.duration")
               .publishPercentileHistogram()
               .register(registry)
               .record(call);
    }

    public void enqueue()  { queueDepth.incrementAndGet(); }
    public void dequeue()  { queueDepth.decrementAndGet(); }
}
```

**Naming rules worth internalising:**

- Micrometer names use dots (`orders.created`); the Prometheus exporter converts them
  to underscores and appends the unit + `_total` for counters →
  `orders_created_total`.
- Put the unit in the name: `_seconds`, `_bytes`, `_euros`. Never `_ms`.
- A counter's name should describe the **thing counted**, not the action:
  `orders_created_total`, not `create_order`.

### 3.2 Byte counters — inbound/outbound traffic volume

```java
@Component
public class TrafficMetricsFilter extends OncePerRequestFilter {

    private final Counter bytesIn, bytesOut;

    public TrafficMetricsFilter(MeterRegistry registry) {
        this.bytesIn  = Counter.builder("http.server.request.bytes")
                               .description("Request body bytes received")
                               .baseUnit("bytes").register(registry);
        this.bytesOut = Counter.builder("http.server.response.bytes")
                               .description("Response body bytes sent")
                               .baseUnit("bytes").register(registry);
    }

    @Override
    protected void doFilterInternal(HttpServletRequest req,
                                    HttpServletResponse res,
                                    FilterChain chain) throws IOException, ServletException {
        var wrapped = new ContentCachingResponseWrapper(res);
        try {
            chain.doFilter(req, wrapped);
        } finally {
            if (req.getContentLengthLong() > 0) bytesIn.increment(req.getContentLengthLong());
            bytesOut.increment(wrapped.getContentSize());
            wrapped.copyBodyToResponse();
        }
    }
}
```

> Deliberately **untagged**. Byte counters tagged by `uri` double your series count for
> information you rarely act on. Add tags only when you have a question they answer.

### 3.3 Controller

```java
@RestController
@RequestMapping("/orders")
public class OrderController {

    private final OrderMetrics metrics;
    private final RestClient payments;   // auto-instrumented by Micrometer

    @PostMapping
    public ResponseEntity<OrderResponse> create(@RequestBody OrderRequest body) {
        metrics.enqueue();
        try {
            var result = metrics.timePaymentCall(() ->
                payments.post().uri("/charge").body(body).retrieve().body(Charge.class));

            metrics.orderCreated(result.approved() ? "paid" : "rejected", body.channel());
            metrics.recordOrderValue(body.amount());
            return ResponseEntity.ok(new OrderResponse(result));
        } finally {
            metrics.dequeue();
        }
    }
}
```

Note what you did **not** write: no HTTP request counter, no latency timer, no JVM code.
Actuator gives you those for free. Custom metrics are for things only your domain knows.

---

## 4. Anatomy of the raw output

`curl localhost:8080/actuator/prometheus` returns plain text:

```
# HELP orders_created_total Orders accepted by the API
# TYPE orders_created_total counter
orders_created_total{application="orders-api",channel="web",env="dev",region="eu-central-1",status="paid"} 4821.0
orders_created_total{application="orders-api",channel="web",env="dev",region="eu-central-1",status="rejected"} 96.0

# HELP jvm_memory_used_bytes
# TYPE jvm_memory_used_bytes gauge
jvm_memory_used_bytes{area="heap",id="G1 Eden Space",...} 3.407872E8

# HELP http_server_requests_seconds
# TYPE http_server_requests_seconds histogram
http_server_requests_seconds_bucket{uri="/orders",method="POST",status="200",le="0.05"} 120.0
http_server_requests_seconds_bucket{uri="/orders",method="POST",status="200",le="0.1"}  431.0
http_server_requests_seconds_bucket{uri="/orders",method="POST",status="200",le="+Inf"} 502.0
http_server_requests_seconds_count{uri="/orders",method="POST",status="200"} 502.0
http_server_requests_seconds_sum{uri="/orders",method="POST",status="200"} 41.7
```

Decode one line:

```
orders_created_total{status="paid", channel="web"}  4821.0
└──── metric name ──┘└──────── labels ───────────┘  └value┘
```

**Metric name + one exact set of label values = one time series.** Prometheus stores a
timestamped number for each series, every 15 s, forever (until retention kicks in).
Adding a label with 1000 possible values creates 1000 series. That is the whole
cardinality problem in one sentence.

Three things about the histogram block, because they trip everyone up:

- `_bucket{le="0.1"} = 431` means *431 requests took **0.1 s or less***. Buckets are
  **cumulative** — each includes everything below it. `le` = "less than or equal".
- `_count` always equals the `+Inf` bucket.
- `_sum` is total seconds spent across all those requests. `sum/count` = the average.

---

## 5. Mental model I — the data model

Four ideas. Everything in PromQL is a combination of them.

**1. Instant vector** — "the current value of every series matching this selector."
```promql
jvm_memory_used_bytes{area="heap"}
```
Returns one number per matching series, at the evaluation timestamp.

**2. Range vector** — "all the samples in a time window." Only produced by `[...]`.
```promql
jvm_memory_used_bytes{area="heap"}[5m]
```
This **cannot be graphed**. It is raw material that functions like `rate()` or
`avg_over_time()` chew on. If Prometheus says *"expected type instant vector"*, you
forgot to wrap a range vector in a function.

**3. Selectors** filter by label:

| Operator | Meaning | Example |
|---|---|---|
| `=` | equals | `{status="200"}` |
| `!=` | not equals | `{status!="200"}` |
| `=~` | regex matches (fully anchored) | `{status=~"5.."}` |
| `!~` | regex doesn't match | `{uri!~"/actuator.*"}` |

**4. Aggregation collapses series**, and `by (...)` says what to keep.
```promql
sum by (status) (rate(http_server_requests_seconds_count[5m]))
```
Read it inside-out, always: *take the per-second rate of each series → add them together
→ but keep one result line per distinct `status`.* Labels not listed in `by` are thrown
away.

`without (instance)` is the inverse: keep everything **except** those labels. Prefer
`without (instance)` when you want to merge replicas but keep their other labels.

---

## 6. Inbound traffic — the queries that matter

The source metric: `http_server_requests_seconds_*`, labels `uri`, `method`, `status`,
`outcome`, `exception`, plus your constant labels.

### 6.1 Request rate ("throughput")

```promql
# requests per second, whole service
sum(rate(http_server_requests_seconds_count{job="orders-api"}[5m]))
```

`rate()` = the odometer→speedometer conversion. It looks at the samples in the window,
handles counter resets (restarts) automatically, and returns **units per second**.

```promql
# which endpoints carry the load
sum by (uri) (rate(http_server_requests_seconds_count[5m]))

# per-minute instead of per-second, for human-readable dashboards
sum(rate(http_server_requests_seconds_count[5m])) * 60

# exact count in the last hour (use increase, not rate, for "how many")
sum(increase(http_server_requests_seconds_count[1h]))
```

`rate()` vs `increase()`: same computation, different unit. `increase(x[1h])` ==
`rate(x[1h]) * 3600`. Use `rate` for graphs, `increase` for "how many happened".

### 6.2 Error rate

Careful — "error rate" means two different things and people mix them up.

```promql
# (a) errors per second — an absolute quantity
sum(rate(http_server_requests_seconds_count{status=~"5.."}[5m]))

# (b) error RATIO — the fraction of traffic failing. This is what SLOs use.
  sum(rate(http_server_requests_seconds_count{status=~"5.."}[5m]))
/
  sum(rate(http_server_requests_seconds_count[5m]))
```

Division works because both sides collapse to a single series with no labels. If you
add `by (uri)` you must add it to **both** sides, or Prometheus matches labels between
them and returns fewer lines than you expect (often zero).

```promql
# error ratio per endpoint, done correctly
  sum by (uri) (rate(http_server_requests_seconds_count{status=~"5.."}[5m]))
/
  sum by (uri) (rate(http_server_requests_seconds_count[5m]))
```

An endpoint with zero traffic disappears from the result rather than showing 0/0 — that
is normal, not a bug.

### 6.3 Latency

```promql
# average latency — cheap, but hides outliers
  sum(rate(http_server_requests_seconds_sum[5m]))
/
  sum(rate(http_server_requests_seconds_count[5m]))

# p95 — 95 of every 100 requests were faster than this
histogram_quantile(
  0.95,
  sum by (le) (rate(http_server_requests_seconds_bucket[5m]))
)

# p95 per endpoint
histogram_quantile(
  0.99,
  sum by (le, uri) (rate(http_server_requests_seconds_bucket[5m]))
)
```

**The `le` rule:** `histogram_quantile` needs the bucket boundaries. If you drop `le`
from `by (...)`, the function has nothing to work with and returns `NaN`. Every
`histogram_quantile` you ever write will contain `by (le, ...)`.

The result is an *estimate* interpolated between bucket edges. With buckets at 0.5 s and
1 s, a p95 of 0.87 s means "somewhere in that bucket" — not a measured value. That is
why you configured explicit SLO buckets in §2.2.

### 6.4 The SLO-friendly alternative

Instead of a percentile, count what met your target:

```promql
# fraction of requests served in under 250 ms
  sum(rate(http_server_requests_seconds_bucket{le="0.25"}[5m]))
/
  sum(rate(http_server_requests_seconds_count[5m]))
```

This is exact (no interpolation), aggregates safely across instances, and reads like a
promise to your users. Prefer it for SLOs; keep percentiles for debugging.

### 6.5 Bytes in / out

```promql
# inbound throughput, bytes per second
rate(http_server_request_bytes_total[5m])

# outbound, in megabits per second (what your network team speaks)
rate(http_server_response_bytes_total[5m]) * 8 / 1e6

# average response size — bytes per request
  rate(http_server_response_bytes_total[5m])
/
  rate(http_server_requests_seconds_count[5m])
```

That last one is a good habit to notice: **rate ÷ rate = per-event average**. Same trick
as `_sum / _count`.

---

## 7. Outbound traffic — your dependencies

`RestClient`/`WebClient`/`RestTemplate` built from the Spring-provided builder emit
`http_client_requests_seconds_*` with labels `client_name`, `uri`, `method`, `status`,
`outcome`.

> `[UNCERTAIN]` Tag names vary slightly across Micrometer versions (`client_name` vs
> `clientName`). Check your own `/actuator/prometheus` output before copying.

```promql
# calls per second to each dependency
sum by (client_name) (rate(http_client_requests_seconds_count[5m]))

# is the dependency failing us?
  sum by (client_name) (rate(http_client_requests_seconds_count{outcome=~"SERVER_ERROR|CLIENT_ERROR"}[5m]))
/
  sum by (client_name) (rate(http_client_requests_seconds_count[5m]))

# p99 of the payment gateway, from your own custom timer
histogram_quantile(0.99, sum by (le) (rate(payment_gateway_duration_seconds_bucket[5m])))

# fan-out: downstream calls per inbound request
  sum(rate(http_client_requests_seconds_count[5m]))
/
  sum(rate(http_server_requests_seconds_count[5m]))
```

That last query is the single most revealing number about a microservice. If it drifts
from 1.0 to 4.0 after a deploy, someone introduced an N+1 call inside a loop.

**Mental model:** inbound metrics tell you how you look to your users; outbound metrics
tell you whose fault it is.

---

## 8. Comparing "in" and "out" — where time goes

```promql
# seconds of downstream wait per second of wall clock
sum(rate(http_client_requests_seconds_sum[5m]))

# what share of your response time is spent waiting on others
  sum(rate(http_client_requests_seconds_sum[5m]))
/
  sum(rate(http_server_requests_seconds_sum[5m]))
```

A value near 0.9 means your service is basically a proxy and optimising your own code is
pointless. Near 0.1 means the latency is yours to fix.

Also worth knowing: `sum(rate(x_seconds_sum[5m]))` has a neat physical meaning —
**"seconds spent per second"**, i.e. the average number of requests in flight
(Little's Law). A value of 12 means roughly 12 requests are being processed at any moment.

---

## 9. Uptime and availability

There are three different "uptimes" and confusing them causes bad alerts.

### 9.1 `up` — can Prometheus reach you

Prometheus generates this itself for every target: `1` if the scrape succeeded, `0` if it
failed. It exists even when your process is dead.

```promql
up{job="orders-api"}                        # 1 or 0, per instance
count(up{job="orders-api"} == 1)            # healthy instances right now
avg_over_time(up{job="orders-api"}[30d])    # availability ratio, e.g. 0.9993
```

`avg_over_time(up[30d])` is the closest thing to "three nines" you get for free — it is
the mean of a series of 1s and 0s, which is just "fraction of time it was up".

### 9.2 `process_uptime_seconds` — how long the JVM has been alive

```promql
process_uptime_seconds{job="orders-api"}          # seconds since JVM start
process_uptime_seconds / 3600                     # hours
time() - process_start_time_seconds               # same thing, computed from the clock
```

### 9.3 Restart detection

```promql
# did the process restart in the last hour? (start time changed)
changes(process_start_time_seconds[1h]) > 0

# crash-looping: more than 3 restarts in 30 minutes
changes(process_start_time_seconds[30m]) > 3

# equivalent via counter resets
resets(process_uptime_seconds[1h]) > 0
```

### 9.4 The target vanished entirely

If a target is removed from service discovery, `up` stops existing — an alert on
`up == 0` will never fire. Use:

```promql
absent(up{job="orders-api"})                       # 1 if NO series match at all
absent_over_time(up{job="orders-api"}[10m])        # gone for 10 minutes
```

### 9.5 Health as a metric

Actuator exposes readiness/liveness as gauges when enabled:

```promql
# 1 = UP, 0 = DOWN  (values: UNKNOWN=0, UP=1, DOWN=2, OUT_OF_SERVICE=3 in some versions)
health_status{job="orders-api"}
```

> `[UNCERTAIN]` The exact metric name and encoding for Actuator health-as-metric differs
> between Boot versions and requires extra configuration. Verify against your endpoint;
> for alerting, `up` plus a real dependency check is more reliable.

**Mental model:** `up` = *is the door open*. `process_uptime_seconds` = *how long since
we opened it*. `health_status` = *is anyone actually working inside*. All three are
different failures.

---

## 10. JVM metrics

These arrive automatically. The names are stable and worth memorising.

### 10.1 Heap

```promql
# heap in use, per instance (sum across Eden/Survivor/Old)
sum by (instance) (jvm_memory_used_bytes{area="heap"})

# heap utilisation as a fraction — note the `> 0` guard
  sum by (instance) (jvm_memory_used_bytes{area="heap"})
/
  sum by (instance) (jvm_memory_max_bytes{area="heap"} > 0)

# per memory pool — where the pressure actually is
jvm_memory_used_bytes{area="heap", id=~".*Old Gen.*"}
```

The `> 0` filter matters: some pools report `max = -1` (unbounded), which poisons the
division.

**Do not alert on raw heap usage.** A healthy JVM sawtooths up to near-max and then GCs.
High heap is normal; heap that stays high *after* GC is the problem — see 10.3.

### 10.2 Garbage collection

```promql
# GC pauses per second
sum by (instance) (rate(jvm_gc_pause_seconds_count[5m]))

# THE key GC metric: seconds of pause per second of wall clock
sum by (instance) (rate(jvm_gc_pause_seconds_sum[5m]))

# as a percentage of time spent stopped
sum by (instance) (rate(jvm_gc_pause_seconds_sum[5m])) * 100

# worst single pause recently
max_over_time(jvm_gc_pause_seconds_max[5m])

# allocation pressure, bytes/sec
rate(jvm_gc_memory_allocated_bytes_total[5m])
```

The second query is the one to put on your dashboard. It is dimensionless
(seconds ÷ seconds) and reads directly as **"fraction of time this JVM was frozen"**.
Below 0.01 (1 %) is fine; above 0.05 you are burning a twentieth of your capacity on GC;
above 0.2 the service is in trouble.

### 10.3 Memory leak detection

```promql
# is old-gen occupancy trending upward over the last 6 hours?
deriv(jvm_memory_used_bytes{area="heap", id=~".*Old Gen.*"}[6h]) > 0

# minimum old-gen in the window = the level GC cannot reclaim
min_over_time(jvm_memory_used_bytes{id=~".*Old Gen.*"}[1h])
```

`deriv()` fits a straight line through the samples and returns its slope (units per
second). Positive slope on the *post-GC floor* over hours = leak. `deriv` is for gauges
only — never use it on a counter.

### 10.4 Threads and CPU

```promql
jvm_threads_live_threads                              # current thread count
jvm_threads_states_threads{state="blocked"}           # contention smell
jvm_threads_states_threads{state="waiting"}
process_cpu_usage                                     # 0..1, this JVM
system_cpu_usage                                      # 0..1, whole machine
avg_over_time(process_cpu_usage[10m]) * 100           # smoothed %

# threads climbing steadily = leak in a pool
deriv(jvm_threads_live_threads[1h]) > 0.01
```

### 10.5 Everything else you get free

```promql
jvm_classes_loaded_classes
jvm_buffer_memory_used_bytes{id="direct"}      # off-heap / NIO
process_files_open_files / process_files_max_files   # fd exhaustion
logback_events_total{level="error"}            # error log rate, surprisingly useful
```

```promql
# error-log spike detection
sum(rate(logback_events_total{level="error"}[5m])) > 1
```

---

## 11. Custom business metrics

```promql
# orders per hour by outcome
sum by (status) (rate(orders_created_total[5m])) * 3600

# rejection ratio
  sum(rate(orders_created_total{status="rejected"}[15m]))
/
  sum(rate(orders_created_total[15m]))

# revenue rate, euros per minute
sum(rate(order_value_euros_sum[5m])) * 60

# average order value
  sum(rate(order_value_euros_sum[5m]))
/
  sum(rate(order_value_euros_count[5m]))

# median order value (p50) from the distribution summary
histogram_quantile(0.5, sum by (le) (rate(order_value_euros_bucket[5m])))

# queue depth right now, and its trend
orders_queue_depth
deriv(orders_queue_depth[30m])        # >0 means you are falling behind

# today vs the same time last week
  sum(rate(orders_created_total{status="paid"}[1h]))
/
  sum(rate(orders_created_total{status="paid"}[1h] offset 7d))
```

`offset 7d` shifts the whole evaluation back in time. Comparing to last week is far more
robust than a fixed threshold, because it survives daily and weekly seasonality.

**Mental model:** technical metrics tell you the system is broken. Business metrics tell
you it *matters*. A deploy that keeps p99 flat but drops `orders_created_total` by 30 %
is a worse outage than one that spikes latency.

---

## 12. Mental model II — the PromQL cheat sheet

### Functions on counters (always wrap in `rate`/`increase`)

| Function | Returns | Use for |
|---|---|---|
| `rate(c[5m])` | per-second average | graphs, alerts |
| `irate(c[5m])` | per-second from last 2 samples | spiky short-term debugging only |
| `increase(c[1h])` | total in window | "how many happened" |
| `resets(c[1h])` | number of counter resets | restart detection |

### Functions on gauges

| Function | Returns |
|---|---|
| `avg_over_time(g[5m])` | mean across the window (smoothing) |
| `max_over_time` / `min_over_time` | peak / trough |
| `deriv(g[1h])` | slope, units per second |
| `predict_linear(g[1h], 4*3600)` | extrapolated value 4 h from now |
| `changes(g[1h])` | how often the value changed |
| `delta(g[1h])` | difference between first and last |

```promql
# classic disk-fill alert, adapted to heap
predict_linear(jvm_memory_used_bytes{area="heap"}[1h], 4*3600)
  > jvm_memory_max_bytes{area="heap"}
```

### Aggregations

`sum`, `avg`, `min`, `max`, `count`, `stddev`, `topk(n, …)`, `bottomk(n, …)`,
`quantile(0.9, …)`, `count_values`.

```promql
topk(5, sum by (uri) (rate(http_server_requests_seconds_count[5m])))
```

### Ordering rule

**Aggregate outside, rate inside. Always.**

```promql
sum(rate(x[5m]))     ✅ correct
rate(sum(x)[5m:])    ❌ wrong — a restart on one instance corrupts the whole sum
```
`rate()` needs to see each individual counter to detect its resets. Once you `sum` first,
a single pod restarting looks like a giant negative jump.

---

## 13. Dashboard recipes

### RED (for services — what users feel)

```promql
# Rate
sum(rate(http_server_requests_seconds_count{job="orders-api"}[5m]))
# Errors
sum(rate(http_server_requests_seconds_count{job="orders-api",status=~"5.."}[5m]))
  / sum(rate(http_server_requests_seconds_count{job="orders-api"}[5m]))
# Duration
histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket{job="orders-api"}[5m])))
```

### USE (for resources — what's constrained)

```promql
# Utilisation
avg by (instance) (process_cpu_usage)
sum by (instance) (jvm_memory_used_bytes{area="heap"}) / sum by (instance) (jvm_memory_max_bytes{area="heap"} > 0)
# Saturation
orders_queue_depth
jvm_threads_states_threads{state="blocked"}
sum by (instance) (rate(jvm_gc_pause_seconds_sum[5m]))
# Errors
sum(rate(logback_events_total{level="error"}[5m]))
```

Panel order that matches how you actually debug: **traffic → errors → latency → saturation
→ dependencies → JVM.** Start with "did something change for users", end with "why".

---

## 14. Recording and alerting rules

`rules.yml`:

```yaml
groups:
  - name: orders-api-recording
    interval: 30s
    rules:
      # precompute expensive expressions; dashboards then query one cheap series
      - record: job:http_requests:rate5m
        expr: sum by (job) (rate(http_server_requests_seconds_count[5m]))

      - record: job:http_errors:ratio5m
        expr: |
            sum by (job) (rate(http_server_requests_seconds_count{status=~"5.."}[5m]))
          /
            sum by (job) (rate(http_server_requests_seconds_count[5m]))

  - name: orders-api-alerts
    rules:
      - alert: InstanceDown
        expr: up{job="orders-api"} == 0
        for: 2m
        labels: {severity: critical}
        annotations:
          summary: "{{ $labels.instance }} unreachable for 2 minutes"

      - alert: TargetMissing
        expr: absent_over_time(up{job="orders-api"}[10m])
        for: 0m
        labels: {severity: critical}

      - alert: CrashLooping
        expr: changes(process_start_time_seconds{job="orders-api"}[30m]) > 3
        for: 0m
        labels: {severity: critical}

      - alert: HighErrorRatio
        expr: job:http_errors:ratio5m > 0.05
        for: 5m
        labels: {severity: warning}
        annotations:
          summary: "{{ $value | humanizePercentage }} of requests failing"

      - alert: SlowResponses
        expr: |
          histogram_quantile(0.95,
            sum by (le, job) (rate(http_server_requests_seconds_bucket[5m]))
          ) > 1
        for: 10m
        labels: {severity: warning}

      - alert: GCThrashing
        expr: sum by (instance) (rate(jvm_gc_pause_seconds_sum[5m])) > 0.1
        for: 10m
        annotations:
          summary: "JVM spending >10% of wall clock in GC pauses"

      - alert: HeapExhaustionPredicted
        expr: |
          predict_linear(jvm_memory_used_bytes{area="heap"}[1h], 4*3600)
            > jvm_memory_max_bytes{area="heap"}
        for: 15m

      - alert: TrafficStopped
        expr: sum(rate(http_server_requests_seconds_count{job="orders-api"}[10m])) == 0
        for: 10m
        annotations:
          summary: "No inbound requests — check upstream routing"
```

The `for:` clause is your best friend. It requires the condition to hold continuously
before firing, which eliminates almost all flapping. Rule of thumb: `for` ≥ 2× the range
window's noisiness, and never less than 2 scrape intervals.

---

## 15. Gotchas that cost people days

1. **`rate()` on a gauge is meaningless.** Gauges go down legitimately; `rate` interprets
   every decrease as a counter reset. Use `deriv()` or `delta()` instead.

2. **The range window must cover ≥ 4 samples.** With a 15 s scrape interval, `[15s]` or
   `[30s]` gives empty or wildly noisy results. `[1m]` is the floor; `[5m]` is the
   default you should reach for.

3. **`rate` smooths and delays.** A spike lasting 20 s inside a `[5m]` window is averaged
   down by 15×. If you need to see spikes, shorten the window or use `max_over_time` on a
   recording rule.

4. **Cardinality kills.** Never put user IDs, order IDs, URLs with path parameters, email
   addresses, or raw exception messages in labels. `uri="/orders/{id}"` (templated) is
   fine; `uri="/orders/48812"` will create a million series and take Prometheus down.
   Series count ≈ product of all label value counts, per metric.

5. **Division silently returns nothing** when labels on both sides don't match. If a
   ratio query is empty, check that both `sum by (...)` clauses are identical.

6. **Missing ≠ zero.** A counter that never incremented is often absent, not 0. Use
   `or vector(0)` when you need a floor:
   `sum(rate(orders_created_total{status="rejected"}[5m])) or vector(0)`.

7. **`histogram_quantile` on already-averaged data is garbage.** Never `avg` buckets;
   always `sum` them, and always keep `le`.

8. **You cannot average percentiles.** `avg(p95_per_instance)` is not the fleet p95.
   Aggregate the buckets, then compute the quantile once.

9. **Counter names end in `_total` (Prometheus convention) but Micrometer timers'
   `_count` does not.** `http_server_requests_seconds_count` *is* a counter despite the
   name. Judge by `# TYPE`, not the suffix.

10. **Staleness:** if a series stops being reported, Prometheus marks it stale after ~5
    minutes and it vanishes from instant queries. Alerts on `metric > x` therefore stop
    firing when the metric disappears — pair them with `absent()`.

---

## 16. Exercises

Try these against your running stack before reading the answers.

1. What fraction of requests to `/orders` completed within 100 ms in the last 15 min?
2. Which single endpoint contributes the most total *time* (not requests)?
3. Has any instance restarted today?
4. Is the queue growing or shrinking over the last half hour?
5. How much of the request latency is downstream wait?

<details>
<summary>Answers</summary>

```promql
# 1
  sum(rate(http_server_requests_seconds_bucket{uri="/orders", le="0.1"}[15m]))
/ sum(rate(http_server_requests_seconds_count{uri="/orders"}[15m]))

# 2  — _sum is total seconds, so this ranks by time consumed, not popularity
topk(1, sum by (uri) (rate(http_server_requests_seconds_sum[15m])))

# 3
changes(process_start_time_seconds[24h]) > 0

# 4
deriv(orders_queue_depth[30m])

# 5
  sum(rate(http_client_requests_seconds_sum[5m]))
/ sum(rate(http_server_requests_seconds_sum[5m]))
```
</details>

---

## 17. The one-page summary

- A **time series** = metric name + exact label set. Labels multiply series; keep them few
  and low-cardinality.
- **Counter** → always `rate()` or `increase()`. **Gauge** → read directly, or `deriv` /
  `*_over_time`. **Histogram** → `_bucket` for percentiles, `_sum/_count` for averages.
- Read queries **inside-out**: selector → range → function → aggregation.
- **Aggregate outside, rate inside.** `sum(rate(x[5m]))`, never the reverse.
- `histogram_quantile` always carries `by (le, …)`.
- `rate ÷ rate` = per-event average. `sum(rate(x_sum[5m]))` = concurrency.
- Ratios need identical `by (...)` on both sides.
- `up` = reachable. `process_uptime_seconds` = how long. `absent()` = gone entirely.
- For JVM, the single best number is `rate(jvm_gc_pause_seconds_sum[5m])` — the fraction
  of time the process was frozen.
- Alert on **symptoms users feel** (error ratio, latency, traffic stopped), not on
  causes (heap %, thread count). Causes belong on dashboards.
