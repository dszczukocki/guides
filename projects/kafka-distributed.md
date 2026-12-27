# Kafka and distributed systems

You use Kafka at work, but you probably use it as a client. In 2026 many backend jobs ask a harder question: what happens when a node dies, a message repeats, or two writes race? These five projects answer that question. Two projects use Kafka as a tool and show its real guarantees. Two projects build the core ideas from scratch: consensus (Raft) and the commit log (a mini broker). One project is a gentler lead-in to consensus: the Gossip Glomers challenges.

Read [Kafka topic and event design antipatterns](../kafka-topic-and-event-design-antipatterns.md) first. It explains topic design, keys, event shape and common mistakes. The first two projects here build on it.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | Transactional outbox with Debezium CDC | M | ★★☆ | Dual-write problem, CDC, Kafka Connect, at-least-once delivery, idempotent consumers |
| 2 | Idempotent payment event processor | M | ★★☆ | Idempotency keys, Kafka transactions and their limits, retry topics, DLQ, chaos tests |
| 3 | Raft consensus from scratch | L | ★★★ | Consensus, leader election, log replication, fault injection, deterministic testing |
| 4 | Mini Kafka-style commit-log broker | L | ★★★ | Append-only log, sparse index, retention, TCP protocol, consumer offsets |
| 5 | Gossip Glomers: distributed systems challenges in Go | M | ★★☆ | Message passing, partitions, gossip, retries, eventual consistency, Maelstrom |

Suggested order: 1, then 2, then 5, then 4, then 3. Project 5 is the lead-in to project 3. Project 3 is the hardest. Projects 3 and 4 are independent of each other.

---

## 1. Transactional outbox with Debezium CDC

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Java, Docker, basic Kafka usage, [Kafka topic and event design antipatterns](../kafka-topic-and-event-design-antipatterns.md)

### Description
You build an order service in Java 25. When a client creates an order, the service must save the order in Postgres and publish an `OrderCreated` event to Kafka. A direct write to both systems is a dual write. One of the two writes can fail, and then the database and Kafka disagree.

The transactional outbox pattern fixes this. The service writes the order row and an `outbox` row in one database transaction. Debezium reads the Postgres write-ahead log (WAL) through logical replication. It publishes each outbox row to Kafka. Debezium runs inside Kafka Connect and includes an outbox event router transformation for this pattern. Companies use this pattern for order, payment and inventory events.

### Why this project is worth it
- You learn why "save, then publish" is unsafe, and you can prove it with a test.
- You learn how change data capture (CDC) works. This knowledge transfers to search indexing, cache invalidation and data pipelines.
- You learn that the pattern gives at-least-once delivery. So every consumer must handle duplicates. This is the base for project 2.
- Interviewers ask about the outbox pattern often. You can show a working system.

### Suggested tech stack
- Java 25, Spring Boot or plain JDBC — the service itself; use what you know
- Postgres with `wal_level=logical` — the source of the outbox rows and the WAL
- Kafka (KRaft mode) and Kafka Connect — the transport
- Debezium Postgres connector with the outbox event router — the CDC part
- Docker Compose — runs the whole stack locally
- Testcontainers — repeatable integration tests

### Expected outcomes
- A running stack: order service, Postgres, Kafka, Kafka Connect with Debezium.
- A test that creates orders while Kafka Connect is stopped, then starts it, and shows that no event is lost.
- A consumer that ignores duplicate events.
- At the end you can explain: the dual-write problem, the outbox table, logical replication slots, at-least-once delivery, and why the event ID makes consumers idempotent.

