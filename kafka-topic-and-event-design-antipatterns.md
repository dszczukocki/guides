# Recurring Kafka Topic and Event Design Failures in Enterprises

**Baseline:** Apache Kafka 3.7 to 4.x in KRaft mode, plus a Schema Registry. This guide assumes these defaults:

- **Producer:** `acks=all` and `enable.idempotence=true` (since 3.0), `compression.type=none`, `batch.size=16384`, `linger.ms=5` (since 4.0, KIP-1030; `0` before 4.0).
- **Broker and topic:** `cleanup.policy=delete`, `retention.ms=604800000` (7 days), `message.max.bytes` / `max.message.bytes` ≈ 1 MiB, `delete.retention.ms=86400000` (24 hours), `min.insync.replicas=1`, `unclean.leader.election.enable=false`.
- **Consumer:** `enable.auto.commit=true`, `auto.commit.interval.ms=5000`, `max.poll.records=500`, `max.poll.interval.ms=300000`, `group.protocol=classic`. The KIP-848 `consumer` group protocol is GA in 4.0, but you must enable it.
- **Schema Registry:** the compatibility modes (`BACKWARD`, `FORWARD`, `FULL`, `*_TRANSITIVE`) and the subject-name strategies are Confluent Schema Registry terms. Apicurio uses the same mode names.

Defaults change between releases. Verify them against your broker and client versions.

## Contents

