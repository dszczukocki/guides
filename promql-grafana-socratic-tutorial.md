# Prometheus (PromQL) + Grafana: A Socratic Tutorial

> How to use this: don't just read it. Each **🤔 Think** box is a question to pause on *before* you read the paragraph after it. Try to answer out loud. The answer is usually right below, but the guess you make first is where the learning happens. Type the queries into a real Prometheus/Grafana if you can — reading queries is like reading sheet music without playing.

---

## Contents

- [0 One idea](#part-0--the-one-idea-everything-hangs-on)
- [1 Metric types](#part-1--the-four-metric-types)
  - [Counter](#counter) · [Gauge](#gauge) · [Histogram](#histogram) · [Summary](#summary)
- [2 Selecting series](#part-2--selecting-series-instant-vectors--range-vectors)
  - [Instant vector](#instant-vector) · [Range vector](#range-vector) · [Modifiers](#two-modifiers-worth-knowing)
- [3 rate()](#part-3--rate-the-most-important-function)
  - [rate vs irate vs increase](#rate-vs-irate-vs-increase)
- [4 Aggregation](#part-4--aggregation-collapsing-the-family)
  - [Order-of-operations trap](#the-order-of-operations-trap)
- [5 Histogram percentiles](#part-5--percentiles-from-histograms)
- [6 Operators & matching](#part-6--operators-and-vector-matching)
  - [Arithmetic](#arithmetic-and-comparison) · [Set ops](#set-operators) · [Ratio problem](#vector-matching-the-ratio-problem)
- [7 Recipes (RED/USE)](#part-7--recipes-worth-memorizing-red--use)
- [8 Recording rules](#part-8--recording-rules-a-best-practice-aside)
- [Grafana](#grafana-turning-queries-into-graphs)
  - [9 Panels](#part-9--choosing-the-right-panel)
  - [10 Top graphs](#part-10--the-top-useful-graphs-copy-paste-starting-points)
  - [11 Variables](#part-11--variables-templating-one-dashboard-every-service)
  - [12 Transformations](#part-12--transformations-post-query-shaping)
- [13 Gotchas](#part-13--gotchas-checklist-the-stuff-that-bites-everyone)
- [Closing challenges](#closing-challenges)

---

## Part 0 — The one idea everything hangs on

Before syntax, one mental model. Get this and PromQL stops feeling like magic.

**🤔 Think:** When Prometheus scrapes your app every 15 seconds, what is it actually storing? A number? A row in a table? Something else?

It stores **time series**. A time series is a stream of `(timestamp, float value)` samples, and each stream is *named* not by a string but by a **metric name plus a set of labels**:

```
http_requests_total{method="GET", handler="/login", status="200"}
```

That whole thing — name **and** every label — is the unique identity of one series. Change one label value and it's a *different* series.

**🤔 Think:** If your app exposes `http_requests_total` with a `method` label (5 values) and a `status` label (10 values), roughly how many distinct time series is that one metric?

Up to 5 × 10 = 50 series. This multiplication is called **cardinality**, and it's the single biggest thing that wrecks Prometheus performance. Every unique label combination is a new series to store forever. So the golden rule: **never put unbounded values in labels** — no user IDs, no email addresses, no raw URLs with IDs in them, no request UUIDs. Bounded, small sets only.

Hold onto this: *a metric is a family of series, and labels are how you slice that family.* PromQL is almost entirely "select some series, then do math across them."

---

## Part 1 — The four metric types

You can't write good queries until you know what *kind* of number you're looking at. There are four types, but really two that matter most.

### Counter
A number that **only ever goes up**, resetting to 0 only when the process restarts. Examples: total requests served, total bytes sent, total errors.

**🤔 Think:** A counter reads `40000`. Is that a useful number to graph directly? What does "40000 total requests since the process started three weeks ago" actually tell you about *right now*?

Almost nothing. The raw value of a counter is nearly useless. What you want is the **rate of change** — "how many requests per second are we handling *now*." We'll get there in Part 3, and it's the most important thing in the whole tutorial.

### Gauge
A number that can go **up or down**. Current memory in use, temperature, queue depth, number of active connections.

**🤔 Think:** For a gauge like `memory_in_use_bytes`, is the raw current value useful to graph directly? How is that different from the counter case?

Yes — gauges are meaningful as-is. "Right now we're using 4.2 GB" is a real answer. You graph gauges more or less directly (maybe smoothed); you almost never graph counters directly.

### Histogram
Samples observations (like request durations) into pre-defined **buckets**, and exposes several series under the hood:
- `..._bucket{le="0.1"}` — count of observations ≤ 0.1s (cumulative)
- `..._bucket{le="0.5"}`, `le="1"`, ... `le="+Inf"`
- `..._sum` — sum of all observed values
- `..._count` — total number of observations

The `le` label means "less than or equal." Buckets are **cumulative**: `le="1"` includes everything in `le="0.5"`.

**🤔 Think:** Why go to all this trouble with buckets instead of just recording every single request duration? What does the bucket structure let you compute cheaply that a giant list of raw durations wouldn't?

Percentiles across your whole fleet, cheaply and aggregatably. Because buckets are just counters, you can *add buckets from ten servers together* and still compute a p95 for the combined traffic. That aggregatability is the killer feature — and it's exactly what a summary can't do.

### Summary
Like a histogram but computes selected quantiles (e.g. p50, p99) **on the client at scrape time**, exposed as `{quantile="0.99"}`.

**🤔 Think:** You have 10 servers, each exposing a summary with a pre-computed p99 latency. Can you combine them into a single fleet-wide p99? Why or why not?

**No — and this is the crucial trap.** You cannot average or add percentiles. The average of ten p99s is not the fleet p99. Summaries give you accurate per-instance quantiles but you're stuck with them per-instance. Histograms let you aggregate first, then compute the quantile. **Default to histograms** unless you have a specific reason not to.

---

## Part 2 — Selecting series (instant vectors & range vectors)

### Instant vector
The simplest query is just a metric name:

```promql
http_requests_total
```

This returns an **instant vector**: *every* matching series, each with its single most recent value at the query time. Filter it with label matchers in `{}`:

```promql
http_requests_total{status="500"}                 # exact match
http_requests_total{status!="200"}                # not equal
http_requests_total{status=~"5.."}                # regex match  (all 5xx)
http_requests_total{handler!~"/health|/metrics"}  # regex not-match
```

Four matchers: `=`, `!=`, `=~`, `!~`. Regexes are RE2 and are **fully anchored** — `status=~"5.."` must match the entire value, as if you wrote `^5..$`.

**🤔 Think:** You want all requests *except* health checks and metrics scrapes. Which matcher, and what's a subtle risk if you list handler paths that share prefixes?

`handler!~"/health|/metrics"`. The subtlety: because matching is anchored, `/health` won't accidentally also exclude `/healthcheck` — anchoring protects you here. But if you *wanted* prefix behavior you'd need `/health.*`. Anchoring is a feature; just remember it's on.

### Range vector
Add a duration in `[]` and you get a **range vector** — not one value per series, but *all the samples in a time window*:

```promql
http_requests_total[5m]     # every sample from the last 5 minutes
```

**🤔 Think:** If you type `http_requests_total[5m]` into Grafana as a graph query, it errors. Why? What is a range vector *for* if you can't graph it directly?

A graph needs one value per point in time, but a range vector hands back a whole clump of samples per point. Range vectors are **raw material for functions** — you feed them into `rate()`, `increase()`, `avg_over_time()`, etc., which crunch the clump down to a single number. You rarely use a range vector except as a function argument.

### Two modifiers worth knowing
- `offset 1h` — shift the lookback into the past: `http_requests_total offset 1h` (great for week-over-week comparisons).
- `@ <timestamp>` — evaluate at a fixed moment: `foo @ end()`.

---

## Part 3 — `rate()`: the most important function

This is the heart of practical PromQL. Take your time here.

```promql
rate(http_requests_total[5m])
```

This says: over each series' last-5-minutes window, compute the **per-second average rate of increase**. It turns an ever-climbing counter into "requests per second, right now."

**🤔 Think:** A counter can reset to 0 when the process restarts (deploy, crash). If you computed rate naively as `(last - first) / seconds`, a restart mid-window would produce a huge *negative* number. How do you suppose `rate()` handles that?

`rate()` (and `increase()` and `irate()`) automatically **detect counter resets** and correct for them, treating a drop as "it went up then reset." This is exactly why you must only ever use `rate()` on counters — feed it a gauge and the reset-correction logic produces nonsense.

### rate vs irate vs increase

- `rate(v[5m])` — per-second rate averaged over the whole window. **Smooth.** Use this for graphs and alerts, almost always.
- `irate(v[5m])` — per-second rate using only the **last two** samples. Very responsive, very spiky. Good for zooming into fast-moving detail, bad for alerting (too jittery).
- `increase(v[5m])` — total increase over the window (essentially `rate × window-seconds`). Use when you want a *count* — "how many errors in the last hour" — rather than a per-second rate.

**🤔 Think:** Your scrape interval is 15s. Someone writes `rate(http_requests_total[15s])`. Why might this graph look broken or full of gaps?

`rate()` needs at least **two** samples in the window to compute anything. A 15s window with 15s scrapes might catch only one sample (or zero, with any jitter), giving gaps. Rule of thumb: **the range should be at least 4× your scrape interval.** With 15s scrapes, `[1m]` is a safe floor; `[5m]` is a comfortable, smooth default.

> **Grafana tip you'll want later:** instead of hardcoding `[5m]`, use `rate(http_requests_total[$__rate_interval])`. `$__rate_interval` is a Grafana macro that picks a window guaranteed to contain enough samples for the current zoom level and scrape interval. It quietly fixes the "gaps when zoomed in" problem. Prefer it in dashboards.

---

## Part 4 — Aggregation: collapsing the family

`rate(http_requests_total[5m])` still returns *one series per label combination* — potentially dozens of lines. Usually you want to combine them.

```promql
sum(rate(http_requests_total[5m]))                    # total across everything
sum by (status) (rate(http_requests_total[5m]))       # one line per status
sum without (instance) (rate(http_requests_total[5m])) # collapse only instance
```

Aggregation operators: `sum`, `avg`, `min`, `max`, `count`, `stddev`, `topk`, `bottomk`, `quantile`, `group`, `count_values`.

**🤔 Think:** What's the difference in intent between `by (status)` and `without (instance)`? When would you reach for `without` instead of `by`?

`by (status)` keeps *only* the `status` label and throws away everything else. `without (instance)` keeps *everything except* `instance`. Reach for `without` when a metric has many labels you want to preserve and just one or two you want to merge over (like collapsing across servers while keeping method, handler, status). It's future-proof: add a new label and `without` keeps it automatically.

**🤔 Think:** You want the 5 noisiest endpoints by request rate. `sum(rate(...)) by (handler)` gives you all of them. What wraps around it?

```promql
topk(5, sum by (handler) (rate(http_requests_total[5m])))
```

`topk` / `bottomk` are your "show me the worst offenders" tools.

### The order-of-operations trap

**🤔 Think:** These two look similar. Are they the same? `sum(rate(x[5m]))` vs `rate(sum(x)[5m])` — is the second even legal?

The second is **illegal** — `sum(x)` returns an instant vector, and you can't put `[5m]` on an instant vector (you can only range-select a raw series). More generally: **rate first, then sum. Always.** You compute the rate on each raw counter (so reset-correction works per series) and *then* add the rates. Summing counters first would blend independent resets into garbage. Memorize: **`sum(rate(...))`, never `rate(sum(...))`.**

---

## Part 5 — Percentiles from histograms

Here's the histogram payoff. To get the 95th-percentile latency:

```promql
histogram_quantile(
  0.95,
  sum by (le) (rate(http_request_duration_seconds_bucket[5m]))
)
```

Read it inside-out: `rate(..._bucket[5m])` turns each cumulative bucket counter into a per-second rate → `sum by (le)` adds those bucket-rates across all instances **while keeping the `le` label** → `histogram_quantile(0.95, ...)` interpolates the 95th percentile from the bucketed distribution.

**🤔 Think:** Why is `by (le)` non-negotiable here? What breaks if you write `sum(rate(..._bucket[5m]))` and drop the `le`?

`histogram_quantile` reconstructs the distribution *from* the `le` buckets. Strip `le` and you've thrown away the shape of the distribution — the function has nothing to interpolate over and returns nonsense (or `NaN`). The mantra: **always `sum by (le)` for histograms.** If you also want per-endpoint percentiles, keep more labels: `sum by (le, handler)`.

**🤔 Think:** Your p99 reads `+Inf` or is pinned at your largest bucket boundary. Your buckets top out at `le="1"` (1 second). What's wrong, and what does that tell you?

Your slowest requests are slower than your biggest bucket, so the function can't place the 99th percentile — it can only say "≥ 1s." **Your buckets are mis-configured for your real latency.** Histogram accuracy is entirely limited by bucket boundaries; pick buckets that straddle the latencies you actually care about (e.g. add `le="2.5"`, `le="5"`, `le="10"`). This is the most common histogram mistake in the wild.

---

## Part 6 — Operators and vector matching

### Arithmetic and comparison
You can do math between vectors and scalars:

```promql
node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes * 100   # % available
rate(http_requests_total[5m]) > 100                                 # filter: only series above 100/s
rate(http_requests_total[5m]) > bool 100                            # return 1/0 instead of filtering
```

**🤔 Think:** What's the difference between `x > 100` and `x > bool 100`? When do you want each?

`x > 100` **filters** — it returns only the series currently above 100, dropping the rest. `x > bool 100` **transforms** — every series stays, but its value becomes `1` (true) or `0` (false). Use plain `>` for alerting ("fire when any series exceeds") and `> bool` when you want a 0/1 timeline to graph or sum (e.g. "how many instances are over threshold": `sum(x > bool 100)`).

### Set operators
`and`, `or`, `unless` match on *labels*, not values:
```promql
up == 1 unless on(instance) maintenance_mode == 1   # instances that are up AND not in maintenance
```

### Vector matching: the ratio problem
Say you want **error ratio** = 5xx rate ÷ total rate.

```promql
sum(rate(http_requests_total{status=~"5.."}[5m]))
  /
sum(rate(http_requests_total[5m]))
```

Because both sides aggregate down to a single label-less number, they match cleanly. But now suppose you want the ratio **per handler**:

```promql
  sum by (handler) (rate(http_requests_total{status=~"5.."}[5m]))
/
  sum by (handler) (rate(http_requests_total[5m]))
```

**🤔 Think:** For division between two vectors to work, PromQL matches series by their label sets. What must be true of the labels on both sides for this per-handler division to pair up correctly? What happens to a handler that has traffic but zero 5xx?

Both sides must expose the **same label set** (`handler`) so each numerator series finds its matching denominator series. A handler with traffic but no errors simply **won't exist** on the numerator side — so it drops out of the result entirely rather than showing `0`. That's a real gotcha: absent-because-zero looks the same as absent-because-no-data. (Fixes exist with `or vector(0)` tricks, but recognizing the trap is the first step.)

When label sets *aren't* identical, you steer matching explicitly:
- `on(handler)` / `ignoring(status)` — which labels to match on.
- `group_left` / `group_right` — for many-to-one joins (e.g. attaching a single `version` info-metric onto many series). This is the advanced end; reach for it when joining a `..._info` metric onto real metrics.

---

## Part 7 — Recipes worth memorizing (RED / USE)

Two frameworks generate 80% of the dashboards you'll ever build.

**RED** — for *request-driven services* (APIs, web apps): **R**ate, **E**rrors, **D**uration.
**USE** — for *resources* (CPU, memory, disk, queues): **U**tilization, **S**aturation, **E**rrors.

**🤔 Think:** Before reading on — for a web API, what three queries would give you the RED picture? Try writing them from memory using what's above.

```promql
# R — request rate (per second), split by handler
sum by (handler) (rate(http_requests_total[$__rate_interval]))

# E — error ratio (5xx as a fraction of all requests)
  sum(rate(http_requests_total{status=~"5.."}[$__rate_interval]))
/
  sum(rate(http_requests_total[$__rate_interval]))

# D — p50 / p95 / p99 latency
histogram_quantile(0.95,
  sum by (le) (rate(http_request_duration_seconds_bucket[$__rate_interval])))
```

USE examples (node metrics):
```promql
# Utilization — CPU busy fraction (1 minus the idle rate)
1 - avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[$__rate_interval]))

# Utilization — memory used fraction
1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes

# Saturation — run-queue / load relative to CPUs
node_load1 / count by (instance) (node_cpu_seconds_total{mode="idle"})

# Errors — disk or NIC error rates
rate(node_network_receive_errs_total[$__rate_interval])
```

**🤔 Think:** Notice the CPU query uses `mode="idle"` and subtracts from 1, rather than summing all the busy modes. Why is "measure idle, invert it" often cleaner than "add up user+system+iowait+irq+..."?

Idle is a *single* mode, while "busy" is a half-dozen modes that can change between kernel versions. Measuring the one thing you can name reliably (idle) and inverting is robust to modes you forgot or that get added later. A nice general PromQL instinct: **measure the small, stable thing and derive the rest.**

---

## Part 8 — Recording rules (a best-practice aside)

If a query is expensive (big histograms, many instances) or you reuse it on many dashboards, precompute it with a **recording rule** so Prometheus evaluates it on a schedule and stores the result as a new metric:

```yaml
groups:
  - name: http_slos
    rules:
      - record: job:http_request_error_ratio:rate5m
        expr: |
          sum by (job) (rate(http_requests_total{status=~"5.."}[5m]))
          /
          sum by (job) (rate(http_requests_total[5m]))
```

**🤔 Think:** Beyond speed, what's a *consistency* benefit of everyone querying `job:http_request_error_ratio:rate5m` instead of each dashboard hand-rolling the ratio?

Everyone gets the **same definition** of "error ratio." No dashboard secretly using `[1m]` while another uses `[10m]`, no one forgetting to exclude 4xx. The recording rule becomes the single source of truth. (The `level:metric:operation` naming convention above — `job:...:rate5m` — is the community standard; it encodes the aggregation level, the metric, and what was done to it.)

---

# Grafana: turning queries into graphs

You now have queries. Grafana is where they become panels. A **dashboard** holds **panels**; each panel runs one or more queries against a **data source** (your Prometheus) and renders them.

## Part 9 — Choosing the right panel

**🤔 Think:** You have three numbers to show: (a) requests-per-second over time, (b) current error ratio as one big number with red/green coloring, (c) the distribution of request latencies over time. Before reading, guess which panel type fits each.

- **Time series** — the default workhorse. Anything that changes over time and has one-value-per-timestamp: request rate, latency lines, CPU. → fits **(a)**.
- **Stat** — one big number, optional sparkline, threshold coloring. Great for "current error ratio," "requests/sec right now," SLO %. → fits **(b)**.
- **Gauge / Bar gauge** — a value shown against a min/max with threshold bands. Good for "disk 78% full."
- **Heatmap** — buckets over time, color = density. The *right* way to visualize a histogram's full latency distribution rather than just a couple of percentile lines. → fits **(c)**.
- **Table** — best with **instant** queries; one row per series. "Top 10 endpoints right now," inventory-style views.
- **Bar chart / Pie** — categorical breakdowns at a moment (use sparingly; pies hide trends).

**🤔 Think:** Latency is often shown as three lines (p50/p95/p99) on a time series panel. What does a **heatmap** of the same histogram show you that three percentile lines *hide*?

Multi-modality and shape. Three lines can't reveal that your latency is actually *two clusters* — a fast group and a slow group — that happen to average out. A heatmap shows the whole distribution's silhouette over time, so a bimodal pattern (say, cache hits vs. misses) becomes visible. Percentile lines summarize; heatmaps reveal.

## Part 10 — The top useful graphs (copy-paste starting points)

Set these up and you've covered most day-one observability. For each: the query, the panel type, and the settings that matter.

### 1. Request rate (Time series)
```promql
sum by (handler) (rate(http_requests_total[$__rate_interval]))
```
- **Legend:** `{{handler}}` (so lines are named by endpoint, not by the full label soup).
- **Unit:** `reqps` (requests/sec) or "short."
- **Stacking:** optional — stack to see total volume, unstack to compare endpoints.

### 2. Error ratio (Stat — big number)
```promql
sum(rate(http_requests_total{status=~"5.."}[$__rate_interval]))
/
sum(rate(http_requests_total[$__rate_interval]))
```
- **Unit:** `percentunit` (Grafana multiplies 0–1 by 100 and adds `%`).
- **Thresholds:** green < 0.01, orange < 0.05, red ≥ 0.05 (tune to your SLO).

### 3. Latency percentiles (Time series)
Add three queries in one panel:
```promql
histogram_quantile(0.50, sum by (le) (rate(http_request_duration_seconds_bucket[$__rate_interval])))
histogram_quantile(0.95, sum by (le) (rate(http_request_duration_seconds_bucket[$__rate_interval])))
histogram_quantile(0.99, sum by (le) (rate(http_request_duration_seconds_bucket[$__rate_interval])))
```
- **Legend** per query: `p50`, `p95`, `p99`.
- **Unit:** `s` (seconds) — Grafana auto-scales to ms/µs.

### 4. Latency distribution (Heatmap)
```promql
sum by (le) (rate(http_request_duration_seconds_bucket[$__rate_interval]))
```
- **Format:** set the query's *Format* to **Heatmap**.
- **Calculate from data source:** off — you're feeding pre-bucketed data.

### 5. CPU utilization (Time series)
```promql
1 - avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[$__rate_interval]))
```
- **Unit:** `percentunit`. **Legend:** `{{instance}}`. **Max:** set Y-axis soft max to 1.

### 6. Memory used (Time series or Gauge)
```promql
1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes
```
- **Unit:** `percentunit`.

### 7. Disk fill (Bar gauge or Table)
```promql
1 - node_filesystem_avail_bytes{fstype!~"tmpfs|overlay"} / node_filesystem_size_bytes
```
- **Legend:** `{{instance}} {{mountpoint}}`. Thresholds at 0.85 / 0.95.

### 8. Availability / SLO (Stat)
```promql
1 - (
  sum(rate(http_requests_total{status=~"5.."}[30d]))
  /
  sum(rate(http_requests_total[30d]))
)
```
- **Unit:** `percentunit`, decimals 3 (to see `99.950%`).

**🤔 Think:** Panels 1–8 mix Time series, Stat, Heatmap, Bar gauge. What's the deciding question you ask yourself to pick between "Time series" and "Stat" every single time?

*"Do I care how this changed over time, or only what it is right now?"* Trend → Time series. Single current value someone should glance at and judge good/bad → Stat with thresholds. That one question resolves most panel choices.

## Part 11 — Variables (templating): one dashboard, every service

Hardcoding `job="api"` into 12 panels means 12 edits when you add a service. Instead, define a **variable**.

Create a *Query* variable named `job`:
```promql
label_values(http_requests_total, job)
```
This populates a dropdown with every value of the `job` label. Then use it in panels:
```promql
sum by (handler) (rate(http_requests_total{job="$job"}[$__rate_interval]))
```

**🤔 Think:** If you enable "Multi-value" and "Include All" on that variable, a user might select several jobs at once. Your query says `job="$job"` with a plain `=`. Why will that break, and what's the fix?

With multiple values selected, `$job` expands to something like `api|web|worker`, and `=` demands an *exact* string match — which `api|web|worker` never is. Switch the matcher to **regex**: `job=~"$job"`. Grafana formats multi-value variables as a regex alternation specifically so `=~` works. Rule: **variables that can be multi-value go with `=~`, not `=`.**

Chained variables are the power move: make an `instance` variable that depends on the chosen `job`:
```promql
label_values(http_requests_total{job="$job"}, instance)
```
Now picking a job narrows the instance dropdown automatically.

## Part 12 — Transformations (post-query shaping)

Sometimes the query is right but the *display* needs work. Grafana **Transformations** run on query results before rendering — no PromQL needed:
- **Reduce** — collapse a time series to one value (last/max/mean) to drive a Stat or Table.
- **Organize fields** — rename/hide/reorder columns in a Table.
- **Join by field** — merge two queries side by side (e.g. show rate *and* error ratio per handler in one table).

**🤔 Think:** You could compute "average over the visible window" either in PromQL (`avg_over_time`) or with a Reduce transformation. What's a reason to prefer the transformation — and a reason to prefer PromQL?

Transformation pro: it respects the **currently visible time range** in the UI without you touching the query, and offloads trivial shaping from Prometheus. PromQL pro: it's **portable** — the same expression works in alerts, recording rules, and other tools, whereas a Grafana transformation lives only in that panel. Rule of thumb: compute *meaning* in PromQL, compute *presentation* in transformations.

---

## Part 13 — Gotchas checklist (the stuff that bites everyone)

Run through these before you trust a dashboard:

1. **Graphing a counter raw.** Flat, ever-rising, useless line → you forgot `rate()`.
2. **`rate()` on a gauge.** Reset-correction invents spikes. Gauges use `avg_over_time`/`delta`/`deriv`, not `rate`.
3. **Window too small for scrape interval.** Gappy graphs → range < 4× scrape interval. Use `$__rate_interval`.
4. **`rate(sum(...))`.** Always `sum(rate(...))`. Rate first, then aggregate.
5. **Histogram without `by (le)`.** `histogram_quantile` returns nonsense. Always `sum by (le)`.
6. **Percentile pinned at top bucket.** Your `le` buckets don't reach your real latencies. Add bigger buckets.
7. **Averaging summary quantiles.** You can't. Use histograms and aggregate the buckets.
8. **`=` with a multi-value Grafana variable.** Use `=~`.
9. **High-cardinality labels** (user IDs, request IDs, full URLs) → series explosion, slow/OOM Prometheus.
10. **Ratio drops series with zero numerator.** "No errors" and "no data" both render as absent. Know which you're seeing.

---

## Closing challenges

Try these without peeking back. If you can write all five, you can write real PromQL.

1. **Per-instance** error ratio for the `checkout` job, so you can spot one bad server. (Hint: `by (instance)` on both halves.)
2. The **p90** latency of the `/search` handler specifically, aggregated across all instances.
3. The **5 handlers** with the highest p99 latency right now. (Hint: `topk` around a `histogram_quantile` that keeps `le, handler`.)
4. **Requests this hour vs. the same hour yesterday**, as a ratio. (Hint: `offset 24h`.)
5. A single **Stat** panel showing what fraction of your instances currently have CPU utilization above 80%. (Hint: `> bool 0.8`, then `avg`.)

**One last 🤔:** Look back at challenge 5. Why does `avg(cpu_util > bool 0.8)` give you a *fraction of instances*, and what would `sum(...)` give you instead? Sitting with that question — a comparison producing 0/1, then aggregated — is the moment PromQL clicks from "syntax I copy" into "a language I think in."