### Plan of actions
1. **[Mandatory]** Write the order service with a `POST /orders` endpoint. Save the order in Postgres — done when you can create and read an order.
2. **[Mandatory]** Show the dual-write problem. Publish to Kafka directly after the commit. Make the kill repeatable: add a test hook or a failure flag that throws (or exits the process) after the commit and before the publish — done when you have an order with no event.
3. **[Mandatory]** Add an `outbox` table. Write the order row and the outbox row in one transaction — done when a failed transaction leaves neither row.
4. **[Mandatory]** Configure Postgres for logical replication. Start Kafka Connect and register the Debezium Postgres connector — done when row changes appear in a Kafka topic.
5. **[Mandatory]** Configure the outbox event router. Route by aggregate type, use the aggregate ID as the Kafka key, and send the event ID as a message header (the router adds an `id` header by default; `table.fields.additional.placement` can add more fields as headers) — done when order events arrive in the order topic (for example `outbox.event.order`) with a clean JSON payload.
6. **[Mandatory]** Write a consumer. Store processed event IDs in a table and skip repeated IDs — done when a replayed event causes no second effect.
7. **[Mandatory]** Test failure. Stop Kafka Connect, create 1000 orders, start Kafka Connect again — done when the consumer sees all 1000 events and no event is missing.
8. **[Optional]** Delete old outbox rows with a scheduled job — done when the table stays small and Debezium still works.
9. **[Optional]** Use the Avro or JSON Schema format with a schema registry — done when a consumer reads events with a versioned schema.

### Pitfalls and tips
- Debezium creates a replication slot in Postgres. The database keeps WAL files until the connector reads them. If the connector stops for a long time, the disk fills. Monitor the slot lag.
- Delivery is at-least-once. After a connector restart, Debezium can send an event twice. Put a unique event ID in every outbox row and check it in the consumer.
- Keep ordering in mind. Kafka guarantees order only inside one partition. Use the aggregate ID as the key so all events of one order go to the same partition.
- Do not put the whole database row in the event by default. Design the event as a public contract. See the antipatterns guide in this repository.
- The outbox table needs a cleanup plan. Delete rows after Debezium reads them, or partition the table by time.

### Stretch goals
- Compare with a polling publisher (a job that reads the outbox table). Measure latency and database load.
- Add an `inbox` table on the consumer side and write both in one transaction.

---

## 2. Idempotent payment event processor

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Java, Kafka basics, project 1 (recommended), [Kafka topic and event design antipatterns](../kafka-topic-and-event-design-antipatterns.md)

### Description
You build a Java 25 service that consumes `PaymentRequested` events from Kafka and calls a payment backend. The backend is a simple fake service that you write. The service must charge each payment exactly once, even when messages repeat, consumers crash or the backend times out.

You implement idempotency keys with a dedupe store in Postgres. Optionally, you use Kafka transactions and learn where they stop. You add retry topics with delays and a dead-letter topic (DLQ). You handle poison pills (messages that always fail). Then you break the system on purpose: you kill consumers and cut the network with Toxiproxy.

### Why this project is worth it
- "Exactly once" is the most misunderstood idea in messaging. You will see the real limits in your own tests.
- Payment, billing and inventory systems all need these patterns. This is daily work for senior backend developers.
- You learn to test failure, not only the happy path. Chaos tests are a strong portfolio item.

### Suggested tech stack
- Java 25 with the Apache Kafka client — control over offsets and transactions
- Postgres — the dedupe store, with a unique constraint on the idempotency key
- Kafka (KRaft mode), Docker Compose — local environment
- Toxiproxy — injects latency, timeouts and cut connections
- Testcontainers and JUnit — automated tests

### Expected outcomes
- A processor that gives one charge per idempotency key, proven by tests with duplicates and crashes.
- A retry flow with increasing delays, and a DLQ with the failed message and the error reason.
- A chaos test report: what you broke, what happened, what you fixed.
- At the end you can explain: why Kafka transactions give exactly-once only for read-process-write inside Kafka, why an external call (HTTP, database) is outside that guarantee, and how an idempotency key closes the gap.

