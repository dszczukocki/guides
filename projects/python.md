# Python 3.15

Python is the glue language of backend work in 2026: tooling, data jobs, internal CLIs, ML services and glue code between systems. Python 3.15 (October 2026) changes three things that matter in practice. The free-threaded build runs Python threads in parallel. Explicit lazy imports (`lazy import`) fix slow CLI startup. The sampling profiler finds hot spots in a running process. The projects below use these features on real problems, and they teach you to measure before you believe any speed claim.

Background guides in this repository:
[Python 3.15 What's New (Practical)](../programming/python/Python%203.15%20What's%20New%20%28Practical%29.md),
[Python 3 GIL](../programming/python/Python%203%20GIL.md),
[Python 3 Performance](../programming/python/Python%203%20Performance.md),
[Python 3 CLI and TUI Apps](../programming/python/Python%203%20CLI%20and%20TUI%20Apps.md),
[Python 3 Packaging and Project Setup](../programming/python/Python%203%20Packaging%20and%20Project%20Setup.md),
[Python 3 Secure Coding](../programming/python/Python%203%20Secure%20Coding.md),
[Python 3 Testing Guide](../programming/python/Python%203%20Testing%20Guide.md).

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [Free-threaded log analytics engine](#1-free-threaded-log-analytics-engine) | M | ★★☆ | GIL vs free-threaded build, threads vs processes, sampling profiler, honest benchmarking |
| 2 | [Fast-start ops CLI with lazy imports](#2-fast-start-ops-cli-with-lazy-imports) | M | ★★☆ | PEP 810 lazy imports, `-X importtime`, uv packaging, entry points, completion, config |
| 3 | [Injection-safe templating with t-strings](#3-injection-safe-templating-with-t-strings) | S | ★★☆ | PEP 750 t-strings, SQL parameters, HTML escaping, shell argv, typing, hypothesis |
| 4 | [Speed up a hot path with a Rust extension](#4-speed-up-a-hot-path-with-a-rust-extension-pyo3--maturin) | M | ★★★ | PyO3, maturin, releasing the GIL, wheels, ABI tags, free-threaded compatibility |

---

## 1. Free-threaded log analytics engine

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Python threads and `concurrent.futures`; basic knowledge of nginx access logs; read the [Python 3 GIL](../programming/python/Python%203%20GIL.md) guide, section 9. A Linux VM or a Mac with several cores is useful.

### Description
Build a command-line tool that reads large web server access logs (nginx "combined" format or JSON lines) and prints a report. The report has requests per minute, status code classes, the slowest endpoints (p50, p95, p99 of request time), the top client IPs and error bursts. The tool must give the same result in every execution mode.

You run the same analysis code in four modes:
1. one thread (the baseline),
2. many threads on the default build (with the GIL),
3. many processes (`ProcessPoolExecutor`),
4. many threads on the free-threaded build (`python3.15t`).

Real tools in this area are GoAccess and lnav. They are written in C. This project does not try to beat them. It answers a question that every Python team asks in 2026: "Can I now use plain threads for CPU-bound work, and what does it cost?"

### Why this project is worth it
- You learn what the GIL does and does not do, with numbers from your own machine. Most claims about free-threaded Python are either too optimistic or too pessimistic. You will have your own data.
- You meet the real costs of free threading: slower single-thread speed, higher memory use, extensions that re-enable the GIL, and shared state that needs locks.
- You learn the sampling profiler (`profiling.sampling`), a tool you use at work to find hot spots in a running service without code changes.
- You practice benchmark discipline: warm-up, repeated runs, medians, fixed input, reporting the hardware. Interviewers ask about this.

### Suggested tech stack
- Python 3.15 default build and 3.15t free-threaded build — install both with `uv python install 3.15 3.15t`.
- `concurrent.futures` (`ThreadPoolExecutor`, `ProcessPoolExecutor`) — one API for all modes, so only the executor changes.
- `mmap` or chunked binary reads — split one big file into byte ranges without copying it.
- `re` (compiled patterns) and a hand-written field parser — compare them in the profiler.
- `profiling.sampling` — statistical profiler with a flame graph output (see the What's New guide, section 9).
- `hyperfine` or a small own harness with `time.perf_counter_ns` — repeatable timing.
- `pytest` — one test that all modes give identical output.
- A log generator script — produces a 2–5 GB synthetic file with a fixed random seed. Do not use real customer logs.

### Expected outcomes
- A tool `logstat` with the command `logstat report access.log --mode {single,threads,processes}` and the same output in all modes.
- A benchmark table: wall time, CPU time, peak memory, for 1, 2, 4, 8 workers on both builds.
- A short written result (one page) that says when each mode wins on your hardware, and why.
- At the end you can explain: what the GIL protects (the interpreter, not your data), why CPU-bound threads do not scale on the default build, why processes cost memory and serialization time, what "free-threaded" changes, and why single-thread speed on 3.15t can be lower than on the default build.

### Plan of actions
1. **[Mandatory]** Install the default build and the free-threaded build with `uv python install 3.15 3.15t`. Check each build with `sys._is_gil_enabled()` and `sys.abi_info.free_threaded` — done when the two builds print different values.
2. **[Mandatory]** Write the log generator. It makes 2–5 GB of nginx combined-format lines with a fixed seed. Include a few malformed lines and a few very long lines — done when the same seed gives a byte-identical file.
3. **[Mandatory]** Write the single-thread parser and the aggregations (counts per minute, status classes, per-endpoint latency lists, top IPs). Add a pytest with a tiny hand-checked log file — done when the tests pass and the result for the big file is saved as the reference output.
4. **[Mandatory]** Split the work by byte ranges. Each worker reads a range, aligns to the next newline, and returns a small partial result. The main thread merges the partial results. Implement the three executors behind one `--mode` flag — done when a test compares all modes with the reference output.
5. **[Mandatory]** Write the benchmark harness. Use one warm-up run and at least 5 measured runs. Report the median and the spread. Record the CPU model, the core count and the Python builds — done when the harness writes one CSV for all combinations.
6. **[Mandatory]** Run the harness on the default build and on 3.15t. Make one chart of speed-up versus worker count for each mode. Write your conclusions — done when you can point to the numbers that support each sentence.
7. **[Mandatory]** Profile the 8-thread run on both builds with `python -m profiling.sampling run --flamegraph -o flame.html ...`. Find the top three hot spots. On macOS the sampler needs elevated rights (see the What's New guide); use a Linux VM if you want to avoid `sudo` — done when you can name the function that limits the speed-up.
8. **[Optional]** Make a shared-state variant. All threads update one shared `dict` of counters, protected by a lock. Compare it with the merge-at-the-end design. Measure lock contention — done when you can show the cost of the shared dict.
9. **[Optional]** Add `InterpreterPoolExecutor` (subinterpreters) as a fifth mode — done when it gives the same output and appears in the benchmark table.
10. **[Optional]** Check that your dependencies do not re-enable the GIL. Import them on 3.15t and call `sys._is_gil_enabled()` after each import — done when the result is documented per dependency.

### Pitfalls and tips
- **Benchmarks lie easily.** The first run reads the file from disk. Later runs read it from the OS page cache. Use the same cache state for all runs (always warm is the simplest). Also close other heavy programs and plug in the laptop. On Apple Silicon, performance and efficiency cores give uneven results. State that in your report.
- **Do not benchmark with a tiny input.** Process start-up and thread creation then dominate. Use a file large enough that each run takes several seconds.
- **Processes send results through pickle.** If a worker returns a huge list of latencies, the serialization cost hides the real parallel speed-up. Return compact partial results (for example histograms, not raw lists).
- **Free-threaded does not mean thread-safe.** Without the GIL, code that "worked by accident" can break. A `+=` on a shared integer is not atomic. Share as little as possible, and merge at the end.
- **One extension can re-enable the GIL for the whole process.** Python then prints a `RuntimeWarning`. If your numbers on 3.15t look like the default build, check `sys._is_gil_enabled()` first. The `-X gil=1` and `PYTHON_GIL` controls are explained in the GIL guide.
- Do not run the tool on logs that contain personal data unless the data is yours. IP addresses are personal data in many jurisdictions.

### Stretch goals
- Add a live mode that follows a growing file (like `tail -f`) and prints a rolling report.
- Compare with GoAccess on the same file for the same report. Explain the gap.
- Write the parser hot loop in Rust and measure again. See [project 4](#4-speed-up-a-hot-path-with-a-rust-extension-pyo3--maturin).

---

## 2. Fast-start ops CLI with lazy imports

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Python packaging basics (`pyproject.toml`); comfort with `argparse` or Typer; read [Python 3 CLI and TUI Apps](../programming/python/Python%203%20CLI%20and%20TUI%20Apps.md).

### Description
Build an internal multi-command CLI in the style of `gh` or `aws`. Call it `opsctl`. It has command groups such as `opsctl deploy status`, `opsctl logs search`, `opsctl db ping` and `opsctl config show`. Each group needs different heavy libraries (an HTTP client, a cloud SDK, a database driver, a YAML parser, a terminal formatting library). Today many internal CLIs take 0.5 to 2 seconds just to print `--help`. The reason is that they import all libraries at start-up. People then stop using the tool, or they avoid shell completion because it is slow.

You fix this with the explicit lazy imports of Python 3.15 (PEP 810, the `lazy import` statement). You also set a **start-up budget** (for example `opsctl --help` under 80 ms) and you enforce it with a test.

### Why this project is worth it
- Start-up time is a real, daily cost of every Python CLI, Lambda handler and short-lived job. You learn to measure it and to fix it.
- You learn the exact semantics of lazy imports: where `lazy import` is allowed, what happens on import errors (the error appears at first use, not at start-up), and which modules must not be lazy (modules with import-time side effects).
- You build the full skill set of a shippable CLI: packaging with uv, entry points, config files, completion, tests. This transfers to every internal tool you will write.
- The `-X importtime` workflow is a standard tool for performance work on any Python program.

### Suggested tech stack
- Python 3.15 — for `lazy import`. See the What's New guide, section 2.
- `uv` — project, lockfile, `uv build`, `uv tool install` to try the installed command.
- Typer (built on Click) or `argparse` — Typer gives shell completion; `argparse` has no extra dependency. Pick one and compare in the optional step.
- `httpx`, `PyYAML` or `tomllib` (stdlib), `rich` — realistic heavy imports for the lazy test.
- `platformdirs` — find the config directory on macOS and Linux.
- `pytest` + `subprocess` — measure start-up in a clean child process.
- `python -X importtime` and the `tuna` or a small own script — read import cost trees.

### Expected outcomes
- A package `opsctl` with at least three command groups and about eight commands. Commands may call a local fake API (a small FastAPI or `http.server` app) so you need no cloud account.
- `opsctl --help` start-up time measured before and after lazy imports, with the numbers in the README.
- A pytest that fails when `opsctl --help` is slower than the budget, or when a forbidden heavy module appears in `sys.modules` after `--help`.
- Shell completion for bash and zsh.
- At the end you can explain: how the import system caches modules, what a lazy import puts in the namespace (a proxy, replaced at first use), why lazy imports break modules with side effects, why `__lazy_modules__` helps libraries that still support 3.14, and why `-X lazy_imports=all` is risky.

### Plan of actions
1. **[Mandatory]** Create the project with `uv init --package opsctl`. Add the console-script entry point in `pyproject.toml`. Install it with `uv tool install --editable .` — done when `opsctl --help` runs from any directory.
2. **[Mandatory]** Implement the command groups with **normal** (eager) imports. Use a fake local API so the commands do real work. Add a config file (TOML) with this precedence: command-line flag, then environment variable, then config file, then default — done when a test proves each precedence level.
3. **[Mandatory]** Measure the baseline. Run `python -X importtime -m opsctl --help 2> imports.txt`. Run `hyperfine 'opsctl --help'` or a loop with 20 runs and take the median. Find the five most expensive imports — done when the baseline and the top five are in the README.
4. **[Mandatory]** Convert heavy imports to `lazy import` at module level. Keep side-effect imports eager. Measure again — done when `--help` meets your budget and all commands still work.
5. **[Mandatory]** Write the budget test. In a child process, run `opsctl --help`. Assert on the elapsed time (use a generous margin to avoid flaky CI) and assert that heavy modules are **not** in `sys.modules`. The second assertion is stable on any machine — done when the test fails after you add one eager `import httpx` on purpose.
6. **[Mandatory]** Add shell completion for bash and zsh. Check that completion itself is fast (it runs the program on every Tab) — done when `opsctl <TAB>` lists the commands in under about 100 ms.
7. **[Optional]** Test the failure mode. Make one lazy import fail (a missing optional dependency). Show that the error appears at first use, with a clear message for the user, and not as a stack trace from deep inside a command — done when a test checks the message.
8. **[Optional]** Support 3.14 users with `__lazy_modules__ = [...]`. A plain list is ignored before 3.15, so the same file imports fine on 3.14 — done when the package imports on 3.14 and 3.15.
9. **[Optional]** Build a wheel with `uv build`. Install it in a clean virtual environment and run the budget test against the installed wheel — done when the test passes outside the source tree.
10. **[Optional]** Try `-X lazy_imports=all` and `sys.set_lazy_imports_filter(...)`. Find at least one module that breaks and explain why — done when the finding is in the README.

### Pitfalls and tips
- **`lazy import` is allowed at module level only.** It is a syntax error inside functions, classes and `try` blocks, and `lazy from x import *` is not allowed. The old trick of "import inside the function" still works, but it hides dependencies. Prefer `lazy import` in new 3.15-only code.
- **A lazy import moves errors in time.** A missing module no longer fails at start-up. It fails at first use. A CLI that needs a clear error ("install extra `aws`") must catch this at the right place.
- **Side effects move as well.** If a module registers plugins, patches libraries or configures logging at import time, a lazy import runs that code later, or never. Keep such imports eager.
- **Measure in a clean process.** Use `python -I` for the baseline so user site-packages and environment variables do not change the result. Run each measurement at least 15 times and use the median. The first run after a reboot is slow because of cold disk caches.
- **Do not trust the clock alone in CI.** CI machines are slow and noisy. The "heavy module not in `sys.modules`" assertion is the reliable check. Keep the time assertion with a wide margin.
- Tools that parse `-X importtime` output must handle the `cached` rows that appear with `-X importtime=2`.
- Linters and type checkers need versions that understand `lazy import`. Check your ruff, mypy or pyright version and set the target version to Python 3.15.

### Stretch goals
- Plugin system: `opsctl` discovers third-party command groups through entry points, and loads each plugin only when its command runs.
- Add a `--profile-startup` hidden flag that prints the import tree.
- Compare your numbers with a Go or Rust CLI for the same `--help`. Write down what you learn about the cost of an interpreter.

---

## 3. Injection-safe templating with t-strings

**Size:** S · **Difficulty:** ★★☆ · **Prerequisites:** SQL basics with a database driver; knowledge of SQL injection and XSS; `pytest`. Read the t-string notes in [Python 3 Secure Coding](../programming/python/Python%203%20Secure%20Coding.md) and in the What's New guide.

### Description
Python 3.14 added template strings (PEP 750). A t-string looks like an f-string but with the prefix `t`: `t"SELECT * FROM users WHERE id = {user_id}"`. It does **not** produce a `str`. It produces a `string.templatelib.Template` object. The object keeps the fixed text parts (`.strings`) and the interpolated values (`.interpolations`) apart. Your code decides how to join them. This is the exact fix for the oldest injection bug class: today f-strings join code and data into one string and the information is lost.

Build a small library, `safetpl`, with three renderers:
1. `sql(template)` returns `(query_text, params)` with placeholders (`?` or `%s`, or `$1` style) and a separate parameter list. The values never enter the SQL text.
2. `html(template)` escapes every interpolated value for the HTML context. It lets you embed already-safe fragments through an explicit `Markup`-like type.
3. `shell(template)` returns an `argv` list for `subprocess.run` (no shell). Each interpolation becomes exactly one argument.

Similar ideas exist in tagged template literals in JavaScript, in `sqlc`-style libraries and in Java's string templates (which were withdrawn in the JDK, so Python is now ahead on this point).

### Why this project is worth it
- You learn the data model of `Template` and `Interpolation` (value, expression text, conversion, format spec) by using it, not only by reading about it.
- You see why "parameterized by construction" is better than "escape and hope". This is a design principle you apply in APIs at work.
- You practice type design: a function that accepts only `Template`, not `str`, makes the unsafe call a type error. This is "make the bad thing impossible" in practice.
- You write property-based tests with Hypothesis, a skill that finds bugs that example tests miss.

### Suggested tech stack
- Python 3.15 (t-strings exist since 3.14) — `string.templatelib`.
- `sqlite3` (stdlib) — real parameter binding with no server needed. Optional: `psycopg` for Postgres.
- `html` (stdlib, `html.escape`) — start with it; know its limits per context.
- `subprocess` with `shell=False` — safe argv execution.
- `typing` (`Protocol`, `NewType`, overloads) and `mypy` or `pyright` — enforce the safe API at type-check time.
- `pytest` and `hypothesis` — property-based tests.

### Expected outcomes
- A package `safetpl` with the three renderers, full type hints and a test suite.
- A demo: the classic payload `'; DROP TABLE users; --` stays inert in SQL, `<script>` is escaped in HTML, and `; rm -rf ~` becomes one harmless argument. Run the shell demo only with `echo` or a test program, never with a destructive command.
- A README section "f-string vs t-string" with the unsafe and the safe version side by side.
- At the end you can explain: what `Template.strings` and `Template.interpolations` contain, why a t-string is not a `str`, why bound parameters differ from escaping, and why HTML escaping depends on context (text, attribute, URL, JavaScript).

### Plan of actions
1. **[Mandatory]** Explore `Template` in the REPL. Print `.strings`, `.interpolations` and `.values` for a few t-strings with conversions (`!r`) and format specs (`:>6`). Iterate over the template — done when you can write down how strings and interpolations alternate.
2. **[Mandatory]** Write `sql(template)`. Join the `strings` with one placeholder per interpolation. Return the text and the params list. Run it against `sqlite3` with a table of users — done when the injection payload returns zero rows and the table survives.
3. **[Mandatory]** Reject unsafe use. A value that is itself a `Template` may be a nested fragment (compose the text and merge the params). A raw `str` in the position of an identifier (table or column name) must **not** become a parameter, because SQL does not bind identifiers. Add an explicit `Identifier` type with an allow-list check — done when a test shows a clear error for a bad identifier.
4. **[Mandatory]** Write `html(template)`. Escape each value. Add a `SafeHtml` type for trusted fragments and make `html()` return `SafeHtml`, so nesting does not double-escape — done when tests cover text, nesting and double-escape.
5. **[Mandatory]** Write `shell(template)`. Split the **fixed** strings on whitespace into argv items. Each interpolation becomes one argv item with no splitting. Run with `subprocess.run(argv)` — done when a value with spaces and `;` is one argument.
6. **[Mandatory]** Add types. Make the public functions accept `Template`, not `str`. Show with a type checker that `sql(f"...")` is rejected — done when the type checker reports the error in a test file that you keep as documentation.
7. **[Mandatory]** Add Hypothesis tests. For SQL: any generated text as a value must round-trip through the database unchanged. For HTML: the output must never contain an unescaped `<` that came from a value. For shell: the number of argv items depends only on the template, not on the values — done when each property runs 500+ cases.
8. **[Optional]** Handle conversions and format specs on purpose. Decide what `{x!r}` and `{x:>6}` mean for SQL and document it. Safe choice: reject them in `sql()` — done when the behavior is tested.
9. **[Optional]** Add `html` attribute context (quote everything) and URL context (percent-encoding). Show a case where text-context escaping is not enough, for example `<a href="{url}">` with `javascript:` — done when a test shows the difference.

### Pitfalls and tips
- **A `Template` is not a `str`.** `str(template)` does not render it. This is by design: it forces you to write a renderer. If you call a helper that expects a `str`, you lose the safety.
- **Escaping is context-dependent.** `html.escape` is correct for element text and quoted attributes. It is not enough for `href` URLs, inline JavaScript or CSS. State the supported contexts in the README. A library that claims "XSS-safe" without this is wrong.
- **Parameters bind values, not names.** You cannot bind a table name or `ORDER BY` column. Use an allow-list for these. This is the most common hole in "safe" SQL helpers.
- **Different drivers use different placeholder styles** (`?`, `%s`, `$1`, `:name`). Make the style a parameter of the renderer.
- **Do not put real secrets or real shell commands in tests.** Use `echo` or `python -c` with a harmless script.
- Check the `Template` API names in the What's New guide before you code. Do not guess attribute names.

### Stretch goals
- Add a logging renderer that keeps the template structure (structured logging with the values as fields).
- Write a small linter (using `ast`) that flags f-strings passed to `cursor.execute`.
- Package it with uv and publish it to a local index.

---

## 4. Speed up a hot path with a Rust extension (PyO3 + maturin)

**Size:** M · **Difficulty:** ★★★ · **Prerequisites:** Python packaging; basic Rust (do [mgrep in rust.md](rust.md) first or know Rust ownership and `cargo`); project 1 in this file (you reuse its parser). Read [Python 3 GIL](../programming/python/Python%203%20GIL.md) and the PyO3 section of [Python 3 Performance](../programming/python/Python%203%20Performance.md).

### Description
Take one real hot path and replace it with Rust. A good candidate is the log-line parser from [project 1](#1-free-threaded-log-analytics-engine): parse a batch of nginx lines and return the aggregated counts. You keep the pure Python version as the reference. The Rust version uses PyO3 for the bindings and maturin for the build. You then measure it, release the GIL during the Rust work, build wheels and test the module on the free-threaded interpreter.

This pattern is used in industry by `pydantic-core`, `polars`, `cryptography`, `ruff` and `orjson`. The Python API stays the same. The speed comes from native code, and safe Rust prevents the memory bugs that make C extensions dangerous.

### Why this project is worth it
- You learn the **boundary cost** between Python and native code. Most failed "rewrite in Rust" efforts lose their gain by crossing the boundary too often with small calls.
- You learn the practical build and distribution side: wheel tags, `abi3`, `manylinux`, macOS universal or per-arch wheels. This is the hard part in real teams.
- You see the GIL from the other side: when native code may release it, and what you must not touch while it is released.
- It is a strong portfolio item and a good bridge to Rust for a Python/Java developer.

### Suggested tech stack
- Rust (stable) with `cargo` — the native side.
- PyO3 — Rust bindings to the CPython C API.
- maturin — builds and publishes PyO3 wheels (`maturin develop`, `maturin build --release`).
- `pytest` + `pytest-benchmark` or your own harness — correctness and speed.
- `hypothesis` — compare Rust output with the Python reference on random lines.
- `cibuildwheel` or the `maturin-action` for GitHub Actions — optional multi-platform wheels.
- `profiling.sampling` — find the hot path before you rewrite it.

### Expected outcomes
- A package with a pure Python function and a Rust function that have the **same signature and the same output** on all test inputs.
- A benchmark table: Python, Rust with the GIL held, Rust with the GIL released, with 1 and N threads.
- A wheel you built (`maturin build --release`) and installed in a clean virtual environment. You can read its tags (for example `cp3xx-...-macosx_..._arm64`) and explain each part.
- At the end you can explain: why you profile first, the cost of converting data across the boundary, what releasing the GIL allows, what the `abi3` option gives and costs, and what extra the free-threaded build needs from an extension.

### Plan of actions
1. **[Mandatory]** Profile the pure Python parser from project 1 with the sampling profiler. Write down what share of time the parser takes — done when you have a number that justifies the rewrite (the parser must be a large part of the run time).
2. **[Mandatory]** Create the project: `maturin new --bindings pyo3 fastlog` (or `maturin init`). Run `maturin develop --release` and call a trivial Rust function from Python — done when `import fastlog` works in your virtual environment.
3. **[Mandatory]** Implement `parse_batch(lines: list[str]) -> dict` in Rust. Start simple: the same result as the Python version. Keep the Python version as `reference` — done when a Hypothesis test finds no difference on random and malformed lines.
4. **[Mandatory]** Benchmark. First with small calls (one line per call), then with big batches (100,000 lines per call). Explain the difference — done when the table shows that batch size changes the speed-up a lot.
5. **[Mandatory]** Reduce the boundary cost. Pass one big `bytes` object (or a memory-mapped slice) instead of a list of Python strings. Return one compact result — done when the speed-up improves and you can say why.
6. **[Mandatory]** Release the GIL around the pure Rust work. Use the PyO3 call for this. Check the exact name for your PyO3 version, because it was renamed in newer versions (`allow_threads` in older, `detach` in newer). Do not touch any Python object inside the released section. Run the parser in 4 Python threads — done when threads scale on the default build.
7. **[Mandatory]** Build a release wheel with `maturin build --release`. Install it in a new virtual environment. Inspect the wheel file name and tags — done when you can explain every part of the file name.
8. **[Optional]** Test on the free-threaded build (`python3.15t`). Check that PyO3 and your code compile for it and that the module does not re-enable the GIL (`sys._is_gil_enabled()` after import). Check the PyO3 documentation for the minimum version with free-threading support — done when threads scale on 3.15t and no `RuntimeWarning` appears.
9. **[Optional]** Try the `abi3` build (stable ABI). Compare the wheel count and the speed with the version-specific build — done when you can state the trade-off.
10. **[Optional]** Add a GitHub Actions workflow that builds wheels for Linux (manylinux), macOS arm64 and Windows — done when the workflow produces downloadable artifacts.

### Pitfalls and tips
- **Profile before you rewrite.** If the parser is 10% of the run time, a 100x faster parser gives at most about 1.1x overall (Amdahl's law). The rewrite is then wasted work.
- **The boundary is expensive.** Converting a Python `str` to a Rust `String` copies data. A list of 1 million small strings costs a lot. Pass bytes in large batches and return small results.
- **Releasing the GIL is only safe for pure Rust data.** After you release it, you must not use any Python object. Copy the input into Rust data first, then release the GIL, then compute, then reacquire it and build the result.
- **Always keep the reference implementation.** It is your test oracle and your fallback. Differential testing against it finds the edge cases (empty lines, invalid UTF-8, huge lines).
- **Wheel tags matter.** A wheel built on macOS arm64 does not install on Linux. For Linux, use the manylinux build images (maturin and `cibuildwheel` handle this). Do not copy a `.so` file by hand.
- **Panics must not cross the boundary silently.** PyO3 converts a Rust panic to a Python exception. Prefer returning `PyResult` with a clear `ValueError` for bad input.
- PyO3 and maturin change quickly. Read the current guide for the versions you install. Do not copy old snippets without checking.

### Stretch goals
- Add a streaming API (an iterator over a file) in Rust. Compare memory use.
- Use `rayon` inside Rust for parallel parsing, and compare with Python threads that call single-thread Rust.
- Write a Rust-only CLI for the same job and compare all variants. See [rust.md](rust.md) for the Rust projects in this catalogue.