- [A. Topic modelling](#a-topic-modelling-and-granularity)
  - [1 Topic per consumer](#1-a-topic-per-consumer-or-per-report-instead-of-per-event-stream)
  - [2 Mega-topic](#2-one-mega-topic-mixing-unrelated-domains-with-no-schema-discipline)
  - [3 Lifecycle split](#3-one-aggregates-lifecycle-split-across-several-topics)
  - [4 Topic per tenant](#4-a-topic-per-tenant-or-per-customer)
- [B. Naming, ownership](#b-naming-ownership-and-environments)
  - [5 Ad-hoc names](#5-ad-hoc-topic-names-with-no-convention-and-no-recorded-owner)
  - [6 Env/region in names](#6-environment-or-region-encoded-inconsistently-in-topic-names)
  - [7 Published vs internal](#7-published-contracts-indistinguishable-from-internal-topics-and-no-deprecation-path)
- [C. Partitioning, keys](#c-partitioning-keys-and-ordering)
  - [8 No key](#8-no-key-where-per-entity-ordering-is-required)
  - [9 Key granularity](#9-wrong-key-granularity-hot-partitions-or-ordering-that-means-nothing)
  - [10 Partition count](#10-partition-count-chosen-arbitrarily-then-changed-on-a-keyed-topic)
  - [11 Ordering across partitions](#11-ordering-assumed-beyond-a-single-partition)
  - [12 Changing key](#12-a-key-that-changes-over-the-entitys-lifetime)
- [D. Retention, compaction](#d-retention-compaction-and-storage)
  - [13 cleanup.policy](#13-cleanuppolicy-mismatched-with-the-topics-purpose)
  - [14 Compaction preconditions](#14-compaction-used-without-its-preconditions-null-keys-unbounded-key-space-missing-tombstones)
  - [15 Replay contract](#15-retention-set-without-a-stated-replay-contract)
- [E. Event payload](#e-event-payload-design)
  - [16 Fat CDC events](#16-fat-cdc-row-events-that-publish-the-producers-database-schema)
  - [17 CRUD events, commands](#17-events-named-after-crud-operations-and-commands-published-as-events)
  - [18 Event granularity](#18-event-granularity-wrong-in-either-direction-notification-only-over-stuffed-chatty-or-deeply-nested)
  - [19 Envelope](#19-no-event-envelope-or-metadata-and-payload-in-the-wrong-places)
- [F. Data types](#f-data-types-and-semantics)
  - [20 Timestamps](#20-timestamp-ambiguity-event-time-ingestion-time-log-append-time)
  - [21 Money](#21-money-as-a-float-without-currency-or-locale-formatted)
  - [22 Enums, null vs absent](#22-unstable-enums-and-undefined-null-versus-absent-semantics)
- [G. Schemas, evolution](#g-schemas-contracts-and-evolution)
  - [23 No enforced contract](#23-no-enforced-schema-contract-hand-rolled-json-or-a-registry-nobody-enforces)
  - [24 Compatibility mode](#24-compatibility-mode-wrong-for-the-direction-of-the-rollout)
  - [25 Incompatible changes](#25-incompatible-field-changes-required-field-with-no-default-rename-repurpose-type-change-in-place)
  - [26 Versioning strategy](#26-no-stated-versioning-strategy-v2-topics-breeding-or-breaking-changes-forced-in-place)
- [H. Delivery, failures](#h-delivery-semantics-duplicates-and-failure-handling)
  - [27 At-least-once, dedup](#27-at-least-once-treated-as-exactly-once-with-no-deduplication-key)
  - [28 acks, retries, transactions](#28-acks-retries-mininsyncreplicas-and-transactions-configured-without-understanding-the-cost)
  - [29 Offset commits](#29-offsets-committed-before-processing-finishes-or-after-an-exception-was-swallowed)
  - [30 Poison messages, DLT](#30-poison-messages-blocking-retries-and-dead-letter-topics-that-lose-the-evidence)
- [I. Consumers, ops](#i-consumers-groups-and-operations)
  - [31 Group id collisions](#31-consumer-group-ids-that-collide-across-environments-or-across-applications)
  - [32 Slow poll loop, rebalances](#32-long-processing-inside-the-poll-loop-and-rebalances-that-destroy-state)
  - [33 Lag monitoring](#33-no-consumer-lag-monitoring-or-alerting)
  - [34 Reprocessing, corrections](#34-reprocessing-done-by-rewinding-the-live-consumer-group-and-no-way-to-correct-a-bad-event)
- [J. Security, PII](#j-security-pii-and-compliance)
  - [35 PII vs erasure](#35-pii-on-long-retention-or-compacted-topics-against-a-right-to-erasure-obligation)
  - [36 PII in names, keys, headers](#36-pii-or-secrets-in-topic-names-keys-or-headers)
  - [37 ACLs, schema reuse](#37-no-per-topic-acls-and-sensitive-fields-leaked-by-reusing-a-schema)
- [K. Size, throughput](#k-payload-size-and-throughput)
  - [38 Huge payloads](#38-multi-megabyte-payloads-on-the-broker)
  - [39 Size limits](#39-size-limits-mismatched-across-broker-producer-and-consumer)
  - [40 Producer defaults](#40-high-volume-paths-left-on-producer-defaults-no-compression-no-batching)
- [Quick checklist](#quick-checklist)

## A. Topic modelling and granularity

### 1. A topic per consumer or per report instead of per event stream

**Problem statement** — A router job copies one stream into a separate topic for each consuming system. Each new consumer then needs a new topic, a router change and one more full copy of the data. Storage grows with each consumer. The copies drift apart after a schema change. When the router fails, all downstream systems stop receiving data at the same time, and none of them gets an error.

**Wrong**

```bash
# one physical copy of the same stream per consuming system
kafka-topics.sh --create --topic orders-for-billing   --partitions 12 ...
kafka-topics.sh --create --topic orders-for-crm       --partitions 12 ...
kafka-topics.sh --create --topic orders-for-analytics --partitions 12 ...
# a router service consumes orders-raw and re-publishes to all three
# new consumer = new topic + router release + another 3x of storage
```

**Fixed**

```bash
kafka-topics.sh --bootstrap-server kafka:9092 --create \
  --topic sales.order.events.v1 --partitions 24 --replication-factor 3 \
  --config min.insync.replicas=2 --config retention.ms=1209600000
# each consumer reads the same topic with its own group and filters by itself:
#   group.id=billing.invoicing.order-events.v1
#   group.id=crm.sync.order-events.v1
# create a derived topic (sales.order.enriched.v1) only when the derived shape
# has its own owner and more than one consumer; never as a per-consumer copy
```

### 2. One mega-topic mixing unrelated domains with no schema discipline

**Problem statement** — All teams write all their events into one shared topic. Each consumer must read and deserialize the full stream, and then discard 90–99% of it. One team's malformed record breaks the deserializer of every consumer group. Topic ACLs cannot express "billing may read orders but not payroll", because orders and payroll are in the same topic.

**Wrong**

```json
// topic: enterprise.events   (all domains, no key, no registered schema)
{"type":"OrderPlaced","payload":{"id":"o-1","total":10.5}}
{"event":"employee_hired","data":{"emp":"e-9","salary":91000}}  // other envelope
{"evt":"stockLow","sku":"S-1"}                                  // no type field
// consumers filter 95% of traffic and one bad record poisons all of them
```

**Fixed**

```bash
# one topic per aggregate stream, one owned contract each
sales.order.events.v1        # key = order_id
hr.employee.events.v1        # key = employee_id
inventory.stock.events.v1    # key = sku
# several event TYPES in one topic are correct WITHIN one aggregate (entry 3).
# rule used in this guide: TopicRecordNameStrategy, one subject per event type.
# Each subject stays FULL_TRANSITIVE, and a new type is a new subject (entry 26):
#   subjects: sales.order.events.v1-com.example.sales.OrderPlaced
#             sales.order.events.v1-com.example.sales.OrderPaid   ... one per type
#   producer: value.subject.name.strategy=
#               io.confluent.kafka.serializers.subject.TopicRecordNameStrategy
#             auto.register.schemas=false, use.latest.version=true
# trade-offs: no subject lists all types, so the topic manifest lists them
# (entry 5). Consumers must deserialize several record types: GenericRecord,
# or specific.avro.reader=true with a class for each type.
# skip unknown types BEFORE deserialization. With
# value.deserializer=KafkaAvroDeserializer and specific.avro.reader=true,
# deserialization runs inside poll(). A type with no generated class makes
# poll() throw RecordDeserializationException, so a header check in the poll
# loop never runs. Use one of these:
#   a) value.deserializer=ByteArrayDeserializer; read the event_type header,
#      skip unknown types, then deserialize known types in your own code.
#   b) wrap KafkaAvroDeserializer; in deserialize(topic, headers, data), check
#      the event_type header and return null (or a marker) for unknown types.
# GenericRecord consumers can deserialize any registered type by schema id,
# so they can skip after deserialization.
# do not use one union value schema under TopicNameStrategy: the union cannot
# get a new branch and stay FULL_TRANSITIVE (entry 26)
```

### 3. One aggregate's lifecycle split across several topics

**Problem statement** — Each event type of one aggregate gets its own topic. Kafka gives no ordering between topics. The topics also drift to different keys and partition counts. Every consumer must then buffer events and handle "paid before placed" in its own state machine. To rebuild the history of one order, a consumer must join three topics, and the join has no reliable order.

**Wrong**

```bash
sales.order.placed.v1     # partitions=12, key=order_id
sales.order.paid.v1       # partitions=6,  key=customer_id   # different key
sales.order.shipped.v1    # partitions=3,  key=null          # no key at all
# consumers join three topics and must handle "shipped before placed",
# which occurs several times a day and is not an error
```

**Fixed**

```json
// topic: sales.order.events.v1, partitions=24, key = order_id for every type
// value = one of OrderPlaced, OrderConfirmed, OrderPaid, OrderShipped,
//         OrderCancelled; one registry subject per type (entry 2)
key:   "o-98765"
value: {"event_type":"OrderPaid","order_id":"o-98765","sequence":3,
        "occurred_at":"2026-03-01T10:00:02.113Z","amount":{"amount":"10.50",
        "currency":"EUR"}}
// one topic, one key, one partition per order -> Kafka guarantees the
// lifecycle order; consumers need no defensive buffering
```

### 4. A topic per tenant or per customer

**Problem statement** — Each tenant gets its own topic, to isolate tenants. Each new tenant adds partitions and replicas, so controller metadata, broker recovery time and failover time grow with the tenant count. Each onboarding needs a topic creation. Consumers must use a regex subscription, and each new matching topic triggers a rebalance. At a few thousand tenants the cluster reaches its partition limits, and the topic layout must be rebuilt while it carries production load.

**Wrong**

```bash
# 6 partitions, RF=3, one topic per tenant
kafka-topics.sh --create --topic orders-tenant-000001 --partitions 6 ...
kafka-topics.sh --create --topic orders-tenant-000002 --partitions 6 ...
# ... 4800 tenants -> 28800 partitions -> 86400 replicas on 6 brokers
# consumers use a regex subscription that reshuffles on every onboarding
```

**Fixed**

```text
topic:   sales.order.events.v1    partitions=24
key:     "o-98765"                # the aggregate id; never the tenant (entry 9)
headers: tenant_id=t-000123, schema_version=1
# tenant_id is also in the value, for filtering and row-level access downstream
# a dedicated topic per tenant is a documented exception: use it only when a
# regulator requires physical separation, or a tenant needs its own retention
# or erasure schedule
```

## B. Naming, ownership and environments

### 5. Ad-hoc topic names with no convention and no recorded owner

**Problem statement** — Each team names topics in its own way, and nobody records an owner. The name then describes a ticket, not a contract. Later, nobody can say who produces to `orders_new_v2_final`, whether it is the source of truth, or whether it is safe to delete. Each change starts with an investigation, and the cluster collects topics that nobody dares to remove.

**Wrong**

```text
orders_new_v2_final       # who owns it, which env, which contract version?
OrdersTopic
temp-topic-jira-4711      # still in production three years later
cdc.public.orders         # the producer's DB schema is the contract
```

**Fixed**

```text
<domain>.<aggregate>.<purpose>.v<major>
sales.order.events.v1               # event stream
sales.order.state.v1                # compacted latest-state snapshot
billing.invoice.commands.v1         # commands, owned by the receiver (entry 17)
# each topic has a manifest in git, next to the code that owns it:
#   topic:      sales.order.events.v1
#   owner:      team-sales-platform (#team-sales, pagerduty SALES-PLAT)
#   producers:  sales-service          # the only principal with WRITE
#   key:        order_id
#   types:      OrderPlaced, OrderConfirmed, OrderPaid, ...   # one subject each
#   contract:   published              # published | internal (entry 7)
#   retention:  14d   compatibility: FULL_TRANSITIVE
```

### 6. Environment or region encoded inconsistently in topic names

**Problem statement** — Some topic names carry an environment prefix, some a suffix, and some nothing. Often non-production workloads also run on the production cluster. Each promotion then needs different topic names per environment, and that configuration is easy to copy wrong. The typical incident is a non-production application that reads production data, which is also a compliance finding.

**Wrong**

```text
# one cluster, four conventions
orders.v1            # prod
test_orders          # someone's test, same cluster, same ACLs
orders_prod_eu       # region in the name, only here
dev.orders.v1        # env prefix, different separator
# a dev deployment once joined a prod consumer group and committed offsets
```

**Fixed**

```properties
# environment is a property of the CLUSTER, never of the topic name
# dev:  bootstrap.servers=kafka-dev.internal:9092   topic=sales.order.events.v1
# prod: bootstrap.servers=kafka-prod.internal:9092  topic=sales.order.events.v1
# identical names in all environments -> a promotion changes one endpoint
# put the region in the name ONLY when topics from two regions meet on one
# cluster. Then let the replication tool set it consistently, e.g. the
# MirrorMaker 2 default policy names the replica eu-west-1.sales.order.events.v1
```

### 7. Published contracts indistinguishable from internal topics, and no deprecation path

**Problem statement** — Nothing marks which topics are published contracts and which are internal working topics. Every principal can read every topic, so other teams also consume topics that the owner treats as an implementation detail. The owner then changes or deletes such a topic, and downstream consumers stop receiving data without a clear error. The owner cannot warn them, because nobody knows who reads the topic.

**Wrong**

```text
sales.order.events.v1          # published contract
sales.order.pricing.v1         # internal working topic, reshaped every month
# the names, the ACLs and the docs do not show the difference
# deletion procedure: delete the topic, then wait for complaints
kafka-topics.sh --bootstrap-server kafka:9092 --delete --topic sales.order.pricing.v1
# 9 consumer groups of other teams read it; they are found after the delete
```

**Fixed**

```text
# the contract class is in the manifest (entry 5), and ACLs enforce it.
# the name stays <domain>.<aggregate>.<purpose>.v<major>; a pub./int. prefix
# enforces nothing and forces a rename when the class changes
sales.order.events.v1    contract: published   compatibility: FULL_TRANSITIVE
                         READ: granted per consumer principal on request
sales.order.pricing.v1   contract: internal    compatibility: BACKWARD
                         READ: team-sales-platform principals only
# retire a published topic on a dated plan, with dual publishing:
#   T+0        mark v1 deprecated in the manifest, announce, start writing v2
#   T+0..T+90  the producer writes v1 and v2; watch the v1 group offsets
#   T+90       stop writing v1 and revoke WRITE, after no group has committed
#              an offset on v1 for 14 days
#   T+120      delete v1
```

## C. Partitioning, keys and ordering

### 8. No key where per-entity ordering is required

**Problem statement** — The producer sends records with a `null` key, because nobody stated an ordering requirement. The default partitioner then spreads the records of one entity across all partitions. With more than one consumer, the state transitions of one entity arrive out of order. The result is rare "impossible state" bugs that are hard to reproduce, and they occur more often as the consumer count grows.

**Wrong**

```java
// key = null -> the default partitioner spreads records over all partitions
producer.send(new ProducerRecord<>("sales.order.events.v1", null, event));
// OrderPlaced (t=...:01Z) lands on p3, OrderPaid (t=...:02Z) lands on p7
// two consumer threads -> OrderPaid is processed first several times a day
```

**Fixed**

```java
// the key is part of the published contract: order_id, UTF-8, never null
producer.send(new ProducerRecord<>("sales.order.events.v1", order.id(), event));
// partition = murmur2(key bytes) mod partition count -> every event for o-98765
// lands on one partition, and one partition is consumed by only one member
// of a consumer group
// write "key = order_id" in the topic manifest (entry 5)
```

### 9. Wrong key granularity: hot partitions or ordering that means nothing

**Problem statement** — The key is a field that is easy to reach, not the entity whose ordering matters: a country, a tenant, a constant, or the event id. A coarse key concentrates traffic. One partition gets most of the records, and its consumer lags all the time while the other consumers are idle. A key that is unique per record balances well, but it orders each record only against itself, so it gives no ordering at all.

**Wrong**

```text
key = "DE"                # hot partition: 80% of traffic, one lagging consumer
key = "tenant-acme"       # one tenant is 60% of volume, same effect
key = "orders"            # constant key: the topic is effectively 1 partition
key = "b1f3-uuid-of-event" # perfectly balanced, ordering scope = one record
```

**Fixed**

```text
key = order_id            # the smallest aggregate whose ordering is required
# if the business requires ordering per customer, use key = customer_id,
# size the partitions for the largest customer's peak rate, and accept the skew.
# split a hot key only when the ordering requirement is narrower than the key,
# e.g. ordering per (customer, product):
key = customer_id + "#" + product_id
# never shard a key to fix skew while still claiming ordering across the shards
```

### 10. Partition count chosen arbitrarily, then changed on a keyed topic

**Problem statement** — The partition count is copied from another topic, or set low "until we grow". The partition count is the upper limit of consumer parallelism, because a partition is assigned to at most one member of a group. When the group scales past the count, the extra instances stay idle. When throughput forces a change, someone runs `--alter --partitions` on a keyed topic. This changes the key-to-partition mapping without a warning. New events for an existing key go to a different partition than its old events, so the per-key order breaks. On a compacted topic, the old value of the key stays on the old partition and is never compacted away.

**Wrong**

```bash
kafka-topics.sh --create --topic sales.order.events.v1 --partitions 12 ...  # copied
# 30 consumer instances in one group -> 18 idle, no extra throughput
# later, on this keyed topic, while producers are running:
kafka-topics.sh --alter --topic sales.order.events.v1 --partitions 24
# murmur2(key) mod 24 != murmur2(key) mod 12 -> new events for o-98765 go to
# a different partition than its older events
```

**Fixed**

```bash
# partitions >= max(peak_throughput / per_partition_throughput,
#                   planned max consumer instances), with ~2x headroom
kafka-topics.sh --bootstrap-server kafka:9092 --create \
  --topic sales.order.events.v1 --partitions 24 --replication-factor 3 \
  --config min.insync.replicas=2
# more capacity later on a KEYED topic: create sales.order.events.v2 with the
# new count, dual-write, migrate consumers, retire v1 (entry 7).
# add partitions in place only on unkeyed topics, or after you stop the
# producers and let every consumer group drain the topic completely.
# this fixes ordering only for new events: a later replay of older retained
# data still sees one key's events on two partitions.
# never in place on a compacted topic
```

### 11. Ordering assumed beyond a single partition

**Problem statement** — The consumer code assumes a global order: across partitions, across topics, or across a re-key step. Kafka orders records only within one partition. The code works in a test environment with one partition. In production it fails more often as parallelism grows, usually with "event for an entity that does not exist yet".

**Wrong**

```java
// 24 partitions, two topics, one Streams re-key, all assumed to be ordered
if (event instanceof OrderPaid && store.get(orderId) == null)
    throw new IllegalStateException("paid before placed");   // fires nightly
// also assumed: sales.order.paid.v1 is consumed after sales.order.placed.v1
// also assumed: after selectKey(warehouse_id) one order's events stay in order,
// but the warehouse of an order changes during its lifecycle
```

**Fixed**

```text
1. same key, same topic -> the lifecycle is ordered, because it is in one partition
2. Kafka has no ordering across topics. Either put the lifecycle in one topic
   (entry 3), or carry a per-aggregate "sequence" number and check it in the
   consumer. Skip an event whose sequence is <= the last applied one (a
   duplicate or a stale event). On a gap, buffer the event and wait, or park
   it for repair. Never throw, and never drop the event.
3. a re-key moves the ordering guarantee to the NEW key. If the new key can
   differ between events of one entity, that entity's order is lost.
   Re-key back to order_id before any per-order sink:
   stream.selectKey((k, v) -> v.orderId()).to("sales.order.enriched.v1")
   Re-keying back does not restore order that is already lost. It only puts
   later events of one order on one partition again. Downstream consumers
   still need the sequence check from point 2.
```

### 12. A key that changes over the entity's lifetime

**Problem statement** — Early events use a temporary identifier as the key (cart id, session id, source-system id), and later events use the permanent id, because the permanent id does not exist at the first event. The stream of one entity then moves to a different partition during its lifecycle, and the order breaks at that transition. A compacted state topic keeps two partial entities forever. The same failure occurs when a natural key, such as an email address, is the key and the customer changes it.

**Wrong**

```text
key="cart-8f21"  {"event_type":"CheckoutStarted","cart_id":"cart-8f21"}
key="o-98765"    {"event_type":"OrderPlaced","cart_id":"cart-8f21"}
key="a.mueller@example.com"  {"event_type":"CustomerUpdated", ...}
# partition changes mid-stream; the compacted state topic holds both keys
```

**Fixed**

```text
# mint the immutable identity at the FIRST event of the stream
key="o-98765"  {"event_type":"CheckoutStarted","order_id":"o-98765",
                "cart_id":"cart-8f21"}      # the temp id survives as an attribute
key="o-98765"  {"event_type":"OrderPlaced","order_id":"o-98765"}
# natural keys (email, IBAN, VAT id) are attributes, never partition keys.
# if two identities must merge, publish an IdentityMerged event with old_id
# and new_id, and write a tombstone for old_id to the compacted state topic
```

## D. Retention, compaction and storage

### 13. `cleanup.policy` mismatched with the topic's purpose

**Problem statement** — Two opposite mistakes occur. First, topics that hold state (cache-rebuild sources, KTable inputs, reference data) keep the default `delete` policy. After the retention window, the broker deletes old entities that did not change recently. A consumer that rebuilds its state after a long outage then gets only part of the data. Second, an audit-trail topic gets `compact`. Compaction removes the intermediate versions of each record, which are exactly what an auditor asks for, and you cannot recover them.

**Wrong**

```bash
# audit trail, compacted: superseded payment versions are gone
kafka-configs.sh --alter --entity-type topics --entity-name finance.payment.audit.v1 \
  --add-config cleanup.policy=compact
# entity-state topic on defaults: delete + 7 days
kafka-topics.sh --create --topic crm.customer.state.v1 --partitions 12 \
  --replication-factor 3
# a cache rebuilt after an 8-day outage comes back with 0 customers
```

**Fixed**

```bash
# event / audit stream: append-only, delete policy, retention = the legal window
kafka-configs.sh --bootstrap-server kafka:9092 --alter --entity-type topics \
  --entity-name finance.payment.audit.v1 \
  --add-config cleanup.policy=delete,retention.ms=220752000000   # 7 years
# entity-state snapshot: keyed latest value, compacted, no time bound
kafka-configs.sh --bootstrap-server kafka:9092 --alter --entity-type topics \
  --entity-name crm.customer.state.v1 \
  --add-config cleanup.policy=compact,min.cleanable.dirty.ratio=0.1
# cleanup.policy=compact,delete only when the state itself expires
# (sessions, quotes, offers) and both bounds are intentional
```

### 14. Compaction used without its preconditions: null keys, unbounded key space, missing tombstones

**Problem statement** — Compaction is enabled on a topic where records have no key, where the key space grows without limit (session ids, event ids), or where a flag in the value marks an entity as deleted. Compaction keeps the latest record per key, and it removes a key only after a tombstone (a record with a `null` value). Without these preconditions the log grows forever, and the state never becomes bounded. A related trap is `delete.retention.ms` (default 24 hours): the broker removes a tombstone after that time. A consumer that is down longer misses the tombstone and keeps the deleted record in its state.

**Wrong**

```json
// topic: crm.customer.state.v1, cleanup.policy=compact
key:   null                                       // nothing to compact by
value: {"customer_id":"c-4412","status":"ACTIVE"}
key:   "session-3f9a-..."                         // 100M new keys per day
value: {"deleted": true}                          // a flag never removes a key
// 4 TB of "bounded" state and a 9-hour KTable bootstrap
```

**Fixed**

```json
// key is mandatory, stable and bounded in cardinality
key:   "c-4412"
value: {"customer_id":"c-4412","status":"ACTIVE","version":42}
// end of life is a tombstone: a null VALUE, which is what removes the key
key:   "c-4412"
value: null
// topic config:
//   cleanup.policy=compact
//   delete.retention.ms=1209600000  # 14d > longest consumer outage (default 24h)
//   min.cleanable.dirty.ratio=0.1
//   segment.ms=86400000             # roll daily: the active segment is never compacted
// unbounded key spaces (sessions, events) belong on delete topics, not compacted ones
```

### 15. Retention set without a stated replay contract

**Problem statement** — Nobody states how far back consumers must be able to replay, so retention is either infinite or too short. Infinite retention usually means that Kafka is used as a database. Broker replacement, partition reassignment and full-replay bootstraps then get slower as the log grows. Kafka reads only by offset or timestamp, so each query becomes a full scan. Too-short retention shows up during an incident: the recovering consumer needs data that the broker already deleted.

**Wrong**

```properties
# "Kafka is our event store" - plus a nightly full-topic scan for a report
retention.ms=-1
# same cluster, opposite mistake: a topic feeding a consumer with a
# documented 3-day recovery SLA and a 14-day reprocessing requirement
retention.ms=21600000            # 6 hours
```

**Fixed**

```properties
# retention = max(legal hold, replay window, slowest consumer recovery SLA)
#             + incident headroom, and it goes in the topic manifest
retention.ms=1814400000          # 21d = 14d replay window + 7d headroom
# long retention without large local disks: tiered storage (KIP-405),
# production-ready since Kafka 3.9. It needs a RemoteStorageManager plugin
# and remote.log.storage.system.enable=true on the brokers.
# It does not support compacted topics.
remote.storage.enable=true
local.retention.ms=86400000      # 1d on local disk, the rest in remote storage
# queryable history is a database's job: sink to an object store or warehouse,
# and use the topic as transport, not as the query surface
```

## E. Event payload design

### 16. Fat CDC row events that publish the producer's database schema

**Problem statement** — A CDC connector reads the service's tables, and the team publishes the change stream as its event stream, because this needs no change in the service. The published contract is now the private database schema: column names, internal primary keys, status integers and unused columns. Every consumer must reverse-engineer the source model. A routine `ALTER TABLE` becomes a cross-team incident, so the producing team can no longer refactor its own database.

**Wrong**

```json
// topic: cdc.salesdb.public.orders   (raw row image)
{"before":null,
 "after":{"id":88231,"cust_fk":4412,"st":3,"amt_cents":1050,
          "col_tmp_2019":null,"updated_by":"batch_user"},
 "op":"u","source":{"table":"orders","lsn":42117} }
// consumers hardcode st=3 = CONFIRMED, join cust_fk against another CDC topic,
// and break on the next column rename
```

**Fixed**

```json
// outbox: the event row is written in the SAME transaction as the state change,
// then shipped by CDC or by the application to sales.order.events.v1
// key: "o-98765"
{"event_id":"7c9e6679-7425-40de-944b-e07fc1f90ae7",
 "event_type":"OrderConfirmed","event_version":1,
 "occurred_at":"2026-03-01T10:00:02.113Z","producer":"sales-service",
 "order_id":"o-98765","customer_id":"c-4412","status":"CONFIRMED",
 "total":{"amount":"10.50","currency":"EUR"}}
// internal surrogate keys (88231, 4412) and column names never leave the service;
// public identifiers are stable, opaque and owned by the contract
```

### 17. Events named after CRUD operations, and commands published as events

**Problem statement** — Event types copy the persistence operations (`order_updated`, `customer_upserted`), because that is what the code does when it publishes. Commands such as `send_invoice_email` go to the same topic, because the topic already exists. A consumer cannot see what happened without a comparison of two states, so each consumer implements the producer's business logic again, each slightly differently. A command on an event topic also lets any team trigger behaviour in a system that it does not own, with no owner and no way to reject the command.

**Wrong**

```json
// topic: sales.order.events.v1
{"event_type":"order_updated","order_id":"o-98765","fields":{"status":"CONFIRMED"}}
{"event_type":"order_updated","order_id":"o-98765","fields":{"address_id":"a-9"}}
{"event_type":"send_invoice_email","order_id":"o-98765","to":"a@b.example"}
// consumers compare consecutive states to guess the business meaning,
// and the sales team "commands" billing, which it does not own
```

**Fixed**

```json
// facts, past tense, one per business transition, on the owner's event topic
{"event_type":"OrderConfirmed","order_id":"o-98765","confirmed_at":"2026-03-01T10:00:02.113Z"}
{"event_type":"OrderShippingAddressCorrected","order_id":"o-98765",
 "previous_address_id":"a-7","new_address_id":"a-9"}
// commands go to a topic owned by the RECEIVER, with one consuming group
// and an explicit outcome stream:
// topic: billing.invoice.commands.v1   key="o-98765"
{"command_type":"IssueInvoice","order_id":"o-98765","requested_by":"sales-service",
 "command_id":"cmd-4711"}
// outcome: billing.invoice.events.v1 -> InvoiceIssued | InvoiceRejected
```

### 18. Event granularity wrong in either direction: notification-only, over-stuffed, chatty or deeply nested

**Problem statement** — Three failures occur. First, notification-only events keep the payload small, but each consumer must then call the producer's API for the data. The producer becomes a synchronous dependency of all its consumers, which is the coupling that the topic was meant to remove. Second, over-stuffed events carry the whole object graph, including other aggregates and debug data, in a deeply nested shape. Third, chatty events publish one event per changed field, so consumers must rebuild each business transition from fragments.

**Wrong**

```json
// notification only: 40k REST callbacks/minute against the producer
{"event_type":"OrderChanged","order_id":"o-98765"}
// over-stuffed and nested twelve levels: 1.8 MB per record
{"order":{...},"customer":{"...":"...","loyalty_history":[...]},
 "warehouse":{...},"pricing_engine_debug":{...}}
// chatty: one event per field
{"event_type":"OrderFieldChanged","field":"note","old":"a","new":"b"}
```

**Fixed**

```json
// one event per business state transition, carrying the state consumers need
{"event_type":"OrderConfirmed","order_id":"o-98765","customer_id":"c-4412",
 "status":"CONFIRMED","total":{"amount":"10.50","currency":"EUR"},
 "lines":[{"sku":"S-1","quantity":2,
           "unit_price":{"amount":"5.25","currency":"EUR"}}],
 "shipping_address_id":"a-9"}
// other aggregates by reference (customer_id, address id), not embedded;
// about three nesting levels at most. A consumer that needs loyalty history
// reads loyalty.customer.events.v1; it does not extend this contract.
// a callback to the producer is acceptable only for data that must not be in
// the event, e.g. large documents (entry 38)
```

### 19. No event envelope, or metadata and payload in the wrong places

**Problem statement** — Events carry only business fields. Without `event_id`, consumers cannot deduplicate. Without `occurred_at`, the only time is the record timestamp, which is not the business time (entry 20). Without `event_version`, a consumer cannot select the correct parsing logic. Without `traceparent` and `correlation_id`, you cannot trace an incident across services, or show data lineage to an auditor. The opposite mistake puts business fields in headers. The registry does not see headers, so no schema check applies to them.

**Wrong**

```text
key:     "o-98765"
headers: order_status=CONFIRMED, customer_id=c-4412
value:   {"order_id":"o-98765","total":{"amount":"10.50","currency":"EUR"}}
# no event_id, no occurred_at, no version, no trace context
# business data in headers -> unversioned, unvalidated, invisible to the registry
```

**Fixed**

```text
key: "o-98765"
headers:                                  # routing and transport only
  event_id       = 7c9e6679-7425-40de-944b-e07fc1f90ae7   # also in the value
  event_type     = OrderConfirmed         # cheap filtering before deserialization
  schema_version = 1
  content_type   = application/avro
  traceparent    = 00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01
  correlation_id = ord-98765
value: envelope { event_id, event_type, event_version, occurred_at (UTC),
                  producer, tenant_id, correlation_id } + payload { ... }
# every consumer that emits a downstream event MUST copy traceparent and
# correlation_id to it; one missing hop breaks the lineage of the whole chain
```

## F. Data types and semantics

### 20. Timestamp ambiguity: event time, ingestion time, log-append time

**Problem statement** — Three different times exist: when the business event occurred, when the producer sent the record, and when the broker appended it. The payload carries `created` and `updated` in local format with no zone, sometimes in seconds and sometimes in milliseconds. So consumers use the record timestamp (`ConsumerRecord.timestamp()`) as the event time. That timestamp is the producer's send time (`CreateTime`) or the broker's append time (`LogAppendTime`). It differs from the business time by seconds under load and by hours after a backfill. Windowed aggregations then close too early or too late, DST changes duplicate or drop an hour, and one producer with a wrong clock corrupts every downstream time series.

**Wrong**

```json
{"created":"01.03.2026 11:00",       // dd.MM.yyyy, local, no zone
 "updated":1772359200,               // seconds here, millis in other fields
 "processed":"2026-03-01T11:00:00"}  // no offset: which 11:00?
// consumers use ConsumerRecord.timestamp() as business event time;
// one producer's clock runs 4 minutes ahead and closes Streams windows early
```

**Fixed**

```json
{"occurred_at":"2026-03-01T10:00:02.113Z",   // business time, UTC, ISO-8601, ms
 "recorded_at":"2026-03-01T10:00:02.400Z",   // when the producer wrote it
 "occurred_at_zone":"Europe/Berlin"}         // only if local time is a business fact
// the record timestamp is transport metadata, never business time.
// topic config:
//   message.timestamp.type=CreateTime
//   message.timestamp.after.max.ms=300000     // reject records > 5 min in the future
//   message.timestamp.before.max.ms=3600000   // reject records > 1 h in the past;
//                                             // raise it for backfills
// these two keys exist since Kafka 3.6 (KIP-937). They replace
// message.timestamp.difference.max.ms, deprecated in 3.6 and removed in 4.0
```

### 21. Money as a float, without currency, or locale-formatted

**Problem statement** — Amounts are serialized as JSON numbers or Avro `double`, because that is the default mapping. The currency is implicit until the company adds a second currency. Binary floating point cannot represent most decimal amounts exactly, so reconciliation against the ledger fails at the cent level. Locale-formatted strings cause a second failure: a consumer in another locale parses the German `1.234,56` as `1.234`.

**Wrong**

```json
{"total": 10.10, "vat": 0.19, "discount": 1.005}   // IEEE-754 double
{"amount": "1.234,56"}                              // de-DE locale string
{"price": 999}                                      // cents or units? which currency?
```

**Fixed**

```avroidl
record Money {
  string amount;    // decimal string, point separator, no grouping: "1234.56"
  string currency;  // ISO-4217, uppercase: "EUR"
}
// use Avro's decimal logical type instead when every consumer stack maps it
// natively: decimal(18, 4) amount;
record OrderConfirmed {
  string order_id;
  Money  total;
  Money  vat;
}
// never float/double for money, and no locale formatting anywhere on the wire
```

### 22. Unstable enums and undefined null-versus-absent semantics

**Problem statement** — Status is published as an integer, and its meaning exists only in the producer's source code. One release inserts a value in the middle of the list, which shifts the meaning of every later code. Consumers with exhaustive switches fail on the first value that the producer adds after their deployment. Also, the same schema uses `null` for "no value", "unchanged" and "unknown". A consumer that applies an event cannot tell whether to clear a field or keep its value.

**Wrong**

```json
{"status": 3}                     // 3 = SHIPPED, until a value was inserted
{"discount": null}                // absent? cleared? unknown? unchanged?
{"note": null, "shipping_address": "..."}  // PATCH semantics on an event topic
```

**Fixed**

```protobuf
enum OrderStatus {
  ORDER_STATUS_UNSPECIFIED = 0;   // consumers must handle unknown/new values
  ORDER_STATUS_PLACED      = 1;   // numbers are permanent, never reused
  ORDER_STATUS_CONFIRMED   = 2;
  ORDER_STATUS_SHIPPED     = 3;
  reserved 4;                     // retired value, never recycled
  reserved "ORDER_STATUS_RETURNED";
}
// Avro equivalent: the enum default lets old readers accept new symbols
//   enum OrderStatus { UNKNOWN, PLACED, CONFIRMED, SHIPPED } = UNKNOWN;
// stated in the contract, once:
//   events carry full resulting state; every field is present
//   null means "no value"; it never means "unchanged"
//   no PATCH semantics on an event topic - emit the state after the transition
```

## G. Schemas, contracts and evolution

### 23. No enforced schema contract: hand-rolled JSON, or a registry nobody enforces

**Problem statement** — Producers serialize JSON by hand. Or a Schema Registry exists, but `auto.register.schemas=true` lets every build register the schema it compiled, and nobody checks the subject's compatibility mode after it is set. A team then ships a breaking change "because only two consumers use it", but nobody verified the consumer list. Teams that nobody asked get deserialization errors. A rollback does not help, because the bad records are already in the log.

**Wrong**

```properties
value.serializer=org.apache.kafka.common.serialization.StringSerializer  # hand-built JSON
# or: a registry that enforces nothing in practice
schema.registry.url=http://sr:8081
auto.register.schemas=true       # prod producers self-register on deploy
# subject compatibility set once at creation, never asserted in CI
# field renamed on a Friday "only two consumers use it" -> 11 consumers broke
```

**Fixed**

```bash
# 1. compatibility enforced server-side, per subject (one per event type, entry 2)
curl -X PUT -H "Content-Type: application/json" \
  --data '{"compatibility":"FULL_TRANSITIVE"}' \
  http://sr:8081/config/sales.order.events.v1-com.example.sales.OrderConfirmed
# 2. producers do not self-register in prod:
#    auto.register.schemas=false ; use.latest.version=true
# 3. compatibility is a merge gate, not a runtime surprise (Confluent plugin):
mvn io.confluent:kafka-schema-registry-maven-plugin:test-compatibility
# 4. consumer-driven contract tests: each consumer commits a fixture of the
#    fields it depends on; the producer's pipeline runs them all before merge
# 5. the consumer list is evidence, not memory: committed group offsets, plus
#    the READ ACLs for consumers that do not commit offsets
kafka-consumer-groups.sh --bootstrap-server kafka:9092 --all-groups --describe
```

### 24. Compatibility mode wrong for the direction of the rollout

**Problem statement** — The team sets one compatibility mode for the whole registry and does not link it to the deployment order. `BACKWARD` guarantees that a consumer with the new schema can read old data, so you must upgrade consumers first. `FORWARD` guarantees that a consumer with the old schema can read new data, so you can upgrade producers first. Teams keep `BACKWARD` (the Confluent Schema Registry default), upgrade the producer first, and remove a field. `BACKWARD` allows the removal, but every consumer that still runs the old schema fails.

**Wrong**

```text
subject:  sales.order.events.v1-com.example.sales.OrderConfirmed
mode:     BACKWARD
rollout:  new PRODUCER first, consumers over the following two weeks
change:   removed field "promotion_code"        # allowed under BACKWARD
result:   old consumers require promotion_code, which has no default
          -> deserialization fails; BACKWARD protects new readers only
```

**Fixed**

```bash
# BACKWARD : new consumer reads old data   -> upgrade CONSUMERS first
# FORWARD  : old consumer reads new data   -> upgrade PRODUCERS first
# FULL     : both; only optional add/remove -> any order
# published topic with consumers you do not control: FULL_TRANSITIVE on every
# subject. A new event type is a new subject, so it needs no exception (entry 26)
curl -X PUT -H "Content-Type: application/json" \
  --data '{"compatibility":"FULL_TRANSITIVE"}' \
  http://sr:8081/config/sales.order.events.v1-com.example.sales.OrderConfirmed
# BACKWARD is sufficient only for an internal topic (entry 7) whose owning
# team always deploys its consumers before its producers
```

### 25. Incompatible field changes: required field with no default, rename, repurpose, type change in place

**Problem statement** — The team edits the schema like a database table: it renames a column, changes a type, or adds a `NOT NULL` field. A new required field with no default breaks every reader of old data. A rename makes the old data unreadable for new readers. A type change in place breaks both directions. Repurposing a field is the worst change, because it passes every automated compatibility check and breaks only the meaning.

**Wrong**

```avroidl
record OrderConfirmed {
  string order_id;
  string customer_reference;  // renamed from customer_id: old data unreadable
  string line_count;          // was int: type changed in place
  string sales_channel;       // new REQUIRED field, no default
  string shipping_address;    // repurposed: was free text, now a JSON blob
}                             // breaks FULL compatibility three ways;
                              // the repurpose passes every check
```

**Fixed**

```avroidl
record OrderConfirmed {
  string order_id;
  string customer_id;                            // never renamed in place
  int    line_count;                             // type frozen for the field's life
  union { null, string } sales_channel = null;   // added: optional + default
  union { null, string } promotion_code = null;  // deprecated, still populated
}
// to rename or retype: add the new field, populate both fields for at least
// two releases, migrate consumers, then remove the old field in its own
// release. The old field needs a default, or the removal fails FULL checks.
// Never reuse a field name or a Protobuf field number for a new meaning:
// mark the old one reserved and add a new one.
```

### 26. No stated versioning strategy: `.v2` topics breeding, or breaking changes forced in place

**Problem statement** — No rule states which change needs a new topic and which change evolves the schema. Some teams create a new topic for every schema change. They end up with parallel topics, each with its own retention, consumers spread over all of them, and nobody who owns the migration. Other teams force every change into the existing schema, so breaking changes are shipped as if they were compatible.

**Wrong**

```text
sales.order.events.v1
sales.order.events.v2        # created because ONE optional field was added
sales.order.events.v2.1      # minor version in a topic name
sales.order.events.v3.final
# all four still receiving traffic, none scheduled for removal
```

**Fixed**

```text
1. compatible change (optional field with default, new enum symbol that
   consumers handle as unknown): evolve the schema, keep the topic name.
2. breaking change to a published contract: new topic .v2, dual-publish from
   one source, migrate consumers, dated sunset for v1 (entry 7).
3. new event type of the SAME aggregate: same topic, new subject under
   TopicRecordNameStrategy (entry 2), FULL_TRANSITIVE from its first version.
   First deploy consumers that skip an unknown event_type. Specific-reader
   consumers must skip it before they deserialize (ByteArrayDeserializer or
   a wrapping deserializer, entry 2); GenericRecord consumers can skip after.
   Then register the new subject, add the type to the manifest,
   and start to produce it.
   Do not extend one union value schema instead. An old consumer cannot read
   a new union branch, so the change passes BACKWARD only. Every later version
   keeps the branch, so the transitive FORWARD check fails against all older
   versions forever: a "temporary" BACKWARD_TRANSITIVE override can never be
   reverted to FULL_TRANSITIVE.
# the version in the topic name is the MAJOR contract version only;
# every other version lives in the registry
```

## H. Delivery semantics, duplicates and failure handling

### 27. At-least-once treated as exactly-once, with no deduplication key

**Problem statement** — The consumer code assumes that each record arrives once, because in steady state it does. A rebalance, a resend by the producing application, or a crash between processing and commit delivers records again. The duplicates are visible only in the sink: duplicate journal entries, duplicate emails, double-counted metrics. Teams usually find them in month-end reconciliation, long after the broker restart that caused them.

**Wrong**

```java
for (ConsumerRecord<String, Order> r : records) {
    accounting.postJournalEntry(r.value());     // no idempotency key anywhere
}
consumer.commitSync();
// one broker restart -> 3400 duplicate journal entries, found at month-end
```

**Fixed**

```java
// every event carries an immutable event_id; the SINK enforces uniqueness
String eventId = r.value().eventId();          // from the envelope (entry 19)
// INSERT INTO journal (event_id, ...) VALUES (?, ...)
//   ON CONFLICT (event_id) DO NOTHING;
// the dedup insert and the business write share ONE database transaction;
// otherwise a crash between them creates the same race again
jdbc.execute(insertIgnoringDuplicates, eventId, r.value());
// the dedup window must cover the retention of the retry and DLQ topics,
// not only the poll loop; a 5-minute in-memory Set is not deduplication
```

### 28. `acks`, `retries`, `min.insync.replicas` and transactions configured without understanding the cost

**Problem statement** — Durability settings are copied without analysis: `acks=1` with `retries=0`, or `replication.factor=3` with `min.insync.replicas=1`. With `min.insync.replicas=1`, `acks=all` is satisfied by the leader alone when the followers fall out of the ISR, so one broker failure can lose acknowledged data. The opposite mistake enables transactions "for safety" on a high-volume telemetry path where no consumer uses `read_committed`. The producer then pays the commit overhead and gets the transaction-timeout failure modes, for a guarantee that nobody uses.

**Wrong**

```properties
# producer
acks=1
retries=0                      # a transient NOT_LEADER error fails the send;
                               # the callback only logs it -> record lost
enable.idempotence=false
# topic: replication.factor=3, min.insync.replicas=1
#   -> leader acks alone, leader dies before replication, record gone
# elsewhere: transactional.id set on a 200k msg/s telemetry producer,
# while every consumer of that topic runs isolation.level=read_uncommitted
```

**Fixed**

```properties
# producer (3.0+ defaults; state them explicitly rather than inherit them)
acks=all
enable.idempotence=true
retries=2147483647
delivery.timeout.ms=120000
max.in.flight.requests.per.connection=5     # safe ordering with idempotence on
# topic
#   --config min.insync.replicas=2          # with replication.factor=3
# transactions only for read-process-write INSIDE Kafka (e.g. Streams
# processing.guarantee=exactly_once_v2), and then downstream consumers must use:
isolation.level=read_committed
# for an external sink, use an idempotent write (entry 27), not a Kafka transaction
```

### 29. Offsets committed before processing finishes, or after an exception was swallowed

**Problem statement** — Auto-commit stays on. It commits the position that `poll()` returned, not the records that processing completed. When the loop catches every exception and only logs a warning, the next commit moves past the failed records. When the loop hands records to another thread, a crash loses the records that are still in progress, because their offsets are already committed. Manual commits fail in the same way if the loop swallows exceptions. In all cases data is lost without an error, and the lag graph still looks healthy.

**Wrong**

```java
// enable.auto.commit=true, auto.commit.interval.ms=5000
while (true) {
  var records = consumer.poll(Duration.ofMillis(500));
  for (var r : records) {
    try { handle(r); }
    catch (Exception e) { log.warn("skipping", e); }  // swallowed
  }
  // the next poll() auto-commits past the failed records: they are lost
  // without a crash, and nothing in the lag metrics shows it
}
```

**Fixed**

```java
// enable.auto.commit=false
while (true) {
  var records = consumer.poll(Duration.ofMillis(500));
  Map<TopicPartition, OffsetAndMetadata> done = new HashMap<>();
  for (var r : records) {
    handle(r);                                   // throws -> nothing committed
    done.put(new TopicPartition(r.topic(), r.partition()),
             new OffsetAndMetadata(r.offset() + 1));
  }
  consumer.commitSync(done);                     // commit only what completed
}
// a record that can never succeed goes to the DLQ (entry 30), and only then
// counts as done; "log and continue" never counts as done
```

### 30. Poison messages, blocking retries and dead-letter topics that lose the evidence

**Problem statement** — The consumer retries a record that always fails in place, on the poll thread. The partition stops. The consumer exceeds `max.poll.interval.ms`, leaves the group, rejoins and starts the same loop again. Unlimited retries hide a permanent failure. A DLQ added later often carries only the value. It loses the key, the headers, the source topic, partition and offset, and the exception, so nobody can diagnose or replay the record. Also, no group consumes the DLQ, so it fills up and nobody notices.

**Wrong**

```java
while (true) {                                  // retry in place, forever
  try { handle(r); break; }
  catch (Exception e) { Thread.sleep(5000); }   // partition stalled for 9 hours
}                                               // -> eviction -> rebalance loop
// the DLQ that was added afterwards:
producer.send(new ProducerRecord<>("dlq", r.value()));
// key, headers, source topic/partition/offset and the exception all discarded;
// no consumer group on "dlq", 2.4M records, discovered by a disk alert
```

**Fixed**

```java
// retry and DLQ topics belong to the CONSUMING group, named after its group.id,
// so the failures of different groups never mix:
//   billing.invoicing.order-events.v1.retry-5s -> .retry-5m -> .dlq
Headers h = new RecordHeaders(r.headers().toArray())   // keep original headers
    .add("x-original-topic",     r.topic().getBytes(UTF_8))
    .add("x-original-partition", String.valueOf(r.partition()).getBytes(UTF_8))
    .add("x-original-offset",    String.valueOf(r.offset()).getBytes(UTF_8))
    .add("x-retry-attempt",      String.valueOf(attempt + 1).getBytes(UTF_8))
    .add("x-exception",          e.toString().getBytes(UTF_8))
    .add("x-failed-at",          Instant.now().toString().getBytes(UTF_8));
String target = (isTransient(e) && attempt < 3) ? retryTopic(attempt) : DLQ;
producer.send(new ProducerRecord<>(target, null, r.key(), r.value(), h)).get();
// commit only after the retry/DLQ write is acknowledged, and only this record
// (entry 29); the live partition keeps moving
consumer.commitSync(Map.of(new TopicPartition(r.topic(), r.partition()),
                           new OffsetAndMetadata(r.offset() + 1)));
// a separate delayed consumer reads the retry topics, never the hot path;
// the DLQ has an owner, an alert on record count, and a documented replay job
```

## I. Consumers, groups and operations

### 31. Consumer group ids that collide across environments or across applications

**Problem statement** — `group.id` gets a generic value, and then another environment on the same cluster, or a second application, uses the same value. When two environments share a group, each one commits offsets for the other. When two applications share a group, Kafka delivers each record to only one of them. The symptom is emails that are sometimes missing or reports that skip rows, and the logs of no single service explain it.

**Wrong**

```properties
group.id=consumer-group-1     # dev, test and prod on a shared cluster
group.id=my-app               # the reporting job AND the notification service
# symptom 1: a dev deployment takes prod partitions and advances prod offsets
# symptom 2: roughly half the order confirmations never get emailed
```

**Fixed**

```properties
# <system>.<application>.<purpose>.v<n>; environment comes from the cluster
group.id=billing.invoicing.order-events.v1
group.id=notification.email.order-events.v1
# one logical application = one group. A second application that needs the same
# stream gets its own group; it never joins someone else's.
# throwaway work gets a throwaway group:
group.id=billing.invoicing.backfill-2026-03-01
```

### 32. Long processing inside the poll loop, and rebalances that destroy state

**Problem statement** — Each record triggers a slow synchronous call. With `max.poll.records=500` and `max.poll.interval.ms=300000`, one batch can take longer than the interval. The consumer then leaves the group in the middle of the batch, and the group rebalances. Another member gets the same records, takes just as long, and fails in the same way. This rebalance storm continues by itself and looks like a broker problem. In stateful applications, each rebalance can also move partitions to other instances, which must rebuild their state stores. A rolling restart of six pods can then take hours.

**Wrong**

```properties
max.poll.records=500
max.poll.interval.ms=300000
# handle() makes a 400ms REST call per record -> 200s per poll, spiking past 300s
# eviction -> rebalance -> the next member reprocesses the same batch
# the Streams app rebuilds 40 GB of RocksDB state on every rolling restart
```

**Fixed**

```properties
max.poll.records=50                  # size the batch by the work per record
max.poll.interval.ms=600000          # a real upper limit, not a place to hide slow work
group.instance.id=billing-invoicing-3    # static membership: a member that returns
                                         # within the session timeout keeps its
                                         # partitions; no reassignment
# Kafka 4.0+ brokers and clients: the KIP-848 consumer group protocol. The broker
# assigns partitions incrementally; a rebalance never stops the whole group.
group.protocol=consumer
# group.remote.assignor=uniform      # optional; the assignor runs on the broker
# under this protocol the client does not use partition.assignment.strategy,
# session.timeout.ms or heartbeat.interval.ms; remove them. The broker group
# configs group.consumer.session.timeout.ms and
# group.consumer.heartbeat.interval.ms replace them.
# fallback, classic protocol (pre-4.0 brokers):
#   group.protocol=classic
#   partition.assignment.strategy=org.apache.kafka.clients.consumer.CooperativeStickyAssignor
#   session.timeout.ms=45000          # longer than one pod restart
# Kafka Streams has its own rebalance protocol: keep group.instance.id and add
# num.standby.replicas=1, so a moved task restores from a warm replica
# work longer than a poll interval belongs off the poll thread: hand off to a
# bounded executor, pause()/resume() the partition, commit completed offsets only
```

### 33. No consumer lag monitoring or alerting

**Problem statement** — Monitoring covers pod liveness and broker health. Both stay green while a consumer falls hours behind. Total lag per group also hides the common case where 23 partitions are healthy and one is stuck, because the sum still changes. Usually a user reports stale data, days after the cause.

**Wrong**

```text
# the entire lag strategy:
#   - a dashboard panel showing "consumer pods running: 6/6"
#   - a human occasionally typing:
kafka-consumer-groups.sh --bootstrap-server kafka:9092 \
  --describe --group billing.invoicing.order-events.v1
# found by a customer: 14M records behind, data 26 hours old
```

**Fixed**

```text
# alert per group AND per partition, on two dimensions:
#   records lag  -> end offset - committed offset, per partition, measured
#                   OUTSIDE the consumer (a lag exporter), so it still works
#                   when the consumer is down. Client JMX gives
#                   kafka.consumer:type=consumer-fetch-manager-metrics:
#                   records-lag per topic-partition; records-lag-max is only
#                   the maximum over the client's partitions
#   time lag     -> now() - occurred_at of the last processed record;
#                   this is the delay that the business sees
# plus a no-progress alert: the committed offset does not change for N minutes
# while the partition's end offset grows. This alert catches one stuck
# partition, a rebalance loop, and a consumer that runs but does not consume.
# derive thresholds from the topic's stated SLA, not from a round number
```

### 34. Reprocessing done by rewinding the live consumer group, and no way to correct a bad event

**Problem statement** — A bug corrupts several hours of output, and the team resets the offsets of the production group. The live group then processes everything again and repeats all downstream side effects, while new traffic waits behind the backlog. If the fix is not deployed yet, the replay produces the same wrong output again. A related gap: there is no way to correct a single wrong event, so someone proposes to edit the log, which Kafka does not support.

**Wrong**

```bash
# during business hours, before the fix was deployed: the team stops the
# production group (--execute needs a group with no active members),
# rewinds it, and restarts it
kafka-consumer-groups.sh --bootstrap-server kafka:9092 \
  --group billing.invoicing.order-events.v1 --reset-offsets \
  --to-datetime 2026-03-01T00:00:00.000 --all-topics --execute
# 4 hours of duplicate invoices, live traffic stalled behind the replay
```

**Fixed**

```bash
# 1. replay in a throwaway group, with the fix deployed, into a shadow sink first
kafka-consumer-groups.sh --bootstrap-server kafka:9092 \
  --group billing.invoicing.replay-2026-03-01 --reset-offsets \
  --to-datetime 2026-03-01T00:00:00.000 \
  --topic sales.order.events.v1 --execute
# 2. a single wrong event is corrected by a new FACT, never by editing the log:
#    key="o-98765" {"event_type":"OrderTotalCorrected","corrects_event_id":"7c9e...",
#                   "previous_total":{"amount":"10.50","currency":"EUR"},
#                   "new_total":{"amount":"11.50","currency":"EUR"}}
# both paths are only safe if consumers deduplicate on event_id (entry 27)
```

## J. Security, PII and compliance

### 35. PII on long-retention or compacted topics against a right-to-erasure obligation

**Problem statement** — Personal data goes into events with seven-year retention, or into a compacted state topic, which keeps the latest value forever by design. An erasure request then has no mechanism. You cannot edit records in the Kafka log, and the data is also in replicas, backups and every consumer's derived store. The improvised answer is to delete and recreate the topic. This destroys unrelated data and still misses all the copies.

**Wrong**

```properties
# crm.customer.state.v1
cleanup.policy=compact          # designed to keep the record forever
# value: {"customer_id":"c-4412","email":"...","street":"...","dob":"1981-04-02"}
# sales.order.events.v1
retention.ms=220752000000       # 7 years, full name and address in every event
# the erasure procedure on file: "delete and recreate the topic"
```

**Fixed**

```json
// 1. crypto-shredding: PII encrypted with a per-subject key held in a KMS
{"customer_id":"c-4412","pii_key_id":"c-4412",
 "email_enc":"b64:2Fh1...","address_enc":"b64:9aQ3..."}
// erasure = destroy key c-4412 -> every copy, replica and backup becomes unreadable
// 2. or keep PII in a short-retention, tightly restricted topic and reference it:
//    identity.customer.pii.v1   retention.ms=604800000, ACL: identity-service only
//    sales.order.events.v1      carries customer_id + address_token only
// 3. compacted state also needs a tombstone on erasure, and
//    delete.retention.ms must exceed the longest consumer outage (entry 14)
```

### 36. PII or secrets in topic names, keys or headers

**Problem statement** — A personal identifier, such as an email address, becomes part of a topic name or the record key, because it was the identifier at hand. A token goes into a header "just for this integration". Topic names and keys spread into metrics, logs, dashboards, ACL exports, backups and support tickets. Nobody assessed these systems for personal data, and they cannot process an erasure request. A credential in a header stays readable for the full retention of the topic.

**Wrong**

```text
topic:   crm.customer.a.mueller@example.com.updates
topic:   cdc.public.customers_ssn
key:     "a.mueller@example.com"
headers: authorization=Bearer eyJhbGciOiJIUzI1NiIs...   # live token, 7d retention
# the address is now in Prometheus labels, Grafana, log aggregation and backups
```

**Fixed**

```text
topic:   crm.customer.events.v1
key:     "c-4412"                    # opaque, stable, non-identifying surrogate
headers: tenant_id=t-01, traceparent=..., schema_version=1
# no credentials on the wire: authenticate the CLIENT (mTLS, SASL/OAUTHBEARER),
# never the message. Personal data lives in the value only, encrypted or
# tokenized per entry 35, so retention and erasure have exactly one place to act.
```

### 37. No per-topic ACLs, and sensitive fields leaked by reusing a schema

**Problem statement** — Authorization is postponed to "phase 2", so every principal can write to and read from every topic. A misconfigured connector then writes into a topic that it does not own, and the data does not show who wrote it. A related leak: a team adds sensitive fields to an existing shared record type, because the type was convenient. For example, compensation fields appear in an employee event that forty applications read. Nobody notices the exposure, because no topic and no ACL changed.

**Wrong**

```bash
kafka-acls.sh --add --allow-principal User:* --operation All --topic '*'
# and the schema reuse:
#   hr.employee.events.v1 (READ: 40 applications) now carries salary_amount
#   and bank_iban, because the shared Employee record already had them
```

**Fixed**

```bash
# least privilege per principal and topic, versioned in git next to the manifest
kafka-acls.sh --bootstrap-server kafka:9092 --add \
  --allow-principal User:CN=sales-service \
  --operation Write --operation Describe --topic sales.order.events.v1
kafka-acls.sh --bootstrap-server kafka:9092 --add \
  --allow-principal User:CN=billing-service \
  --operation Read --operation Describe --topic sales.order.events.v1 \
  --group billing.invoicing.order-events.v1
# sensitivity is a topic-level decision, so split the stream rather than reuse
# a convenient record:
#   hr.employee.events.v1         # broad READ, no compensation fields
#   hr.employee.compensation.v1   # payroll principals only, own schema, own ACL
```

## K. Payload size and throughput

### 38. Multi-megabyte payloads on the broker

**Problem statement** — Documents, images and base64-encoded attachments go into the event, so that consumers "have everything", and the team raises `max.message.bytes` until the writes succeed. The broker replicates every megabyte three times, and large records push useful data out of the page cache. A few large records fill a whole fetch response, so consumers slow down and can exceed `max.poll.interval.ms`. Record sizes become unpredictable, so you cannot plan retention or throughput.

**Wrong**

```json
// topic: doc.scan.uploaded.v1, max.message.bytes=20971520
{"document_id":"d-1","filename":"scan.pdf","mime":"application/pdf",
 "content_base64":"JVBERi0xLjQKJcfsj6IKNSAwIG9iago8PC9MZW5..."}
// 14 MB per record, +33% for base64, x3 replication, page cache destroyed
```

**Fixed**

```json
// claim check: the bytes go to object storage, the event carries a reference
{"event_type":"DocumentScanned","document_id":"d-1",
 "storage_uri":"s3://doc-scans/2026/03/01/d-1.pdf",
 "content_type":"application/pdf","size_bytes":14380211,
 "checksum_sha256":"9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08"}
// the object's lifecycle must be at least the topic's retention, or a replay
// resolves to a 404. Broker records stay well under 1 MiB.
```

### 39. Size limits mismatched across broker, producer and consumer

**Problem statement** — The team raises the topic limit for one use case and keeps the client defaults. Two hard limits decide whether a record is accepted: the producer's `max.request.size` and the topic's `max.message.bytes` (broker default: `message.max.bytes`). If the producer limit is lower, the producer rejects the record with `RecordTooLargeException`. The fetch limits (`max.partition.fetch.bytes`, `fetch.max.bytes`, and the broker's `replica.fetch.max.bytes`) are soft limits: a fetch always returns at least the first batch, even when it is larger (KIP-74). So followers and consumers do not stop on a large record. But consumers that were sized for small records now hold much more data per poll. They run out of heap, or one poll takes longer than `max.poll.interval.ms`.

**Wrong**

```properties
# topic: raised to 10 MiB for one team; nothing else changed
max.message.bytes=10485760
# producer: untouched -> RecordTooLargeException for every record above 1 MiB
max.request.size=1048576
# consumer: untouched, sized for 2 KiB records
max.poll.records=500
# after the producer limit is raised too, one poll can hold hundreds of MiB
# -> OutOfMemoryError, or processing exceeds max.poll.interval.ms
```

**Fixed**

```properties
# one size decision, recorded in the topic manifest, applied at every layer
# topic (hard limit for the batch the broker accepts): set it a little above
# the producer limit, so the largest record plus batch overhead still fits
max.message.bytes=2162688            # 2 MiB + 64 KiB
# producer (hard limit; must be >= the largest record)
max.request.size=2097152
# consumer: bound the memory of one poll in bytes, not only in records
max.partition.fetch.bytes=2097152    # soft: one larger batch still arrives
fetch.max.bytes=16777216             # soft, per fetch response
max.poll.records=100                 # size against the slowest record (entry 32)
# broker: replica.fetch.max.bytes is soft as well, so replication continues;
# no change needed for correctness
# records above ~1-2 MiB: use a claim check instead (entry 38)
```

### 40. High-volume paths left on producer defaults: no compression, no batching

**Problem statement** — A telemetry or clickstream producer runs with `compression.type=none` and a very short `linger.ms`. It sends many small, uncompressed requests. Network and cross-AZ transfer costs dominate the bill, and brokers spend their CPU on request overhead, not on data. JSON payloads often compress by a factor of five to ten. A larger batch also compresses better. So compression and batching are the cheapest capacity increase, cheaper than more brokers.

**Wrong**

```properties
# 400k msg/s of JSON telemetry
compression.type=none        # producer default
linger.ms=0                  # default before Kafka 4.0 (4.0+: 5); small batches
batch.size=16384             # default
# 3.2 Gbit/s of cross-AZ traffic, brokers saturated on network
```

**Fixed**

```properties
compression.type=zstd        # lz4 when producer CPU is the tighter constraint
linger.ms=20                 # wait up to 20 ms to fill larger batches
batch.size=262144            # room for those larger batches
# set linger.ms explicitly; the default changed in 4.0 (KIP-1030)
# the topic keeps producer batches as they are, without recompression:
#   --config compression.type=producer      # topic default
# measure compressed bytes/s per topic, not messages/s
```

## Quick checklist

- [ ] One topic per event stream, not per consumer, per report or per tenant.
- [ ] One aggregate's whole lifecycle lives in one topic, under one key, with one registry subject per event type (`TopicRecordNameStrategy`).
- [ ] Topic name is `<domain>.<aggregate>.<purpose>.v<major>`; environment comes from the cluster.
- [ ] Every topic has a manifest in git: owner, producers, key, contract class, retention, compatibility.
- [ ] The contract class (published or internal) is in the manifest and enforced by ACLs, not by a name prefix.
- [ ] Retiring a topic is a dated, dual-published migration, never an unannounced delete.
- [ ] The record key is stated in the contract, is never null and never changes.
- [ ] The key is the smallest aggregate whose ordering the business requires.
- [ ] Partition count is derived from throughput and consumer parallelism, with headroom.
- [ ] A keyed topic is never repartitioned in place; a new topic version is created instead.
- [ ] No consumer assumes ordering across partitions, across topics, or after a re-key.
- [ ] `cleanup.policy` matches intent: `delete` for event and audit logs, `compact` for state.
- [ ] Compacted topics have mandatory keys, a bounded key space, tombstones, and `delete.retention.ms` above the longest consumer outage.
- [ ] Retention is `max(legal hold, replay window, slowest recovery SLA)` plus headroom, and is written down.
- [ ] Events are business facts in the past tense, never CRUD verbs and never commands.
- [ ] Raw CDC row images are never a public contract; the outbox pattern is.
- [ ] Internal database primary keys never appear in an event.
- [ ] One event per business state transition, carrying the state consumers need, referencing other aggregates by id.
- [ ] Every event has `event_id`, `event_type`, `event_version`, `occurred_at`, `producer`, `tenant_id` (multi-tenant systems) and `correlation_id` in the value, and a `traceparent` header.
- [ ] Headers carry routing and transport metadata; the value carries business data.
- [ ] Trace and correlation ids are propagated by every consumer that emits a downstream event.
- [ ] Timestamps are UTC, ISO-8601, with event time distinct from ingestion time; broker time is never business time.
- [ ] Money is a decimal string or decimal logical type, always with an ISO-4217 currency.
- [ ] Enums are named symbols with an `UNSPECIFIED`/unknown case; values are never renumbered or reused.
- [ ] `null` versus absent is defined in the contract; event topics carry resulting state, not patches.
- [ ] Schemas are registered, compatibility is enforced server-side, and checked in CI.
- [ ] Compatibility mode matches the rollout direction: `BACKWARD` = consumers first, `FORWARD` = producers first, `FULL_TRANSITIVE` for every subject of a published topic.
- [ ] A new event type in a topic is a new subject, deployed consumers first; consumers skip unknown `event_type` values, specific-reader consumers before deserialization (`ByteArrayDeserializer` or a wrapping deserializer, entry 2). Never extend a union schema: that locks the subject out of `FULL_TRANSITIVE` forever.
- [ ] No required field without a default, no rename, retype or repurpose in place.
- [ ] Consumers are known by evidence (group offsets and contract tests), not by memory.
- [ ] Every consumer deduplicates on `event_id`; at-least-once is assumed everywhere.
- [ ] `acks=all`, `enable.idempotence=true`, `min.insync.replicas=2` with RF=3.
- [ ] Auto-commit is off; offsets are committed only for records that actually completed.
- [ ] Failures go to tiered retry topics and a DLQ that preserves key, headers, source coordinates and the exception; the partition never blocks.
- [ ] Retry and DLQ topics belong to the consuming group; the offset is committed only after the retry/DLQ write is acknowledged.
- [ ] The DLQ has an owner, an alert and a replay runbook.
- [ ] `group.id` identifies exactly one logical application; environments never share one.
- [ ] Long work is off the poll thread; `max.poll.records` and `max.poll.interval.ms` are set deliberately.
- [ ] Restarts do not reshuffle the group: static membership, plus `group.protocol=consumer` (Kafka 4.0+) or the cooperative assignor on the classic protocol.
- [ ] Lag is alerted per partition, in records and in time, measured outside the consumer, plus a no-progress alert.
- [ ] Replays run in a throwaway group; corrections are new events, never log edits.
- [ ] PII is crypto-shredded or tokenized; erasure has one place to act.
- [ ] No PII, identifiers of people, or credentials in topic names, keys or headers.
- [ ] Per-topic ACLs exist for every principal; sensitive fields get their own topic and schema.
- [ ] Payloads over ~1 MiB use a claim check with a lifecycle at least as long as retention.
- [ ] Size limits are one decision: topic `max.message.bytes` and producer `max.request.size` change together, and consumer fetch and poll settings bound the memory per poll.
- [ ] High-volume topics use compression and an explicit `linger.ms`/`batch.size`.