### Plan of actions
1. **[Mandatory]** Write the fake payment backend with a `charge(key, amount)` call. The backend stores each key. A repeated key returns the first result and does not charge again. Count calls and real charges per key separately — done when a repeated key gives two calls and one charge.
2. **[Mandatory]** Write the consumer with manual offset commit. Commit only after the charge succeeds — done when a crash before the commit causes a redelivery.
3. **[Mandatory]** Add the dedupe store. Before the charge, insert the idempotency key with status `PENDING` (unique constraint). After the charge, set the status to `DONE` and store the result. If the insert conflicts with a `DONE` row, skip the message. If it conflicts with a `PENDING` row (a redelivery), do not skip: see step 4 — done when 100 duplicate messages cause exactly one real charge in the backend.
4. **[Mandatory]** Handle the crash window. A crash can happen after the `PENDING` insert and before the `DONE` update. On redelivery, a `PENDING` key means "charge again with the same key". The backend from step 1 returns the first result for a repeated key, so the retry is safe: two calls, one real charge. Do not skip a `PENDING` key: that loses the payment — done when a kill-and-restart test shows exactly one real charge in the backend, not zero and not two. The number of calls can be higher than one.
5. **[Mandatory]** Add retry topics (for example 10 seconds, 1 minute, 10 minutes) and a DLQ. Classify errors as retryable or not — done when a timeout goes to a retry topic and a malformed message goes straight to the DLQ.
6. **[Mandatory]** Handle poison pills. A deserialization error must not block the partition. With the plain Kafka client, `poll()` throws `RecordDeserializationException`. Either read raw bytes with `ByteArrayDeserializer` and deserialize in your own code, or catch the exception and `seek` past the bad offset — done when a bad message reaches the DLQ and later messages continue.
7. **[Mandatory]** Add chaos tests. Kill the consumer at random times during a run of 10,000 payments. Done when the backend shows exactly one real charge per key (not one call per key), with no key at zero. Adding Toxiproxy latency and timeouts between the service and the backend is optional; do it if you have time.
8. **[Optional]** Use a Kafka transaction (`transactional.id`, `read_committed`) to consume a payment event and produce a `PaymentCompleted` event atomically — done when a crash never leaves a result event without an offset commit.
9. **[Optional]** Write a short report that shows which failures the transaction fixes and which it does not — done when the report has test evidence for both.

### Pitfalls and tips
- Kafka exactly-once semantics work inside Kafka: consume, process, produce, and commit offsets in one transaction. A call to an HTTP service or a database is not part of that transaction. You need an idempotency key for external effects.
- The idempotency key works only if the backend supports it. If a real backend has no idempotency-key support, you cannot get exactly-once for the external effect. Then you must query the backend state before you retry a `PENDING` key (reconciliation).
- Check the dedupe key and do the effect in a safe order. A "check, then insert" without a unique constraint has a race condition. Use the database constraint as the lock.
- Retry with a delay in a topic, not with `sleep` in the consumer. A long sleep exceeds `max.poll.interval.ms` and triggers a rebalance. The consumer of a retry topic must still wait before it processes a message. Compare the record timestamp with the clock, and use `pause()` and `resume()` on the partition while you wait. Keep calling `poll()` so the consumer stays in the group. Do not move the `sleep` into the retry consumer.
- A retry topic can change the order of events for one key. Decide if your payments need strict order. If they do, retry in place and block the partition, or design the events so that order does not matter.
- Put the error reason, the original topic, partition and offset in the DLQ message headers. Without them nobody can replay the message.

### Stretch goals
- Add a replay tool that reads the DLQ and republishes selected messages.
- Add an expiry for dedupe rows and discuss the risk of a duplicate that arrives after the expiry.

---

## 3. Raft consensus from scratch

