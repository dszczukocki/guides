# Computer science foundations that pay off

Frameworks change every few years. The ideas below do not. Git stores data as a graph of hashed objects. Every config language and query engine has a parser and an evaluator. Regular expressions can bring down a service. Time zones break billing and calendars. Sync engines for offline-first apps use CRDTs. The five projects below turn these ideas into small programs that you write yourself. Each project gives you a mental model that you use in code review, design review and interviews.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [Write your own Git](#1-write-your-own-git) | M | ★★☆ | content-addressable storage, Git object model, zlib, SHA-1, refs, interoperability |
| 2 | [Tree-walking interpreter for a small language](#2-tree-walking-interpreter-for-a-small-language) | L | ★★☆ | lexer, recursive-descent parser, AST, environments, closures, error reporting |
| 3 | [Linear-time regex engine](#3-linear-time-regex-engine) | M | ★★☆ | Thompson NFA, state-set simulation, catastrophic backtracking, ReDoS |
| 4 | [Time-zone-correct recurring events](#4-time-zone-correct-recurring-events) | S | ★★☆ | `java.time`, DST gaps and overlaps, RRULE, property-based tests |
| 5 | [Local-first notes with CRDTs](#5-local-first-notes-with-crdts) | M | ★★★ | CRDTs, convergence, offline sync, Automerge or Yjs, relay server |

Recommended order: 1, 3, 4, 2, 5. Projects 1, 3 and 4 are short and independent. Project 2 is the longest. Project 5 is the hardest and works best last.

---

## 1. Write your own Git

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Git at user level. Basic Python. Read the [daily Git guide](../git/git-daily-hands-on-guide.md) first, or know the same commands.

### Description
Build `mygit`, a command-line tool in Python 3.15. It implements a small part of Git: `init`, `hash-object`, `cat-file`, `write-tree`, `commit-tree`, `log` and simple refs (`HEAD` and branches). The tool writes the real Git on-disk format. The real `git` program must read your repository, and your tool must read repositories that `git` creates.

Git is a content-addressable store. Every file, directory and commit is an object. The name of an object is the hash of its content. This design is the base of Git, and similar designs appear in Docker image layers, Nix, IPFS and build caches.

### Why this project is worth it
- You learn why Git is fast, why history is immutable, and why a branch is only a file with a hash inside.
- You stop treating `rebase`, `reset` and `reflog` as magic. You see that they move pointers over a graph of objects.
- You practise binary formats, hashing and compression. These skills transfer to any storage code.
- Interop testing against a real tool is a strong portfolio signal. The test oracle is `git fsck` and `git log`.

### Suggested tech stack
- Python 3.15 with the standard library only — `hashlib`, `zlib`, `pathlib` and `argparse` are enough.
- `pytest` — fast tests with temporary directories.
- The real `git` program — the reference for every output byte.

### Expected outcomes
- A tool that creates a repository, stores files and commits, and prints history.
- `git fsck` reports no errors on a repository that your tool wrote.
- `git cat-file -p` prints your commits and trees correctly.
- At the end you can explain: blob, tree and commit objects; why the same content gets the same hash; what a ref is; what `HEAD` is; why a commit hash changes when a parent changes.

### Plan of actions
1. **[Mandatory]** Implement `init`. Create `.git/objects`, `.git/refs/heads` and a `HEAD` file that contains `ref: refs/heads/main`. Done when `git status` runs in the new directory without errors. A `.git` without a `config` file works: Git treats a missing config as repository format version 0.
2. **[Mandatory]** Implement `hash-object -w`. An object is the header `blob <size>` followed by a NUL byte and the content. Compute the SHA-1 of the whole byte string. Compress it with zlib. Write it to `.git/objects/<first 2 hex>/<other 38 hex>`. Done when your hash equals the output of `git hash-object` for the same file.
3. **[Mandatory]** Implement `cat-file -p` for blobs. Done when it prints a file that `git hash-object -w` stored.
4. **[Mandatory]** Implement `write-tree`. In the MVP it reads the working directory, not an index. Skip the `.git` directory. A tree entry is `<mode> <name>` followed by a NUL byte and the raw 20-byte hash. Sort entries by name. Use mode `100644` for files and `40000` for directories. Done when your tree hash equals the hash from `git write-tree` after you run `git add -A` on a copy of the same directory. Use a test directory with regular, non-executable files only. Git writes mode `100755` for executable files and `120000` for symlinks, and it does not track empty directories.
5. **[Mandatory]** Implement `cat-file -p` for trees and `commit-tree`. A commit holds a tree, zero or more parents, author, committer and a message. Done when `git cat-file -p` shows your commit.
6. **[Mandatory]** Implement refs. Update `.git/refs/heads/main` after a commit. Resolve `HEAD` to a commit hash. Done when `git log` shows the history that your tool wrote.
7. **[Mandatory]** Implement `log`. Walk the parent links from `HEAD` and print each commit. Done when your output matches `git log --format=%H%n%s` for a repository with at least five commits.
8. **[Mandatory]** Write interop tests. Create repositories with your tool and with `git`. Read each one with the other tool. Run `git fsck` after every test. Done when all tests pass.
9. **[Optional]** Implement a simple index (staging area) and an `add` command. Skip the full index format at first. Use a plain file of paths and hashes, then move to the real format.
10. **[Optional]** Implement `checkout` of a commit into the working directory.

### Pitfalls and tips
- Hash the bytes, not the text. Open files in binary mode. A newline conversion changes the hash.
- The tree entry stores the hash as 20 raw bytes. The object file name uses 40 hex characters. Mixing these two forms is the most common bug.
- Git sorts tree entries by name, and it compares directory names as if they end with `/`. Test with names such as `a`, `a.txt` and a directory `a`.
- Commit timestamps and time zones change the hash. For repeatable tests, set the author, the committer and the date in fixed values. Real Git reads `GIT_AUTHOR_DATE` and `GIT_COMMITTER_DATE` for this.
- Newer Git can use SHA-256 repositories. Use the default SHA-1 format and ignore SHA-256 in the MVP.
- Never run the tool on a repository that you care about. Use temporary directories.

### Stretch goals
- Read packfiles. Start with the pack index and non-delta objects.
- Implement a three-way merge for text files.

---

## 2. Tree-walking interpreter for a small language

**Size:** L · **Difficulty:** ★★☆ · **Prerequisites:** Java 25 at a good level. No compiler knowledge is needed.

### Description
Build an interpreter for a small dynamic language. The language has numbers, strings, booleans, variables, functions, closures, `if`, `while` and `print`. The program has three stages: a lexer turns text into tokens, a parser builds an abstract syntax tree (AST), and an evaluator walks the tree and runs it. A REPL lets the user type code and see results.

Interpreters are everywhere in backend work. Examples are rule engines, template engines, expression languages in Spring, config languages such as Jsonnet and CEL, and query languages. The book "Crafting Interpreters" (part 1, the Lox language) is a well-known guide for this project. You can follow its design and write the code in Java without copying it.

### Why this project is worth it
- You learn how a parser works. After this you read grammar files and parser errors with ease.
- You learn lexical scope and closures from the inside. You see that a closure is a function plus a reference to an environment.
- You use modern Java as it was designed to be used: sealed interfaces and records model the AST, and pattern matching for `switch` evaluates it.
- You practise error design. A good error message shows the line, the column and the cause.

### Suggested tech stack
- Java 25 — sealed interfaces, records, pattern matching for `switch` (all final features).
- JUnit 5 — one test per language feature.
- Maven or Gradle — a plain build with no framework.

### Expected outcomes
- A command `lox file.lox` that runs a program, and a REPL.
- A test suite with at least 40 small programs and their expected output.
- Error messages with line and column for syntax errors and runtime errors.
- At the end you can explain: tokens and grammar; precedence and associativity; recursive descent; environments as a chain of maps; closures; why a tree-walking interpreter is slow and what a bytecode VM changes.

### Plan of actions
1. **[Mandatory]** Write the grammar on paper. Use a small BNF for expressions and statements. Done when it covers all language features in the Description.
2. **[Mandatory]** Write the lexer. Produce tokens with type, text, line and column. Done when tests cover numbers, strings, identifiers, operators, comments and an unterminated string error.
3. **[Mandatory]** Model the AST as a sealed interface `Expr` with record implementations. Do the same for `Stmt`. Done when the code compiles and the compiler checks that every `switch` over the AST is complete.
4. **[Mandatory]** Write a recursive-descent parser for expressions. Implement one method per precedence level. Done when `1 + 2 * 3` and `(1 + 2) * 3` give the correct tree.
5. **[Mandatory]** Write the evaluator for expressions with a `switch` that matches on record patterns. Add variables with an environment that has a parent environment. Done when tests for arithmetic, comparison and variable assignment pass.
6. **[Mandatory]** Add statements: `print`, blocks, `if`, `while`. Add error recovery in the parser, so one syntax error does not hide the next one. Done when the parser reports several errors in one run.
7. **[Mandatory]** Add functions and closures. A function value stores its declaration and the environment where it was defined. Done when a counter factory (a function that returns a function) works.
8. **[Mandatory]** Add the REPL and the file runner. Print a runtime error with its line and continue the REPL. Done when a wrong program does not stop the REPL.
9. **[Optional]** Add classes and `this`. Add a variable resolver pass that finds the scope of each variable before the program runs.
10. **[Optional]** Measure the speed of recursive Fibonacci. Compare it with the same code in Java. Explain the difference.

### Pitfalls and tips
- Do not use a regular expression for the whole lexer. A hand-written loop with a `peek` and an `advance` method is simple and gives exact line numbers.
- Closures need the environment at definition time, not at call time. If a counter test returns the same value for every counter, you capture the wrong environment.
- Deep recursion in the interpreter uses the Java stack. A user program with infinite recursion gives a `StackOverflowError`. Catch it and report a clean error.
- Use `switch` without a `default` branch over sealed types. The compiler then tells you when you add a new node and forget to handle it.
- Write the tests first for each feature. A language has many edge cases, and tests keep the work safe.

### Stretch goals
- Replace the tree walk with a bytecode compiler and a stack VM. Compare the speed.
- Add a simple static type check.

---

## 3. Linear-time regex engine

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Basic Go or Rust. Know what a regular expression is. Optional: a Java or Python regex engine for the demo.

### Description
Build a small regex engine that matches in time proportional to the input length. The engine supports literals, `.`, character classes, `*`, `+`, `?`, alternation `|` and groups for grouping only. The engine converts the pattern to a Thompson NFA (non-deterministic finite automaton). It then runs all active states together, one input character at a time. It never goes back. Then you show the problem: a backtracking engine, such as Python `re`, can take exponential time on a pattern such as `(a+)+$` with the input `aaaa...ab`. Python `re` is the default engine for the demo. If you use Java, check first that the pattern is slow on your JDK. Modern JDKs short-cut some nested-quantifier cases. If it is not slow, use Python for the demo.

This is the ReDoS problem (regular expression denial of service). It caused real outages in production services. Go `regexp` and Google RE2 use the linear-time method. The Rust `regex` crate uses the same idea.

### Why this project is worth it
- You learn the link between regular expressions and finite automata. This is theory that you use directly.
- You can explain why one regex can freeze a server, and how to find such patterns in code review.
- You understand why Go and Rust do not support some features, such as backreferences. These features need backtracking.
- The project is short and gives a clear measurement: a graph of match time against input size.

### Suggested tech stack
- Go or Rust — your choice. Go has a very small setup. Rust has algebraic types that fit an NFA well.
- Python `re` — the default backtracking engine for the demo. Java `java.util.regex` is possible, but check that the pattern is slow on your JDK.
- A benchmark tool — `testing.B` in Go, or the `criterion` crate in Rust.

### Expected outcomes
- A library with a `Match(pattern, input)` function that passes a test table.
- A graph or table that shows linear time for your engine and exponential time for a backtracking engine.
- At the end you can explain: NFA and DFA; why state-set simulation is `O(pattern size × input size)`; what causes catastrophic backtracking; which regex features need backtracking.

### Plan of actions
1. **[Mandatory]** Write the parser. Convert the pattern to postfix form or to an AST. Support concatenation, `|`, `*`, `+`, `?`, `.`, character classes and parentheses. Done when invalid patterns return an error and do not crash.
2. **[Mandatory]** Build the NFA from the AST. Use Thompson construction. Each operator gives a small fragment with one start and one end. Done when you can print the NFA of `a(b|c)*d` and check it by hand.
3. **[Mandatory]** Write the simulation. Keep a set of current states. For each input character, move all states and follow the epsilon (empty) transitions. Done when a test table with at least 30 cases passes.
4. **[Mandatory]** Compare your results with the Go `regexp` package or the Rust `regex` crate on random patterns and inputs. Make the semantics match first: in Go, `.` does not match `\n` by default, and both libraries are leftmost-first and match unanchored unless you add `^...$`. Done when no difference remains for the supported syntax.
5. **[Mandatory]** Write the ReDoS demo. Run `(a+)+$` against `aaaa...ab` with growing input length in Python `re` (use `re.search`). Measure the time. Done when you see exponential growth, for example at length 25 to 30. If you use another engine and the time stays flat, switch to Python.
6. **[Mandatory]** Run the same case on your engine and on the Go `regexp` package or the Rust `regex` crate. Done when your measurements show linear growth.
7. **[Optional]** Add lazy DFA construction. Cache DFA states while matching. Measure the speed gain.
8. **[Optional]** Add capture groups with the Pike VM method.

### Pitfalls and tips
- Run the ReDoS demo only on your own machine, with small inputs. Increase the length in small steps. Set a timeout. One extra character can double the time.
- Add a state to the set only once per step. If you skip this check, the epsilon loops of `(a*)*` never end.
- `java.util.regex` in JDK 9 and later has a short-cut for some nested quantifiers. It is still a backtracking engine, and other patterns still blow up. Do not trust this in production code. Test your own version.
- Match semantics matter. "Does the whole string match" and "does a part of the string match" are two different functions. Write tests for both.
- Leftmost-longest and leftmost-first rules give different results with alternation. Choose one and document it.

### Stretch goals
- Convert your NFA to a DFA and minimise it.
- Add a fuzz test that compares your engine with the Go `regexp` package or the Rust `regex` crate.

---

## 4. Time-zone-correct recurring events

**Size:** S · **Difficulty:** ★★☆ · **Prerequisites:** Java 25. Basic knowledge of `java.time`. JUnit 5.

### Description
Build a library that expands a recurring event into concrete instants. The input is a start time in a named time zone and a small subset of the RRULE format from RFC 5545 (the iCalendar standard). The subset covers `FREQ` (`DAILY`, `WEEKLY`, `MONTHLY`), `INTERVAL`, `BYDAY` (only with `FREQ=WEEKLY`; no ordinal forms such as `2MO` or `-1FR` in the MVP), `COUNT` and `UNTIL`. The output is the list of occurrences as `ZonedDateTime` values. The library must handle daylight saving time (DST) correctly.

This problem exists in calendars, billing cycles, shift schedules, reminder systems and cron-like job schedulers. A meeting at 09:00 in Warsaw must stay at 09:00 local time on both sides of a DST change. The UTC instant changes.

### Why this project is worth it
- You learn the difference between an instant (a point on the time line) and a local date-time (a wall-clock reading). Most time bugs come from a mix of the two.
- You see DST gaps (a local time that does not exist) and overlaps (a local time that happens twice). You choose and document a rule for each case.
- You learn property-based testing. The input space is too big for hand-written examples.
- You can review time code in your team with a clear checklist.

### Suggested tech stack
- Java 25 with `java.time` — `ZoneId`, `ZonedDateTime`, `LocalDateTime`, `Instant`, `ZoneRules`.
- JUnit 5 — normal tests with known dates.
- jqwik — property-based testing on the JUnit Platform.

### Expected outcomes
- A function `expand(rule, start, zone, from, to)` that returns the occurrences in a range.
- Tests for at least these zones: `Europe/Warsaw`, `America/New_York`, `Australia/Lord_Howe` (a 30-minute DST shift) and a zone without DST.
- Properties that hold for random rules and dates.
- At the end you can explain: instant against local time; gap and overlap; why you must store the zone ID and not only the offset; why the time-zone database (tzdb) changes and what that does to future events.

### Plan of actions
1. **[Mandatory]** Define the model: an event has a local start date-time, a `ZoneId` and a rule. Do not store a fixed offset. Done when a short design note says which fields you store and why.
2. **[Mandatory]** Parse the RRULE subset. Reject unknown parts with a clear error. Done when tests cover valid and invalid rules.
3. **[Mandatory]** Generate the occurrences as local date-times first. Then convert each one to the zone. Done when daily, weekly and monthly rules give correct dates in a zone without DST.
4. **[Mandatory]** Handle the gap. Choose one rule, for example "move the event forward by the gap length". `ZonedDateTime.ofLocal` does this by default. Done when a test for 02:30 on the spring DST date passes and shows your rule.
5. **[Mandatory]** Handle the overlap. Choose the earlier or the later offset. `ZonedDateTime` has `withEarlierOffsetAtOverlap` and `withLaterOffsetAtOverlap`. Done when a test for the autumn DST date passes.
6. **[Mandatory]** Handle monthly rules on days that do not exist, such as the 31st. RFC 5545 says to skip those months. Done when a test for a rule on the 31st passes.
7. **[Mandatory]** Write jqwik properties. Examples: occurrences are strictly increasing; every occurrence has the same local time of day, except in a gap; the count never exceeds `COUNT`. Done when the properties pass for 1000 random cases and you fix the bugs they find.
8. **[Optional]** Add an `EXDATE` list. Add a rule that uses `BYSETPOS` with another `BYxxx` part, for example the last weekday of the month: `FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-1`.
9. **[Optional]** Compare your results with a mature library, for example the `ical4j` library, on the same rules.

### Pitfalls and tips
- Never add 24 hours to a `ZonedDateTime` to get "tomorrow". Use `plusDays`, which works on the local date. A day has 23 or 25 hours on a DST change day.
- A far-future event can change its UTC instant after a tzdb update, because governments change DST rules. Store the local time and the zone ID, and compute the instant late.
- Do not use `Date`, `Calendar` or `SimpleDateFormat`. Use `java.time` only.
- Do not call `Instant.now()` inside the logic. The `expand` function gets all times as arguments, so tests stay repeatable.
- RFC 5545 requires `UNTIL` in UTC form when `DTSTART` has a `TZID`. Compare `UNTIL` as an instant, not as a local date-time.
- Some zones have shifts that are not one hour, and some zones changed their standard offset in the past. Test them. They are a good source of bugs.

### Stretch goals
- Support `RECURRENCE-ID` overrides for one changed occurrence in the series.
- Write a short note about how the `ZoneRules` data of the JDK is updated.

---

## 5. Local-first notes with CRDTs

**Size:** M · **Difficulty:** ★★★ · **Prerequisites:** Rust, as in [mgrep](rust.md#1-mgrep-a-ripgrep-style-search-tool) and async Rust with `tokio`, as in the [Redis-compatible server](rust.md#2-redis-compatible-server-on-tokio). Basic knowledge of WebSocket or HTTP. TypeScript is an option only if you already know it. See [Raft from scratch](kafka-distributed.md#3-raft-consensus-from-scratch) in the distributed systems page for a contrast to the consensus approach.

### Description
Build a small notes application that works offline. Two or more replicas edit the same data without a network. When the replicas connect, they merge their changes and all show the same result. No central server decides the order.

The method is a CRDT (conflict-free replicated data type). You implement two simple CRDTs yourself: a last-writer-wins (LWW) register for a note title, and an observed-remove set (OR-Set) for tags. Then you use a mature library, Automerge (Rust core) or Yjs on the TypeScript route, for the note text. A small relay server forwards changes between replicas. It stores no logic about the data.

Local-first software and CRDTs appear in collaborative editors, in Figma-like tools, in offline mobile apps and in some databases.

### Why this project is worth it
- You learn an alternative to consensus. CRDTs give up a global order and get availability and offline work.
- You learn what convergence needs: merge that is commutative, associative and idempotent.
- You see why text editing is hard, and why you should use a library for it.
- You get a design option for features such as offline sync, which you can explain in a design interview.

### Suggested tech stack
- Rust (main route) — you already know it from the Rust projects, and no TypeScript is needed.
- The `automerge` crate (the Automerge Rust core) — a mature CRDT library for text.
- A relay on `tokio` that forwards opaque messages. In the MVP it uses in-memory channels. For the Optional WebSocket step, use `tokio-tungstenite` (or `axum` with WebSocket support).
- `proptest` — property tests for merge laws. This is the default for step 3. A hand-written random generator is also fine.
- Option for learners who already know TypeScript: Node.js with Yjs or Automerge JavaScript packages, the `ws` package for the relay and `fast-check` for property tests. The plan below is the same.

### Expected outcomes
- Two or three replicas that edit offline and then converge to the same state.
- Your own LWW register and OR-Set with tests for the merge laws.
- A relay that forwards changes and does not need to understand them. Network transport and a replay log are Optional.
- At the end you can explain: state-based and operation-based CRDTs; why the merge must be commutative, associative and idempotent; what a tombstone is; the limits of LWW (data loss when clocks differ); why a CRDT does not give strong consistency.

### Plan of actions
1. **[Mandatory]** Implement the LWW register. Each value has a timestamp and a replica ID. The larger pair wins. Done when merging in any order gives the same result.
2. **[Mandatory]** Implement the OR-Set. Each add creates a unique tag. A remove deletes the tags that the replica has seen. Done when a concurrent add and remove on two replicas keeps the added element.
3. **[Mandatory]** Write tests for the merge laws. Check commutativity, associativity and idempotence on random states. Done when the tests pass for 1000 random cases.
4. **[Mandatory]** Write a simulator with 3 replicas. Apply random operations, deliver the messages in random order, with duplicates and delays. Done when all replicas converge after all messages arrive.
5. **[Mandatory]** Add the text of a note with Automerge (Rust route) or Yjs (TypeScript route). Done when two replicas make concurrent edits in different places of the same text and the merge keeps both.
6. **[Mandatory]** Write the relay. It receives changes and sends them to the replicas that are connected now. It does not read the messages. In the MVP, run the relay and all replicas in one process and connect them with `tokio` channels. Done when a connected replica receives the changes of the other replicas, and a replica that was offline converges after it syncs again with a peer.
7. **[Mandatory]** Build a small command-line interface for notes. The title (LWW register) and the tags (OR-Set) must sync through the relay, together with the Automerge text (Rust route) or Yjs text (TypeScript route). Done when an offline edit of title, tags and text syncs later. Saving the local state on disk is Optional: if you skip it, keep the state in memory.
8. **[Optional]** Replace the in-memory channels with a real WebSocket relay and clients. Done when two separate client processes sync through the relay.
9. **[Optional]** Give the relay an append-only log of opaque messages per document. Replay it to a replica when it reconnects. Done when a replica that was offline receives all missed changes without a peer.
10. **[Optional]** Save the local state on disk. Done when a restart keeps all data.
11. **[Optional]** Add a demonstration of the LWW problem. Set one replica clock one hour back and show a lost update. Then replace the timestamp with a hybrid logical clock.
12. **[Optional]** Measure the size of the document history after many edits. Explain the growth and compaction.

### Pitfalls and tips
- LWW depends on clocks. A replica with a wrong clock can win every conflict. Use a replica ID as a tie breaker, and learn about hybrid logical clocks.
- The OR-Set must remember removed tags. Without them, a delayed add message brings back a removed element.
- Delivery can duplicate or reorder messages. Merge must give the same result in all cases. Test this with the simulator, not by hand.
- Do not write your own text CRDT in the MVP. It is a research-level problem. Use a library and study its documentation.
- Convergence is not the same as correctness for the user. Two merged edits can give text that is valid for the CRDT but wrong for a human. Discuss this in your notes.

### Stretch goals
- Add end-to-end encryption, so the relay cannot read the notes.
- Implement a delta-state version of your OR-Set that sends only changes.
