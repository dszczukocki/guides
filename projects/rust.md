# Rust

Rust gives native speed without a garbage collector and without data races in safe code. Databases, proxies, CLI tools, WebAssembly runtimes and Python extensions now use it. A Java developer meets a new model: ownership, borrowing and lifetimes replace the garbage collector. The four projects below teach this model through real tools. Use the current stable Rust release and the 2024 edition for all projects.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [mgrep: a ripgrep-style search tool](#1-mgrep-a-ripgrep-style-search-tool) | M | ★☆☆ | ownership, `clap`, `regex`, `ignore`, `rayon`, error handling, benchmarks |
| 2 | [Redis-compatible server on tokio](#2-redis-compatible-server-on-tokio) | M | ★★☆ | async Rust, `tokio`, RESP parsing, `bytes`, shared state, graceful shutdown |
| 3 | [Storage engine: KV store with WAL and crash recovery](#3-storage-engine-kv-store-with-wal-and-crash-recovery) | L | ★★★ | file I/O, `fsync`, checksums, LSM tree, bloom filter, property tests, crash tests |
| 4 | [WebAssembly plugin host with Wasmtime](#4-webassembly-plugin-host-with-wasmtime) | M | ★★★ | Wasmtime, component model, WIT, WASI, fuel and memory limits |

Recommended order: 1, then 2, then 3 or 4. Project 1 is the first Rust project. Project 3 is the storage-engine project of this catalogue. The [mini Kafka-style broker](kafka-distributed.md#4-mini-kafka-style-commit-log-broker) builds on it. Projects 2, 3 and 4 are independent of each other.

---

## 1. mgrep: a ripgrep-style search tool

**Size:** M · **Difficulty:** ★☆☆ · **Prerequisites:** Basic Bash. Basic regular expressions. No Rust experience needed. Read the ownership chapter of *The Rust Programming Language* before step 3.

### Description
Build `mgrep`, a command-line tool that searches text files for a regular expression. It walks a directory tree, skips files that `.gitignore` excludes, and skips binary files. It prints matching lines with the file name and the line number. It searches many files in parallel.

The real tool of this kind is `ripgrep` (`rg`), written in Rust. Developers use it every day. Its internals are public and the same crates (`regex`, `ignore`) are available for your own code.

### Why this project is worth it
- You learn the Rust basics on a task that you already understand. The grep logic is simple, so the new part is the language.
- You meet ownership and borrowing in real code: file buffers, string slices and results that move between threads.
- You learn the Rust error model (`Result`, the `?` operator) instead of exceptions.
- You learn data parallelism with `rayon` and you measure the speed-up. The measurement is easy to explain in an interview.
- You ship one native binary with no runtime dependency (by default it links to the system C library). Compare this with a Java application that needs a JVM.

### Suggested tech stack
- `cargo` — the build tool, test runner and package manager in one.
- `clap` (derive API) — parses command-line arguments and generates `--help`.
- `regex` — a regex engine with linear-time matching. It has no backtracking, so it is safe for untrusted patterns.
- `ignore` — the directory walker from ripgrep. It respects `.gitignore` rules.
- `rayon` — parallel iterators with a work-stealing thread pool.
- `anyhow` for the application errors and `thiserror` for typed library errors.
- `hyperfine` — benchmarks command-line programs with warm-up and statistics.
- `termcolor` or `anstream` (optional) — colored output that respects `NO_COLOR` and pipes.

### Expected outcomes
- A tool `mgrep PATTERN [PATH...]` that searches a large source tree (for example the Linux kernel or the JDK source) in a few seconds.
- Flags for case-insensitive search, fixed-string search, file-type filter and `--count`.
- A `hyperfine` comparison table: `grep -r`, `rg` and `mgrep`, with one paragraph that explains the differences.
- At the end you can explain: the three ownership rules, the difference between `String` and `&str`, how `?` converts errors, why `Send` and `Sync` matter for threads, and why the `regex` crate cannot have catastrophic backtracking.

### Plan of actions
1. **[Mandatory]** Create the project with `cargo new mgrep`. Add `clap` and parse a pattern and one path. — done when `cargo run -- foo .` prints the parsed values and `cargo clippy` is clean.
2. **[Mandatory]** Write a function that reads one file and returns the matching lines with line numbers. Use `BufRead::lines` first. — done when unit tests with a temporary file pass.
3. **[Mandatory]** Define a `Match` struct that owns its data. Return `Result<Vec<Match>, MgrepError>` from the search function. Use `thiserror` for the error type. — done when a missing file gives a clear error message and the exit code is 2.
4. **[Mandatory]** Walk a directory with the `ignore` crate. Print results as `path:line:text`. — done when files from `.gitignore` do not appear in the output.
5. **[Mandatory]** Skip binary files. Read the first 8 KiB of a file and treat a file with a zero byte as binary. — done when a test with a small binary file shows no output for that file.
6. **[Mandatory]** Add parallel search. Use `ignore::WalkBuilder::build_parallel` or collect the paths and use `rayon`'s `par_iter`. Print results from one place so that lines do not mix. — done when the output for the same input is the same on every run (sort by path).
7. **[Mandatory]** Add flags: `-i`, `-F`, `-c` and `--glob`. Add integration tests with `assert_cmd` that run the real binary. — done when the tests pass on a fixture directory.
8. **[Mandatory]** Measure. Run `hyperfine` with `grep -r`, `rg` and `mgrep` on one large tree. Write the table in the README. — done when the README has numbers from your machine and the command lines you used.
9. **[Optional]** Profile with `cargo flamegraph` or `samply`. Find the top function and try one change.
10. **[Optional]** Read files with `memmap2` and compare the speed. Note the risk when another process changes the file.

### Pitfalls and tips
- Fight the borrow checker with data, not with tricks. If a function needs to keep a string, make it own a `String`. Do not add lifetimes to every struct at the start. Copy first, then optimise after you measure.
- Do not use `.unwrap()` in the search code. Use `?`. An `unwrap` on a file that does not exist crashes the whole tool with a panic.
- Print through one locked handle (`stdout().lock()`) with a `BufWriter`. A `println!` per line takes the lock on every call and flushes at every newline. It is slow for large output.
- Reading line by line with `lines()` allocates a `String` per line and fails on invalid UTF-8. For the MVP this is fine. Later, read bytes (`read_until`) and use `regex::bytes`.
- Always run a release build (`cargo build --release`) for benchmarks. A debug build is many times slower and gives wrong conclusions.

### Stretch goals
- Add context lines (`-A`, `-B`, `-C`).
- Add a `--json` output mode.
- Add shell completion generation with `clap_complete`.

---

## 2. Redis-compatible server on tokio

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Project 1 (or the Rust basics). Basic TCP knowledge. Redis at user level.

### Description
Build a server that speaks the Redis wire protocol (RESP). It supports `PING`, `GET`, `SET` (with `EX`), `DEL`, `EXPIRE`, `TTL`, `PUBLISH` and `SUBSCRIBE`. You test it with the real `redis-cli` and measure it with `redis-benchmark`.

Redis is in almost every backend stack. The Tokio project publishes `mini-redis`, a teaching server of this kind. Use it as a reference for the architecture, but write your own code.

### Why this project is worth it
- You learn async Rust: `async`/`await`, futures, tasks and the `Send` bound. This is the model behind most Rust network services (Tokio, axum, tonic, Linkerd, many databases).
- You write a protocol parser over a byte stream. You must handle partial frames. This is the core skill for any network server.
- You compare the Tokio task model with Java virtual threads and with Netty.
- You learn shared mutable state in Rust: `Arc`, `Mutex` and why the compiler forces you to think about it.

### Suggested tech stack
- `tokio` — async runtime: TCP, timers, channels, signals, tasks.
- `bytes` — `BytesMut` buffer for framing, and cheap clones of values.
- `tokio::sync::broadcast` or `mpsc` — the pub/sub fan-out.
- `tracing` and `tracing-subscriber` — structured logs for async code.
- `redis-cli` and `redis-benchmark` — the test client and the load tool (install Redis only for these tools).
- `criterion` (optional) — micro-benchmarks for the parser.

### Expected outcomes
- A server on port 6379 that works with `redis-cli` for the commands in the list above.
- A parser with unit tests for partial, split and invalid frames.
- A `redis-benchmark` result for `GET` and `SET` with 50 clients, compared with real Redis on the same machine. The comparison has a short explanation.
- Graceful shutdown: on `Ctrl-C` the server stops accepting new connections and finishes the open requests.
- At the end you can explain: what a future is, why `.await` is a yield point, why a `std::sync::Mutex` guard must not be held across `.await`, how backpressure works with bounded channels, and how RESP framing works.

### Plan of actions
1. **[Mandatory]** Create the project. Accept TCP connections with `TcpListener` and spawn one task per connection. Echo the bytes back. — done when a small script or Rust test client opens 100 parallel connections and checks that each one gets its own bytes back.
2. **[Mandatory]** Write a RESP parser for arrays of bulk strings. The parser works on `BytesMut` and returns `Ok(None)` when the frame is not complete. — done when unit tests with a frame split at every byte position pass.
3. **[Mandatory]** Write a RESP encoder for simple strings, errors, integers, bulk strings and null. — done when `redis-cli PING` returns `PONG`.
4. **[Mandatory]** Add the shared store: `Arc<Mutex<HashMap<String, Entry>>>`. Implement `GET`, `SET` and `DEL`. — done when `redis-cli` can write and read a key from two connections.
5. **[Mandatory]** Add expiry. Store an expiry time with each entry. Check it on read and run a background task that removes expired keys. Implement `SET ... EX`, `EXPIRE` and `TTL`. — done when a test shows that a key disappears after its TTL.
6. **[Mandatory]** Add `PUBLISH` and `SUBSCRIBE`. Use one broadcast channel per channel name. — done when two `redis-cli` subscribers both receive a message from a third client.
7. **[Mandatory]** Add graceful shutdown with `tokio::signal` and a shutdown signal that every connection task watches. — done when `Ctrl-C` with an open connection ends the process without a panic.
8. **[Mandatory]** Run `redis-benchmark -t get,set -c 50 -n 200000` on your server and on real Redis. Write down both results. — done when the README has both tables and a short explanation of the gap.
9. **[Optional]** Replace the single `Mutex` with a sharded map (for example 64 shards). Measure the change with many clients.
10. **[Optional]** Add pipelining tests. Send many commands in one write and check that the replies keep the order.

### Pitfalls and tips
- TCP is a byte stream, not a message stream. One `read` can return half a frame or three frames. The parser must keep the buffer and try again. Most first versions fail here.
- Do not hold a `std::sync::Mutex` guard across an `.await`. The compiler can reject it because the guard is not `Send`. The fix: finish the work with the lock inside a small block, then drop the guard, then await.
- A slow subscriber must not block the publisher. Use a bounded channel and decide what happens when it is full (drop the oldest message or close the subscriber). Write the decision in the README.
- Use `bytes::Bytes` for stored values. A clone is a reference-count increment and not a copy.
- `redis-benchmark` (Redis 6+) sends `CONFIG GET` at startup, and `redis-cli` 7+ in interactive mode can send `COMMAND DOCS`. A minimal server answers with an error or a warning. This is harmless. Return an error or an empty array and continue.
- Do not use `unwrap` on network input. A client can send any bytes. Return a RESP error and keep the server alive.

### Stretch goals
- Add `INCR`, `MGET` and `KEYS` with a simple pattern.
- Add an append-only file for persistence. Use project 3 for the log format.
- Add `tokio-console` and look at the tasks while the benchmark runs.

---

## 3. Storage engine: KV store with WAL and crash recovery

**Size:** L · **Difficulty:** ★★★ · **Prerequisites:** Project 1 (or the Rust basics). Basic file I/O. Know what a hash map and a sorted list are. Project 2 is useful but not required.

### Description
Build an embedded key-value store as a Rust library with a small CLI. You build it in two stages. Stage 1 is a Bitcask-style store: an append-only data file and an in-memory hash index. Stage 2 is a small LSM tree: a write-ahead log (WAL), an in-memory sorted table (memtable), immutable sorted files (SSTables), a Bloom filter for each SSTable, and a simple compaction. You prove crash safety with tests that kill the process.

This design is the base of RocksDB, LevelDB, Cassandra and many other systems. Bitcask is the design of the Riak storage layer. This is the main storage-engine project in this catalogue. The database page links here for storage-engine ideas. The [mini Kafka-style broker](kafka-distributed.md#4-mini-kafka-style-commit-log-broker) reuses your record format (length, CRC, payload) and your crash-recovery code from this project, so build this one first if you plan to do both.

### Why this project is worth it
- You learn what a database does between `write()` and the disk. This knowledge helps when you tune Postgres, Kafka or any system that has a log.
- You learn what `fsync` promises and what it does not promise. Most application developers do not know this.
- You learn how checksums, record framing and torn writes work.
- You learn how to test a system under failure: property-based tests and crash tests. This skill transfers to any stateful system.
- You write a data structure with a clear design trade-off (write speed against read speed and space), and you can show numbers.

### Suggested tech stack
- Rust standard library: `std::fs`, `std::io`, `File::sync_data`, `File::sync_all`.
- `crc32fast` — fast CRC32 checksum for each record.
- `byteorder` or the standard `to_le_bytes` — explicit binary encoding.
- `proptest` — property-based tests against a `BTreeMap` model.
- `tempfile` — temporary directories for tests.
- `criterion` — benchmarks for put, get and scan.
- A small helper binary that you kill with `SIGKILL` (`kill -9`) at random moments — the crash test.

### Expected outcomes
- A library with `open`, `put`, `get`, `delete` and `scan` (stage 2). Data survives a restart.
- A documented file format: record header, checksum, length, key, value.
- A crash test that runs 200 or more rounds. In each round a writer process writes at full speed, the test kills it with `kill -9`, reopens the store and checks the data. The store never returns a corrupt value, and every write that was reported as durable is present.
- A property test that compares your store with a `BTreeMap` for random operation sequences, including restarts.
- A benchmark table: write rate with `fsync` on every write, with `fsync` every N ms, and without `fsync`.
- At the end you can explain: what a WAL is and why it comes before the memtable update, what `fsync` and `sync_data` guarantee, what a torn write is, how a checksum finds a corrupt tail, how an SSTable lookup works, what a Bloom filter does and its error type (false positives only), and what compaction costs (write amplification).

### Plan of actions
1. **[Mandatory]** Define the record format: length, CRC32 of the payload, key length, value length, key, value, and a tombstone flag for delete. Write `encode` and `decode`. — done when round-trip tests pass and a flipped bit gives a checksum error.
2. **[Mandatory]** Build stage 1 (Bitcask style). Append records to a data file. Keep a `HashMap<key, (offset, length)>` in memory. `get` reads one record by offset. — done when a store with 100,000 keys reopens and returns every value.
3. **[Mandatory]** Implement recovery. On open, read the file from the start and rebuild the index. Stop at the first record with a bad checksum or a short read. If this bad or short record is the last data in the file (a torn tail), truncate the file at its start. If valid records come after it, stop and return a corruption error. Do not truncate. — done when both checks pass: (1) a test that cuts the file at every byte position of the last record opens without error and returns only complete records; (2) a test that flips a bit in a middle record makes `open` fail with a corruption error and does not change the file.
4. **[Mandatory]** Add a durability option: `fsync` on every write, `fsync` on a timer, or never. Document the guarantee of each option. — done when the benchmark shows the cost of each option.
5. **[Mandatory]** Write the crash test. A child process writes numbered keys, deletes some of them, and reports each acknowledged put and delete on a pipe. The parent kills the child with `SIGKILL` at a random time, reopens the store and checks that all acknowledged keys exist and all acknowledged deleted keys stay deleted (with `fsync` on every write). — done when 200 rounds pass.
6. **[Mandatory]** Write the property test with `proptest`. Generate random sequences of `put`, `delete`, `get` and `reopen`. Compare each result with a `BTreeMap`. — done when the test passes with 1000 or more cases and shrinking gives a short failing sequence when you add a bug.
7. **[Mandatory]** Build stage 2 (LSM-lite). Put each write first in the WAL, then in a `BTreeMap` memtable. When the memtable reaches a size limit, write it as a sorted SSTable file and start a new WAL. Reads check the memtable, then the SSTables from the newest to the oldest. — done when data survives a restart and old values are shadowed by newer values and by tombstones.
8. **[Mandatory]** Add a Bloom filter to each SSTable, and a sparse index of keys with file offsets. — done when a benchmark with many missing keys shows fewer file reads with the filter.
9. **[Mandatory]** Add simple compaction. When there are more than N SSTables, merge them into one, drop shadowed values and tombstones, then delete the old files. Follow this order without a manifest: give the merged SSTable a higher sequence number than all its inputs; write it to a temporary name; `fsync` the file; rename it; `fsync` the directory; delete the old SSTables from the oldest to the newest; `fsync` the directory again. On open, ignore temporary files, and the newer SSTable shadows any old one that is left. Drop a tombstone only when the merge includes every SSTable that is older than it. — done when the crash test (with deletes) also passes while compaction runs, and a test that stops the process after each of these steps shows that deleted keys stay deleted.
10. **[Optional]** Add a manifest file that lists the live SSTables, so that a crash during compaction never leaves a half-state. This replaces the sequence-number rule in step 9.

### Pitfalls and tips
- A successful `write()` does not mean the data is on disk. The OS keeps it in the page cache. Only `fsync` (`sync_data` or `sync_all` in Rust) asks the OS to write it to the device. On macOS, `fsync` does not flush the disk cache fully. Rust's `File::sync_all` uses `F_FULLFSYNC` on macOS, but results differ between systems. Run the final crash and benchmark tests on a Linux VM.
- `kill -9` kills the process, not the machine. The OS still holds the page cache, so this test does not show power-loss problems. It does show logic errors in recovery, ordering and partial records. Say this limit in the README.
- After you create or rename a file, the directory entry is also not durable until you `fsync` the directory. Do this for the new WAL, the new SSTable and the rename in compaction.
- A torn write leaves a half record at the end of the file. The checksum and the length field find it. A bad record in the middle of the file is a different case: it is corruption. Report it and do not silently drop the data after it.
- Write the file format before the code, and add a version number in the file header. Changing a format later without a version breaks old files.
- Start with the simplest compaction. Correct and slow is better than fast and wrong.
- Tombstones can bring deleted keys back. If compaction drops a tombstone but an older SSTable still holds the value, the key appears again. Drop a tombstone only when the merge covers every older SSTable, and test this with deletes in the crash test.
- This project is large for a learner whose only earlier Rust project is mgrep. Plan for the upper end of the L size. If time is short, do stage 1 and steps 5 and 6 first, and treat step 8 (Bloom filter and sparse index) as the first part to cut.

### Stretch goals
- Add a block cache and block compression for SSTable data.
- Add snapshots and iterators that give a consistent view during writes.
- Add multi-level compaction and compare the write amplification with your single-level version.
- Read the format of LevelDB log files and compare it with yours.

---

## 4. WebAssembly plugin host with Wasmtime

**Size:** M · **Difficulty:** ★★★ · **Prerequisites:** Project 1 (or the Rust basics). Basic knowledge of what WebAssembly is. For the second guest language: basic knowledge of that language.

### Description
Build a host program that loads plugins as WebAssembly components and runs them in a sandbox. The host defines the plugin interface in WIT (the WebAssembly Interface Type language). Plugins are written in Rust, and one plugin is written in a second language that has component tooling. The host limits the CPU time (fuel), the memory and the system access of each plugin.

This pattern exists in industry. Envoy supports Wasm filters (proxy-wasm). Shopify Functions run merchant code as Wasm. Extism is a plugin framework. Many products use it to run code from third parties safely.

### Why this project is worth it
- You learn the WebAssembly component model, which is the current way to define typed interfaces between a host and Wasm modules.
- You learn sandbox design by capability: a plugin can do only what the host gives to it. Compare this with Java plugins that run with full JVM rights.
- You learn to limit untrusted code in CPU, memory and I/O. This is useful for AI-generated code and user scripts.
- You see that a plugin can be written in a different language than the host.

### Suggested tech stack
- `wasmtime` crate — the Wasm runtime. Use the `component` API and the `bindgen!` macro.
- `wasmtime-wasi` — WASI support for plugins (WASI 0.2, also named Preview 2).
- WIT — the interface definition for host and plugins.
- The `wasm32-wasip2` Rust target and `wit-bindgen` — build Rust plugins as components (the default). `cargo-component` is an alternative.
- `wasm-tools` — inspect and validate components.
- A second guest language with component tooling. JavaScript with `componentize-js` is one option. Check the current tooling documentation before you choose.
- `anyhow` and `tracing` — errors and logs in the host.

### Expected outcomes
- A host CLI: `plughost run plugin.wasm --input data.json`.
- A WIT file that defines at least one function, for example `transform(input: string) -> result<string, string>`, and one host function that the plugin can import, for example `log`.
- Two or more plugins: at least one in Rust and one in another language. Both work with the same host and the same WIT file.
- Limits that you prove with tests: a plugin with an infinite loop stops with a fuel error. A plugin that allocates too much stops with a memory error. A plugin cannot read a file that the host did not grant.
- At the end you can explain: the difference between a core module and a component, what WIT describes, what fuel is, what capability-based security means for WASI, and what is not isolated (for example side channels and host bugs).

### Plan of actions
1. **[Mandatory]** Create a Rust host project. Load a tiny core Wasm module from a `.wat` text file and call one exported function. — done when the host prints the result of an `add` function.
2. **[Mandatory]** Write the WIT file for the plugin interface (a `world` with one export and one import). Generate host bindings with `wasmtime::component::bindgen!`. — done when the host compiles with the generated types.
3. **[Mandatory]** Write the first plugin in Rust and build it as a component. Implement the exported function. — done when `wasm-tools component wit plugin.wasm` shows your interface.
4. **[Mandatory]** Load the component in the host. Link WASI and your host import. Call the exported function with a string. — done when the host prints the plugin result and the plugin calls the host `log` function.
5. **[Mandatory]** Add CPU limits. Enable fuel in the `Config`, set a fuel budget in the `Store` before each call, and handle the out-of-fuel trap. — done when a plugin with an infinite loop returns an error in under one second.
6. **[Mandatory]** Add memory limits with a `ResourceLimiter` on the `Store`. — done when a plugin that grows memory without end gets an error and the host stays alive.
7. **[Mandatory]** Configure WASI by capability. By default give no files, no network and no environment variables. Add an option that gives one directory read-only. — done when the same plugin fails to read a file by default and succeeds after you grant the directory.
8. **[Mandatory]** Write the second plugin in another language. Use the same WIT file. — done when the host runs both plugins with the same input.
9. **[Mandatory]** Write integration tests: normal run, fuel exhaustion, memory exhaustion, denied file access, and a plugin that returns the `error` case of the `result`. — done when all tests pass in CI.
10. **[Optional]** Add a plugin registry directory with hot reload. Measure the time to compile and instantiate a component, and cache the compiled component.

### Pitfalls and tips
- Core modules and components are different formats. A core module has only numbers as function arguments. A component has typed interfaces (strings, records, results). Most documentation from before 2024 shows core modules only. Check the date of any tutorial.
- Wasm tooling changes fast. Pin the versions of `wasmtime`, `wit-bindgen` and `wasm-tools` in your project, and use versions that match each other. A mismatch between the host and the plugin build often gives errors about the component format. Read the release notes before you update.
- Fuel is a count of Wasm instructions, not of time. It stops infinite loops, but it does not stop a slow call to a host function. Add a timeout in the host for host calls, or use epoch interruption for wall-clock limits.
- When `memory.grow` fails, a Rust guest allocator usually aborts, so the host sees a generic trap and not a clear memory error. Use `StoreLimitsBuilder::trap_on_grow_failure(true)`, or expect a trap and check the state of your limiter to find the cause.
- Setting up the second guest language (for example `componentize-js`) often costs a full day. Plan time for it.
- Create a new `Store` for each plugin call, or reset its limits for each call. A shared `Store` carries used fuel and memory from one call to the next.
- A sandbox lowers risk but does not remove it. Treat plugins from unknown sources as untrusted, keep the Wasmtime version up to date, and run the host with low OS rights too. Test only with plugins that you write.
- Compile a component once and instantiate it many times. Compilation is slow. Instantiation is fast.

### Stretch goals
- Add a second WIT interface that the host implements with a simple key-value store, and use it from the plugins.
- Add a plugin that calls HTTP through a host function with an allow-list of hosts.
- Compare the start time and the isolation of a Wasm plugin with a subprocess plugin and a JVM classloader plugin.