**Size:** L · **Difficulty:** ★★★ · **Prerequisites:** Go (or willingness to learn it quickly; see the [Go projects page](go.md)), basic concurrency, [project 5 (Gossip Glomers)](#5-gossip-glomers-distributed-systems-challenges-in-go) (recommended lead-in), project 4 is helpful but not required

### Description
You implement the Raft consensus algorithm in Go. Raft lets a group of servers (usually 3 or 5) agree on one ordered log, even when some servers crash or the network drops messages. You follow Figure 2 of the Raft paper ("In Search of an Understandable Consensus Algorithm"). You build leader election and log replication. On top of the log you build a small replicated key-value store (a state machine). You test it with injected faults: lost messages, delayed messages, partitions and crashes.

The MVP has no snapshots and no membership changes. etcd, Consul and CockroachDB use Raft. Kafka itself uses a Raft-based protocol (KRaft) for its metadata.

### Why this project is worth it
- Consensus is the core of modern distributed databases and coordination services. After this project you can read the etcd or KRaft design with understanding.
- You learn to find bugs that appear only under rare message orderings. This skill transfers to all concurrent and distributed code.
- You learn to build deterministic tests for non-deterministic systems. This is rare and valuable.
- Raft is a strong interview and portfolio topic.

### Suggested tech stack
- Go — the standard library fits this problem well
- A Raft core written as a single-threaded state machine, in the style of etcd/raft: a `Step(message)` method and a `Tick()` method take explicit inputs. Messages to send collect inside the core, and the caller reads them (etcd/raft does this through `Ready()`). The core has no goroutines and no real clock
- A simulator loop (your own, in memory) — delivers messages and ticks in seeded random order, and drops, delays, duplicates and reorders messages in tests
- Go `testing` package with the `-race` flag — finds data races in the real-transport wrapper
- Goroutines, channels and locks — only in the wrapper that connects the core to a real transport
- Go `net/rpc` or plain TCP with JSON — a real transport for the optional step
- The Raft paper and the Raft visualization on raft.github.io — the specification and a mental model

### Expected outcomes
- A Raft library with leader election and log replication that passes your fault-injection tests.
- A replicated key-value store: a write on the leader appears on all live servers, and survives a leader crash.
- A test suite that runs thousands of random fault scenarios and checks the Raft safety properties.
- At the end you can explain: terms, the election restriction, why a leader commits only entries of its own term by counting replicas, log matching, and why a majority quorum prevents two leaders in one term.

### Plan of actions
1. **[Mandatory]** Read the Raft paper sections 1 to 5 and Figure 2. Write the server state (current term, voted for, log, commit index, last applied) as Go types — done when every field in Figure 2 has a place in your code.
2. **[Mandatory]** Build the simulator. One loop, with no goroutines, calls `Step` and `Tick` on each server and delivers messages. It must let tests drop, delay, duplicate and partition — done when a test can cut one server off from the others.
3. **[Mandatory]** Implement leader election: randomized election timeouts, `RequestVote`, and the heartbeat (`AppendEntries` with no entries) — done when a 3-server cluster elects one leader and elects a new one after you stop the leader.
4. **[Mandatory]** Implement log replication: `AppendEntries` with the consistency check, conflict handling, and the commit index — done when a command sent to the leader reaches all servers in the same order.
5. **[Mandatory]** Apply committed entries to a key-value state machine. Add `Get`, `Put` and `Delete` through the leader — done when a client reads its own writes.
6. **[Mandatory]** Persist the term, the vote and the log. A restarted server must reload them — done when a server restart does not cause two votes in one term.
7. **[Mandatory]** Write the fault tests. Use a seeded random number generator in the simulator and logical ticks instead of real time, so a failing run can be repeated — done when a failing seed reproduces the same failure every time.
8. **[Mandatory]** Check the safety properties after every random run: one leader per term, committed entries never change, and all servers apply the same sequence — done when 1000 random runs pass. Run the whole suite with `-race` too.
9. **[Optional]** Connect the core to a TCP transport with goroutines. Run its tests with `-race` — done when 3 processes elect a leader and replicate a `Put`.
10. **[Optional]** Add a client session ID and a request number so that a repeated client command runs once — done when a retried `Put` has one effect.
11. **[Optional]** Add log compaction with snapshots — done when a server that is far behind catches up from a snapshot.

### Pitfalls and tips
- Follow Figure 2 literally. Most bugs come from "small improvements" to the algorithm. The paper is precise for a reason.
- A leader must not commit an entry from an older term by counting replicas. It commits such an entry only after it commits a newer entry from its own term. The paper explains this in Figure 8. If you skip this rule, committed entries can be lost after a crash.
- Reset the election timer only in the right cases: on a valid `AppendEntries` from the current leader, when you grant a vote, and when you start an election as a candidate. A reset in other cases can cause endless elections.
- Keep the core single-threaded: all input goes through `Step` and `Tick`, and all output is collected as messages that the caller reads. Goroutine scheduling is not under your control, so a seed cannot replay it. This design is what makes seeds work.
- In the real-transport wrapper, hold a lock while you change state, but never while you send a message or wait on a channel. A lock held across a send causes deadlocks that are hard to find.
- Real time makes tests flaky. Use logical ticks and a seeded random generator from the first day. You cannot add them later without a big rewrite.
- Do not call the implementation correct because the happy path works. Most Raft bugs appear only with message loss, reordering and restarts.

### Stretch goals
- Add cluster membership change (single-server changes are the simpler method).
- Check your client operations for linearizability with a checker such as Porcupine.

---

## 4. Mini Kafka-style commit-log broker

**Size:** L · **Difficulty:** ★★★ · **Prerequisites:** Rust or Go, file I/O, TCP sockets, Kafka usage as a client, [storage engine project](rust.md#3-storage-engine-kv-store-with-wal-and-crash-recovery) (recommended if you choose Rust). If you do not know Rust yet, choose Go. Learning Rust during this project stretches the L estimate.

### Description
You build a single-node message broker in Rust or Go. It stores messages in a segmented append-only log, like Kafka does. You add a sparse offset index, retention, a simple binary TCP protocol, stored consumer offsets and one simplified consumer group. There is no replication: one broker only.

This is the storage model behind Kafka and Redpanda. A commit log is also the idea behind database write-ahead logs. After this project the Kafka documentation about segments, indexes and offsets is clear to you.

### Why this project is worth it
- You learn why Kafka is fast: sequential writes, the OS page cache, and batching.
- You learn the real meaning of offset, segment, retention, compaction and consumer group.
- You practice file formats, crash recovery and network protocols. These are core systems-programming skills.
- It makes you a better Kafka user. You will understand configuration values by reasoning, not by memory.

### Suggested tech stack
- Rust or Go — pick one; both give control over bytes and files
- Plain TCP sockets — your own length-prefixed binary protocol
- Files on disk with one file per segment — the storage model
- A CRC32 checksum for each record — detects a damaged or half-written record. Kafka uses CRC32C (a different polynomial). CRC32 is fine here
- A small command-line client — produce and consume for tests
- A benchmark tool of your own — measure throughput and latency

### Expected outcomes
- A broker that accepts `Produce`, `Fetch`, `ListOffsets` and `CommitOffset` requests from your client.
- A log that survives a kill during a write: after restart, the broker removes a partial last record and continues.
- A throughput measurement (messages per second, with batch size varied).
- At the end you can explain: segments, base offsets, sparse indexes, how a fetch finds an offset in `O(log n)`, retention by size and age, `fsync` trade-offs, and (if you do step 9) how a consumer group assigns partitions.

### Plan of actions
1. **[Mandatory]** Define the record format: length, CRC32, offset, timestamp, key, value. Write functions to encode and decode it — done when a round-trip unit test passes.
2. **[Mandatory]** Implement one append-only segment file. Append records and assign increasing offsets — done when you can read a record back by file position.
3. **[Mandatory]** Add segment rolling. Start a new segment when the active one reaches a size limit. Name each file by its base offset — done when 1 million records create several segment files.
4. **[Mandatory]** Add a sparse offset index per segment. It stores one entry per N bytes. Find an offset with binary search and then a short scan — done when a fetch of any offset reads only a small part of a segment.
5. **[Mandatory]** Add crash recovery. On start, scan the last segment, check the CRC and cut the file at the first bad record. Also rebuild the sparse index of that segment, or cut it to match, so no index entry points past the end of the file — done when a test that kills the process in a write loop always restarts cleanly.
6. **[Mandatory]** Add the TCP protocol with `Produce`, `Fetch` and `ListOffsets` requests. Use a length prefix and a request ID — done when the CLI client produces and consumes across processes.
7. **[Mandatory]** Add retention. Delete whole old segments by age or total size — done when old segments disappear and fetch returns a clear error for a deleted offset.
8. **[Mandatory]** Store consumer offsets for each group, topic and partition in a durable file. A fixed partition ID (0) is enough for the MVP. Add a `CommitOffset` request — done when a consumer resumes at the right offset after a broker restart.
9. **[Optional]** Add topics with several partitions first. Then add one simplified consumer group. Members join, and the broker assigns partitions evenly. A member that stops sending heartbeats is removed and its partitions move — done when stopping one consumer causes its partitions to move to another member.
10. **[Optional]** Compare your throughput and the effect of `fsync` per batch with a real Kafka broker on the same laptop — done when you have a table with numbers and a short explanation.

### Pitfalls and tips
- A write to a file is not a write to disk. The OS buffers data. Call `fsync` to make data durable, and know that it costs a lot. Decide when to call it (each record, each batch, or on a timer) and measure the result.
- A crash can leave a half-written record at the end of a segment. The CRC and the length field let you detect it. Test this with real kills, not only with unit tests.
- Keep the first version single-threaded in the write path. One writer per log removes most locking problems. Add concurrency only for reads.
- Do not try to copy the Kafka wire protocol. It is large. A simple protocol of your own teaches the same ideas.
- Use a partition as a directory with segments inside. Add topics with several partitions only after the single-partition case works.

### Stretch goals
- Add log compaction by key.
- Add zero-copy transfer for fetch (`sendfile`) and measure the gain.
- Add a second broker with simple leader-follower replication, then read project 3 to see why simple replication is not safe.

---

## 5. Gossip Glomers: distributed systems challenges in Go

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Go (see the [Go projects page](go.md)), JSON, basic concurrency. This project is the recommended lead-in to [project 3](#3-raft-consensus-from-scratch).

### Description
You solve the Gossip Glomers challenges from Fly.io in Go. Each challenge is a small node program. Nodes read JSON messages from standard input and write JSON messages to standard output. Maelstrom, the test tool from the Jepsen project, starts several nodes. It sends client requests, injects network partitions and checks the results.

You do the first challenges: echo, unique ID generation, broadcast and grow-only counter. The broadcast challenge has several parts. You first make it correct on a reliable network. Then you make it survive partitions. Then you reduce the number of messages and the latency. These parts teach the base of distribution: messages get lost, nodes cannot agree on time, and every design is a trade-off between consistency, availability and cost.

### Why this project is worth it
- You get the first hands-on contact with partitions, retries, gossip and eventual consistency, before you write consensus.
- You learn a test tool that checks a system from outside and reports a failure with a history.
- You learn to reason about message cost and latency with numbers from the tool.
- Project 3 becomes much easier: you already know the message model and the fault model.

### Suggested tech stack
- Go and the Maelstrom Go library (`github.com/jepsen-io/maelstrom/demo/go`, package `maelstrom`) — the node program and the message handling
- Maelstrom — runs the cluster, injects faults and checks the results. It needs a JVM, Graphviz and gnuplot
- Go `testing` package — unit tests for your own logic, such as the gossip batching
- A sequential key-value service that Maelstrom provides (`seq-kv`) — shared storage for the counter challenge

### Expected outcomes
- Four passing Maelstrom workloads: echo, unique IDs, broadcast with partitions, and grow-only counter.
- A broadcast node that passes under partitions, with a measured message count and latency that you reduced.
- A short note for each challenge: what you tried, what failed and why.
- At the end you can explain: why a node cannot trust its clock, how gossip spreads data, why a retry needs idempotent handling, and what eventual consistency guarantees.

### Plan of actions
1. **[Mandatory]** Install Maelstrom and run the Echo challenge in Go — done when Maelstrom reports a valid result for the echo workload.
2. **[Mandatory]** Solve unique ID generation without coordination between nodes. Combine the node ID and a local counter — done when the workload passes with a partition active.
3. **[Mandatory]** Solve broadcast on a single node, then on several nodes. Send each new value to the neighbours — done when all nodes return all values on a reliable network.
4. **[Mandatory]** Make broadcast survive partitions. Retry messages that get no acknowledgement. Ignore values that you already know — done when the workload passes with partitions active.
5. **[Mandatory]** Reduce the cost. Batch values and gossip on a timer. Measure messages per operation and the latency in the Maelstrom output — done when you meet a target that you set before you start, for example fewer than 30 messages per operation.
6. **[Mandatory]** Solve the grow-only counter with the `seq-kv` service. Handle the compare-and-set failure with a retry — done when the workload passes with partitions active.
7. **[Optional]** Do the Kafka-style log challenge from the same series — done when the workload passes. This links to project 4.
8. **[Optional]** Do the totally-available transactions challenge — done when the workload passes at the weaker consistency level that the challenge asks for.

### Pitfalls and tips
- Maelstrom is the judge. A passing run on your laptop with no faults proves little. Always run the partition variant.
- A node handles requests in parallel in Go. Protect the shared state with a mutex. Do not hold the mutex while you send a message or wait for a reply.
- A retry loop can flood the network. Use a delay between retries and send messages in batches. Check the message count after each change.
- Read the failure output and the history that Maelstrom writes. The history shows the exact order of operations that broke your design.

### Stretch goals
- Compare two broadcast topologies (for example a grid and a tree). Explain the difference in latency and message count.
- Write a Maelstrom node for the `lin-kv` workload as a first step toward project 3.
