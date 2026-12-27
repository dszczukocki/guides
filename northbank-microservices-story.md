# Northbank

### How we built a bank, one boundary at a time

## Contents

- [Prologue](#prologue--four-people-and-a-coffee-machine)
- [How to read this](#how-to-read-this)
- [Act 0 — Before the first commit](#act-0--before-the-first-commit)
  - [Where lines come from](#the-argument-about-where-lines-come-from)
  - [Not everything deserves your best people](#not-everything-deserves-your-best-people)
- [Act I — The first commits](#act-i--the-first-commits)
  - [1 Microservices from day one](#chapter-1--microservices-from-day-one)
  - [2 The first legacy tentacle](#chapter-2--the-first-legacy-tentacle)
- [Act II — Modelling the money](#act-ii--modelling-the-money)
  - [3 "Transfer" meant five things](#chapter-3--the-day-transfer-meant-five-things)
  - [4 The balance and its owner](#chapter-4--the-balance-and-the-thing-that-owns-it)
  - [5 Waiting became domain](#chapter-5--when-waiting-became-part-of-the-domain)
- [Act III — Surprises that redrew the map](#act-iii--surprises-that-redrew-the-map)
  - [6 Cards; availability split](#chapter-6--cards-and-the-day-availability-split-a-context)
  - [7 The regulator's question](#chapter-7--the-regulator-asks-a-question-you-cannot-answer)
  - [8 Weekly products, stable contracts](#chapter-8--products-change-weekly-contracts-must-not)
  - [9 Single customer view](#chapter-9--we-need-a-single-view-of-the-customer)
  - [10 A loan is just an account](#chapter-10--a-loan-is-just-an-account)
- [Act IV — Geography, scale, and people](#act-iv--geography-scale-and-people)
  - [11 The second country](#chapter-11--the-second-country)
  - [12 Scale, multi-region trap](#chapter-12--scale-and-the-multi-region-trap)
  - [13 Ten teams, Conway's law](#chapter-13--ten-teams-sixty-services-and-conways-law)
  - [14 The boundary you got wrong](#chapter-14--the-boundary-you-got-wrong)
- [The finished map](#the-finished-map)
- [Appendix A — Rules](#appendix-a--the-rules)
- [Appendix B — Anti-patterns](#appendix-b--anti-pattern-quick-index)
- [Appendix C — Start on Monday](#appendix-c--if-you-start-on-monday)

---

## Prologue — Four people and a coffee machine

There were four of us the first week, and the coffee machine took most of the first morning to plumb in. Priya had the CTO title and the funding. Mira had spent six years inside a core banking vendor and had opinions about ledgers that she delivered like verdicts. Dan had come from payments at a company that no longer exists, for reasons he described as "instructive." I did a bit of everything and, apparently, the plumbing.

We had a pitch deck, a sponsor bank contract, and a whiteboard that would go on to be wiped and refilled about four hundred times over the next three years.

What follows is what happened. Northbank grew from those four people into a ten-team, two-market platform, and almost none of that shape was on the whiteboard at the start. Every boundary in the final architecture arrived the same way: something surprised us, we drew a line in the wrong place, and then we learned where it belonged.

That is how architecture actually happens, and almost nobody writes it down. This account keeps the wrong turns in.

---

## How to read this

Each chapter is one decision, and most follow roughly the same rhythm:

- **The ask** — what somebody wanted
- **The surprise** — what nobody planned for
- **The wrong turn** — what we tried, or nearly tried, and why it was so appealing
- **What worked** — the shape that survived production
- **What it bought us** — the payoff, concretely
- **On the wall** — the heuristic, numbered (R1, R2, …)

The rules accumulate. By the end there are thirty-five of them, and the full list is in Appendix A so you don't have to hunt.

Some numbers and timelines are illustrative rather than dependable. Where that matters, they are marked `[UNCERTAIN]`.

---

# Act 0 — Before the first commit

## The argument about where lines come from

Day three. Mira drew a box on the whiteboard, wrote `customer` in it, and then stood back and looked at it for a long moment.

"This is wrong," she said, and rubbed it out.

Priya, reasonably: "It's a customer. We have customers."

"We have a word," Mira said. "That's different."

That was the argument that shaped everything else, so it's worth stating plainly. Most teams go looking for boundaries in the data model — which tables cluster, which entities relate. That is the wrong place to look. **A bounded context is a language boundary**: a region where one word means exactly one thing, and where one team gets to decide what it means.

Over the following years we found eight forces that reliably create real boundaries. None of them is about data. When two or more of them stack up in the same place, you have found a context.

| Force | The question that reveals it |
|---|---|
| **Language** | Does this word change meaning here? |
| **Invariant** | What must be true at all times, inside one transaction? |
| **Change rate** | Does this change weekly while that changes yearly? |
| **Consistency** | Must this be immediate, or is eventual acceptable? |
| **Availability** | What happens at 03:00 when the neighbour is down? |
| **Actor** | Who uses this — a customer, an analyst, a regulator, a machine? |
| **Jurisdiction** | Does the law treat this data or process differently? |
| **Ownership** | Can one team change this without asking permission? |

Notice what isn't there. Data shape is not a force. Two contexts each holding a table called `account` with suspiciously similar columns is normal, healthy, and not a problem to be solved. We spent an embarrassing amount of energy in year one trying to solve it anyway.

## Not everything deserves your best people

The second thing we agreed before writing code, and the one we were worst at honouring, was that contexts are not equal. Classify them early:

- **Core** — where the bank actually competes. Custom-built, best people, most attention. For us: pricing, credit decisioning, the customer experience.
- **Supporting** — necessary, specific to us, and unremarkable. Build it simply and move on. Servicing, notifications, case management.
- **Generic** — problems the world has already solved. Buy it, or use a library. KYC vendors, document storage, and — this one hurts to admit — the double-entry engine itself.

Teams routinely burn their best year building a generic subdomain beautifully. We nearly did it twice: once when we started writing our own double-entry engine (Chapter 10 explains where it ended up), and once when we came close to building a company-wide audit platform (Chapter 7).

---

# Act I — The first commits

## Chapter 1 — "Microservices from day one"

**The ask.** Four engineers. Funding in the bank. Priya wanted microservices from the very first commit, so that Northbank would never have to endure the painful monolith-to-services migration she'd lived through twice before.

It's a sympathetic position. She wasn't wrong about the pain. She was wrong about the cure.

**The wrong turn.** We opened the pitch deck, listed the nouns, and created one service per noun. It took an afternoon and felt tremendous.

```
customer-service      account-service       card-service
address-service       document-service      balance-service
transaction-service   notification-service  audit-service
user-service          product-service       fee-service
```

Twelve repositories. Twelve pipelines. Four engineers.

Six weeks in, the situation was this. Every feature touched at least four services. Running the system locally meant a Compose file with Kafka in it, which meant Dan's laptop fans became the office soundtrack. And `address-service` had received exactly two commits in its entire life, one of which was the README.

The worst part wasn't the overhead. It was that we had guessed twelve boundaries before any of us understood the domain, and guesses become expensive the moment they're deployed. A wrong module boundary is an afternoon. A wrong service boundary is a quarter.

**Why it was so tempting.** It *looked* like microservices. It shipped fast for about two weeks. Every architecture diagram we'd ever admired looked like that diagram.

**What worked.** We deleted nine of them. The rule we settled on: start with the boundaries you would bet money on, and not one more. A boundary you're confident about is one where several of the eight forces already stack up, visibly, today.

Everything else becomes a module inside a deployable unit — but a module with a *real* seam: its own package, no cross-imports, its own tables, and communication only through an in-process interface.

Day one at Northbank, take two, was three deployables:

```
              ┌──────────────┐
              │  Mobile BFF  │   customer-facing composition
              └──────┬───────┘
                     │
          ┌──────────┴──────────┐
          │                     │
   ┌──────▼──────┐       ┌──────▼──────┐
   │ Onboarding  │       │   Ledger    │
   │ (Party,     │       │ (accounts,  │
   │  KYC)       │       │  postings)  │
   └─────────────┘       └─────────────┘
```

Why those two and not the twelve? Because when we ran the forces, four of them stacked up in the same crack:

- **Language.** "Customer" in Onboarding is an applicant — a risk rating, a document trail, a pile of half-finished evidence. In Ledger, "customer" is an accountholder: a foreign key and nothing else. Same word, two meanings, no overlap.
- **Change rate.** KYC rules and vendors change constantly. Double-entry bookkeeping has barely changed since Pacioli wrote it down in 1494.
- **Consistency.** A posting is transactional and immediate. Onboarding is a multi-day workflow with a human in it.
- **Availability.** Ledger has to survive Onboarding being down. It does, routinely, and nobody notices.

Inside Ledger, `posting`, `account`, `product-terms` and `statement` stayed as modules. Not services. Modules.

Mira's line, which we ended up repeating for years: *moving a module boundary is a refactor; moving a service boundary is a project.*

**What it bought us.** We were wrong about boundaries at the start. Everyone is. The value of this approach isn't that it prevents mistakes — it's that it makes being wrong **cheap**. When a module later starts showing forces of its own (its own consistency need, its own team, its own on-call), you promote it to a service, and promotion is nearly free because the seam is already there.

Three of Northbank's current contexts started as modules: Product Catalog (from Ledger's `product-terms`), Servicing (from Ledger's `statement` module and the customer-facing parts of `account`), and Party (from Onboarding). A fourth, Statements, was later promoted out of Servicing and then merged back in, which is Chapter 14.

**On the wall.**

> **R1.** The number of services on day one should equal the number of boundaries you are confident about — not the number you eventually expect.
>
> **R2.** Enforce boundaries in code before you enforce them in deployment. Modules are boundaries you can afford to get wrong.

---

## Chapter 2 — The first legacy tentacle

**The ask.** Northbank was greenfield, but greenfield is a lie of scope, not of environment. To operate at all we had to integrate on day one with three systems built by people who had never heard of us:

- a KYC/AML vendor speaking SOAP, returning ninety fields and a status vocabulary of its own invention;
- a sponsor bank, whose 1980s core was the regulated ledger of record until Northbank got its own licence;
- a credit bureau that accepted fixed-width files, twice daily, and would not be moved on this.

**The surprise.** The sponsor bank's core had a thing called a **CIF** — Customer Information File. One record, 500 bytes, containing customer, address, accounts and mail preferences all fused together. Eleven status codes. Four of them undocumented. One of them, according to the only person left at the sponsor bank who remembered, meant "deceased, probably."

Dan printed the layout and pinned it to the wall like a hostage note.

**Wrong turn #1 — conformity by accident.** The fastest path was to map the vendor and core models straight into our domain objects. We needed those fields anyway, went the reasoning. Why translate twice?

Six months of that and `Applicant.status` has eleven values, three of which only the sponsor bank can explain, and nobody can change the onboarding flow without first reverse-engineering a mainframe. The external model has quietly become your model. You didn't decide to do this; you just never decided not to.

**Wrong turn #2 — the shared integration service.** The respectable-sounding alternative: one `integration-service` owning all external calls, "so we have one place for retries and credentials."

It becomes the busiest repository in the company. It is owned by nobody, so every change is a negotiation. It blocks every team. And because its native tongue is the external vocabulary, it leaks that vocabulary into everyone's code — which is exactly the disease you were trying to prevent.

**What worked.** An **anti-corruption layer** per consuming context, owned by that context, translating outward-in.

```
   Onboarding context
  ┌────────────────────────────┐
  │  Applicant  (our model)    │
  │       ▲                    │
  │       │ translate          │
  │  ┌────┴─────────┐          │
  │  │   KYC ACL    │──────────┼──►  KYC vendor (SOAP)
  │  └──────────────┘          │
  └────────────────────────────┘

   Ledger context
  ┌────────────────────────────┐
  │  Account, Posting          │
  │       ▲                    │
  │  ┌────┴─────────┐          │
  │  │   Core ACL   │──────────┼──►  Sponsor core (CIF)
  │  └──────────────┘          │
  └────────────────────────────┘
```

The ACL lives *inside* the context and is owned by that context's team. When two contexts talk to the same vendor, they build two ACLs — and that duplication is correct, not a cleanup task. They need different subsets of the data, in different words, for different reasons.

We also did something that felt like paperwork at the time and turned out to be strategy: we wrote down, on the context map, what kind of relationship each dependency was. With the sponsor bank, Northbank was downstream with no influence at all; we took what we were given. With the KYC vendor, we were in a **customer–supplier** relationship: there was a contract, and we could negotiate.

Naming it changed what we did. When you have no influence upstream, you have two options: become a **conformist** and adopt their model, or insulate yourself with an ACL. We insulated hard against the sponsor bank precisely because we could never change it. With the KYC vendor we insulated less and negotiated more.

**What it bought us.** When Northbank got its own licence and dropped the sponsor bank, the software change was mostly confined to the Core ACL and a reconciliation job. Ledger became the record of truth, and the ACL became a one-off migration path rather than a permanent link. That part took two people about six weeks, and no domain model was touched. The licence itself (scheme memberships, safeguarding, a new card BIN sponsor) was more than a year of work, most of it outside engineering.

`[UNCERTAIN]` Licence timelines vary enormously by jurisdiction; treat the year-two timing here as narrative, not as a planning assumption.

**On the wall.**

> **R3.** Never let an external system's model become your domain model. Translate at the edge, in a layer the consuming team owns.
>
> **R4.** Integration adapters belong inside the context that consumes them, not in a shared integration service.
>
> **R5.** For every external dependency, write down the relationship (customer–supplier, partner, or upstream with no influence) and your response to it (conform, translate through an ACL, or agree a published language). It dictates how much insulation you build.

---

# Act II — Modelling the money

## Chapter 3 — The day "transfer" meant five things

**The ask.** Let customers move money. It's one button in the app. Sam, our first product manager, had a mock-up and everything.

**The surprise.** In the sprint review, five people used the word "transfer" and meant five entirely different things. We only noticed because Mira started writing them on the board as they came up, and by the fifth she'd stopped taking notes and started laughing.

| What was said | What it actually is | Latency | Reversible? |
|---|---|---|---|
| "Move money between my own pots" | Book transfer, internal | instant | trivially |
| "Pay my landlord" | SEPA credit transfer | seconds (SEPA Instant) or next day, cut-offs | recall request only |
| "Pay a US supplier" | SWIFT / correspondent chain | often hours with gpi, sometimes days; fees along the chain | messy |
| "Refund that card payment" | Scheme message | days | scheme-defined |
| "My rent, monthly" | Standing order — a *schedule*, not a payment | n/a | cancel future only |

These five things share a verb and almost nothing else. Their failure taxonomies, cut-off times, regulatory obligations and reversal semantics all differ, and reversal semantics are the ones that get you on the front page.

**The wrong turn.** One `PaymentService` with a type enum. This is where the first version went, and to be fair it worked for a while.

```java
switch (payment.type) {
  case INTERNAL: ...
  case SEPA:     ...   // 400-line method
  case SWIFT:    ...   // nullable fields for everything
  case CARD:     ...
}
```

The signature is a table with forty columns, twenty-five of them nullable, and a `status` column whose valid transitions depend on `type`. Every new rail modifies shared code, which means every new rail risks every existing rail. Team throughput drops as the enum grows — and you can watch it drop, sprint by sprint, on the velocity chart.

**What worked.** Split by what the code *does*, not by what the entity is *called*.

```
  ┌─────────────────────┐
  │ Payment Initiation  │  customer intent, mandates, limits,
  │                     │  validation, scheduling, idempotency
  └──────────┬──────────┘
             │  PaymentRequested   (published language)
             ▼
  ┌─────────────────────┐
  │  Payment Execution  │  one adapter per rail, each owning
  │   ├ book-transfer   │  its own state machine, cut-offs,
  │   ├ sepa            │  error codes, retry policy
  │   ├ swift           │
  │   └ card-refund     │
  └──────────┬──────────┘
             │  FundsMoved / ExecutionFailed
             ▼
  ┌─────────────────────┐
  │       Ledger        │  the only place money is recorded
  └─────────────────────┘
```

Three things to notice:

**Initiation** owns the customer's intent and everything that's true regardless of rail: who is allowed to do this, how much, when, and is this a duplicate of something we already saw.

**Execution** is a family of rail adapters. Adding a rail means adding an adapter, not editing a `switch`. Each adapter can be its own service, or — R2 — start as a module and be promoted when it earns it. SWIFT and cards both eventually earned promotion. Book transfer never has, and probably never will.

**Ledger** does not know what a SEPA is. It knows debits and credits, and that ignorance is deliberate.

And between them, `PaymentRequested` — a deliberately stable, rail-agnostic, versioned contract that is nobody's internal model. That last clause matters more than it looks. A published language that happens to be one side's internal model is a coupling waiting to be discovered.

**What it bought us.** Two years later Northbank launched instant payments in a new market. New adapter. Two weeks. Zero changes to Initiation or Ledger. The existing rails could not regress, because their code was never opened.

**On the wall.**

> **R6.** When one word covers processes with different failure modes, latencies, or legal semantics, it is not one concept. Split it.
>
> **R7.** A growing type enum with a matching switch is a bounded context trying to be born.
>
> **R8.** Separate intent (what the customer asked for) from execution (what the rail did). They have different lifecycles and different owners.

---

## Chapter 4 — The balance, and the thing that owns it

**The ask.** Don't let customers spend money they don't have. Sam presented this as the simplest ticket of the quarter.

**The surprise.** "Balance" turned out to be at least three things, and each part of the company had quietly assumed theirs was *the* one:

- the **booked** balance — settled postings, the accountant's number;
- the **available** balance — booked, minus holds, plus any agreed overdraft, which is the number the customer thinks is theirs;
- the **value-dated** balance — what it will be on Thursday, when that cheque clears.

Customer support meant the first. The card system meant the second. Treasury meant the third. Nobody had noticed, because everybody said "balance."

**Wrong turn #1 — the mutable balance column.** The version every one of us has written at some point in our careers:

```
read  balance from accounts
if    balance >= amount
write balance = balance - amount
```

Two concurrent debits and the money leaves twice. You add a lock or a conditional update, and correctness returns. But the deeper problem remains: when a customer phones up disputing a figure, there is no way to explain how the number was reached, because the number is all you kept.

**Wrong turn #2 — the distributed transaction.** "Debit A and credit B must be atomic, so we need two-phase commit across services." It sounds rigorous. In practice: coordinator failure leaves accounts locked, overall latency becomes the latency of the slowest participant, and across independently deployed services talking through a broker there is no standard way to do it at all. (A distributed SQL database can give you cross-shard transactions inside *one* system; it does nothing for two services owned by two teams.) You are building a bespoke transaction coordinator and calling it a design.

**Wrong turn #3 — the customer-wide aggregate.** "Total exposure across all a customer's accounts must never exceed the limit, therefore Customer is the aggregate." This one nearly won the argument, because it's *true* that the rule exists. But it means every posting on any account serialises on one row. Our first business customer had three hundred accounts and became, architecturally, a single-threaded application.

**What worked.** Six decisions, and they hold up.

**1. Balance is derived, never stored as truth.** The ledger holds an immutable, append-only sequence of double-entry postings. Balances are projections of that sequence. A materialised running balance is a *cache* — rebuildable from postings — and it is labelled as a cache in the code, in the schema, and in the runbook, so that nobody six months later mistakes it for the source.

**2. The aggregate is the Account.** That is the smallest boundary containing the invariant *available balance must never go below zero* (with any agreed overdraft already counted in it). Contention is then sharded by account: two customers never wait for each other.

The exception is the bank's own internal accounts. The fee income account and the card settlement account take one leg of a large share of all postings. These *hot accounts* need their own treatment: split them into sub-accounts, or post to them in aggregated batches. Nobody needs their balance enforced in real time.

**3. Cross-account rules are policies, not invariants.** Total customer exposure is enforced *eventually*, by a Limits context reacting to posting events, with a defined breach action — block further debits, notify, unwind.

Before accepting this, we asked the business the question that turned out to be the most useful question in the entire build: **"if we detect the breach four seconds late, what actually happens?"**

Nearly every time, the answer is "nothing that isn't already handled." The demand for immediacy is usually inherited, not analysed. And the alternative — a hard distributed lock — has its own failure mode, which is worse and arrives at 3am.

**4. Holds are first-class.** An authorisation places a hold: a real ledger object with an expiry, not a silent mutation of a balance. So `available = booked − active holds + limit`, and every term in that equation is a thing you can point at.

**5. Reversal, never deletion.** A failed transfer doesn't roll back — it posts a compensating entry. In banking, the mistake is part of the permanent record. Ruth, our General Counsel, put it more sharply: *you are not allowed to have never made it.*

**6. Every command carries an idempotency key.** At-least-once delivery is a fact of life. Some brokers offer exactly-once processing inside their own boundary, but that guarantee ends the moment a side effect reaches a database or a payment rail. Replaying `Post(transfer-8842)` must be a no-op at any hour, from any retry loop. For postings, the transfer ID is stored with the posting itself, so the check never expires. For other commands, keep keys for longer than any retry could possibly arrive.

The transfer stopped being a transaction and became a saga:

```
   Initiation ──► Ledger: reserve on A  (hold placed)
                    │ ok
                    ▼
                  Execution: send to rail
                    │
          ┌─────────┴──────────┐
          │ ok                 │ failed
          ▼                    ▼
   Ledger: settle A      Ledger: release hold
   Ledger: credit B
   (or the clearing
   account, for an
   external rail)

   days later, if the rail returns the payment (e.g. a SEPA return):
   Ledger: post a reversal; the settled entry is never edited
```

**What it bought us.** Reconstructable history made audits cheap: the auditors' questions became queries, not projects. Contention scales with the number of accounts, not with the size of the bank. And because retries are safe, the whole thing runs on ordinary at-least-once infrastructure instead of exotic coordinators nobody wants to be on call for.

**On the wall.**

> **R9.** Put the aggregate boundary exactly around the invariant — no wider. A wider aggregate buys consistency you did not need and pays for it in contention.
>
> **R10.** Distinguish invariants (must hold within one transaction) from policies (must hold soon, with a defined remedy). Most "must be immediate" requirements turn out to be policies once you ask what happens if you're four seconds late.
>
> **R11.** Money systems append; they do not update. Corrections are new facts.
>
> **R12.** Every cross-context command is idempotent, or it is a future incident.

---

## Chapter 5 — When waiting became part of the domain

**The ask.** Screen outgoing payments against sanctions lists before they leave the bank. Non-negotiable, said Ruth, in the tone that ends conversations.

**The surprise.** The screening vendor answers in 200 milliseconds for ninety-nine percent of payments. For the rest, it returns `POSSIBLE_MATCH`, which means: *a human being will look at this, within twenty-four hours.*

There is no technical response time for that. There is only a business one. We had bought a system whose worst case was measured in a unit our code had no way to express.

**The wrong turn.** Treat it as a remote call, because it arrives through an API and everything that arrives through an API is a remote call.

So: screening is invoked synchronously inside the payment flow, wrapped in a timeout and a retry. Then the vendor degrades one Tuesday afternoon. The payment API's thread pool fills. The mobile app times out. Customers, being customers, hit the button again. The retries multiply the load on the thing that was already struggling.

The team's fix is a circuit breaker — and this is the moment the real problem surfaces, because somebody has to answer the question *what does the open state do?* Ship the payment unscreened? That's a regulatory breach and possibly a criminal one. Fail it? A customer's rent is now late and it's the 30th.

There is no correct answer, because the question is malformed. The root error was never the missing bulkhead. It was that a **twenty-four-hour business state had been modelled as an HTTP call.**

**What worked.** Make the wait a domain concept.

```
        payment submitted (inside Initiation)
              │
              ▼
        ┌─────────┐   clear      ┌──────────┐
        │Screening│─────────────►│ Accepted │──► PaymentRequested ──► Execution
        └────┬────┘              └──────────┘
             │ possible match
             ▼
        ┌─────────┐   released   ┌──────────┐
        │  Held   │─────────────►│ Accepted │
        └────┬────┘              └──────────┘
             │ rejected
             ▼
        ┌──────────┐
        │ Declined │  (+ customer notified, funds released)
        └──────────┘
```

**Held** is a first-class business state. It appears in the app — *"we're checking this payment"* — and it has its own SLA, its own metrics, and its own escalation path. The business manages it like any other queue.

A process manager inside Payment Initiation owns that state machine and reacts to events, so no thread blocks while a payment is held. Screening runs before `PaymentRequested` is published, which means Execution never sees a payment that hasn't been cleared.

And then the part we didn't see coming until Ade started on a Monday in March: the humans doing the reviews are not an implementation detail. Ade needed different data, a different interface, and (legally) a record of her reasoning. That's more than an admin screen. It is **Case Management**, a bounded context, and it was born the day we hired our first analyst.

**What it bought us.** Vendor slowness became a queue depth instead of an outage. Customers got an honest answer instead of a spinner. And when the regulator later asked why payment 8842 was delayed by nineteen hours, the answer was a stored decision with a name attached to it, rather than a log line and an apology.

**On the wall.**

> **R13.** If a step can take longer than a user will wait, it is a state in your domain, not a synchronous call in your code.
>
> **R14.** A new class of human user is a strong signal of a new bounded context. Analysts, agents and reviewers are not "an admin screen."

---

# Act III — Surprises that redrew the map

## Chapter 6 — Cards, and the day availability split a context

**The ask.** Issue debit cards. By this point we had a licence, a product team, and a certain amount of confidence.

**The surprise.** The card scheme does not make requests. It **demands answers**.

An authorisation message arrives and must be answered in roughly a second. Not on average — always. Including during the ledger's maintenance window, and including during the regional failover that takes ninety seconds.

`[UNCERTAIN]` Exact scheme timeouts and stand-in rules vary by network and by issuer contract; treat the numbers here as illustrative and confirm against your own scheme specification.

And if Northbank fails to answer, the scheme answers *on Northbank's behalf*, using rules Northbank configured in advance — and Northbank carries the liability for whatever it decides.

Dan read that clause out loud twice.

**The wrong turn.** The card handler calls Ledger synchronously to check funds and place a hold. In test, this is beautiful. It is the obvious design. In production:

- Ledger's p99 becomes the card p99 — and the card p99 is a contractual limit, not a dashboard.
- Any Ledger deploy is now a customer-visible card outage, experienced by someone at a petrol station at 7am.
- Two systems with completely different uptime requirements are welded together at their weakest joint.

Our first instinct was to make Ledger faster and more available. We got about three weeks into that before Mira pointed out we were solving the wrong problem: the two workloads have genuinely different requirements, and forcing one system to satisfy both means paying the highest price on every axis simultaneously. You end up with a ledger that costs like a card switch and a card switch that's as available as a ledger.

**What worked.** Authorisation becomes its own bounded context, with its own replica of the truth it needs.

```
  scheme ──►  ┌────────────────────────┐
              │   Card Authorisation   │
              │   • own funds view     │
              │   • velocity/risk rules│
              │   • stand-in policy    │──►  answer in ms
              └───────────┬────────────┘
                          │ AuthorisationApproved
                          ▼
              ┌────────────────────────┐
              │        Ledger          │   hold posted
              └───────────┬────────────┘
                          ▲
   clearing file ─────────┘  ClearingReceived ──► settle,
                                                  release hold,
                                                  reconcile
```

The domain insight that makes this correct — and it is a domain insight, not a technical one:

**An authorisation is a promise. Settlement is the truth.** They are different facts. They arrive days apart. They sometimes disagree, and the business already has processes for when they do.

So Authorisation keeps a continuously-updated projection of available funds, fed by Ledger events. It is *allowed* to be a few hundred milliseconds stale, because an authorisation is inherently a bet on a balance that might change in the next second anyway. The business accepted that risk long before we showed up.

This has a consequence that's easy to miss. The Chapter 4 invariant (available balance never below zero) no longer holds within one transaction for card spend. Authorisation approves against its projection, and the hold reaches Ledger a moment later. Two card payments a few milliseconds apart could both be approved against the same money, and a SEPA payment reserved in Ledger can't see an approval that hasn't arrived yet. So Authorisation adds its own approvals to its projection immediately. For cards, the invariant becomes a policy (R10): the rare overdraft is treated as an unarranged overdraft, which the bank already has a process for. The risk team agreed to that trade in writing.

When the feed goes stale beyond a threshold, Authorisation degrades to explicit **stand-in rules**: approve up to X, decline above, always decline category Y. Those rules belong to the risk team, who can change them without a deploy, because they are a business risk decision and always were.

Reconciliation — the difference between what was promised and what settled — became its own supporting context shortly afterward. Different actors (ops), different cadence (daily files), its own exceptions process. It was the R14 signal again, a new kind of user, and this time we spotted it early.

**What it bought us.** Ledger can be taken down for maintenance and cards keep working. Card latency is owned by the team accountable for card latency. And the stand-in behaviour — which is genuinely a business decision about risk appetite — is expressed in the domain, rather than being an accidental consequence of whatever number somebody typed into a timeout config in 2024.

**On the wall.**

> **R15.** Different availability, latency or consistency requirements are as strong a boundary force as different language. Do not make one system satisfy the union of two requirement sets.
>
> **R16.** A context may keep its own replica of another context's data. That is not duplication to be eliminated — it is the price of autonomy, and the staleness window is a design decision to be stated out loud.

---

## Chapter 7 — The regulator asks a question you cannot answer

**The ask.** None. A letter arrived. Ruth walked it over rather than emailing it, which told us most of what we needed to know.

Two questions:

1. *"Why was customer 44921 declined an overdraft on 3 March?"*
2. *"Reconstruct the state of all accounts as of 31 December, including which product terms applied."*

**The surprise.** We could not answer either one.

Our databases held current state. The decision engine had been deployed eleven times since March. The rules that produced that decline no longer existed in any running system, in any artefact registry, in any form we could reconstruct with confidence. The honest answer to both questions was "we can't," and Ruth was not going to write that letter.

**Wrong turn #1 — the central audit service.** The reflex fix. Every service fires `audit.log(...)` at a shared `AuditService` with a generic `{actor, action, payload}` schema.

Two problems, both fatal. The payloads are shaped by whatever each caller felt like sending that day, so nothing is queryable across services. And the service is owned by nobody, so its schema is a free-for-all that only ever grows. It can tell you *something happened*. It can never tell you *why*.

**Wrong turn #2 — event-source everything.** Chastened, and with the letter still on the wall, we nearly declared event sourcing mandatory platform-wide.

Notification preferences would have become an event stream. So would onboarding form drafts. Every team would pay the cost of versioning, replay and projection rebuilds for data that no human being will ever ask about. We got far enough to model and estimate it: roughly two quarters of work spread across every team. The CRUD contexts would take on all of the complexity and receive none of the benefit.

That is pattern as policy, the Chapter 1 mistake again.

**What worked.** Ask what must be **reconstructable**, treat that as a domain requirement rather than a logging concern, and then apply the expensive pattern only where it pays for itself.

| Context | Requirement | Pattern |
|---|---|---|
| Ledger | Full history for the legal retention period (years, not forever) | Already append-only; balances derive from postings, which is event sourcing in all but name |
| Decisioning | Explain any past decision | Decision records: inputs + rule version + outcome, immutable |
| Consent / mandates | Prove what was agreed, and when | Event-sourced |
| Notification prefs | Current value only | Plain CRUD |
| Case management | Who did what, when | Append-only activity log inside the context |

The key artefact — and this is the thing I'd take to any bank I ever worked at again — is the **decision record**. It is a domain object, not a log entry:

```
DecisionRecord
  decision_id, subject_party_id, taken_at
  decision_type:    OVERDRAFT_APPLICATION
  inputs_snapshot:  { income, bureau_score, tenure, ... }
  ruleset_version:  "credit-policy-2026-02-11"
  outcome:          DECLINED
  reasons:          [ AFFORDABILITY_FAIL ]
```

Rulesets are versioned and immutable. Deploying new rules never destroys old ones. And critically, the record stores the *version identifier*, not a copy of the rules — because the Decisioning context keeps every version forever, and duplicating them into every record would be both wasteful and, eventually, inconsistent.

Two newer obligations made decision records essential rather than nice to have. Under GDPR Article 22, sharpened by the EU court's 2023 SCHUFA ruling on credit scores, a customer can contest an automated credit decision and ask for an explanation. And the EU AI Act classes creditworthiness scoring as high-risk, with its own record-keeping duties.

`[UNCERTAIN]` Check the AI Act's current application dates for high-risk systems; they have been under review.

**Regulatory Reporting** became its own bounded context, strictly downstream. It subscribes to events, builds its own report-shaped models, and owns an ACL to the regulator's fixed-width and XML formats. That's the Chapter 2 pattern, pointed the other way.

**What it bought us — and the trap it prevents.** The single most common failure at this stage is **upstream contamination**. A report needs a field, so a column called `fca_ref_code` appears in the Ledger schema. It's a two-line change. Nobody objects.

Do that ten times and your core domain has become a shopping list of other people's requirements, and no one can explain what half its columns are for. So: **reporting pulls; it never pushes.** We wrote that on the wall in larger letters than the rest.

**On the wall.**

> **R17.** "Reconstructable on demand" is a business requirement. Decide it per context, not per platform. Event sourcing is a tool, not a policy.
>
> **R18.** Record decisions as domain objects — inputs, rule version, outcome, reasons. Logs explain systems; decision records explain the bank.
>
> **R19.** Reporting and analytics are downstream consumers. If their needs are changing upstream schemas, the boundary has already failed.

---

## Chapter 8 — Products change weekly; contracts must not

**The ask.** Sam wanted a savings account with tiered interest, a fee schedule he could change monthly, and a promotional rate for new customers in one market only. Standard product management. Reasonable asks, all of them.

**The surprise.** Ruth again. If a customer's fee is disputed in 2031, Northbank must be able to show which terms were in force *for that customer* on the day. And changing a fee for existing customers generally requires notice — which means old and new terms have to run **in parallel**, for months, on purpose.

So it isn't "change the rate." It's "have both rates, know who is on which, and be able to prove it in five years."

**Wrong turn #1 — rules scattered through the services.** Interest logic lives in Servicing. Fee logic lives in Ledger. Promo eligibility lives in Onboarding. Now a "simple" rate change is a three-team, three-deploy, sequenced coordination.

The real damage is cultural, and it happens fast: product managers learn to fear engineering, and stop asking for product changes. They start asking for feature flags instead, because a flag is something they can get.

**Wrong turn #2 — flags everywhere.** Which brings us to `if (flags.promoRateQ3)`, copied into one service after another. It works, briefly. Then somebody asks what rate a given customer had last March, and the answer lives in a SaaS tool with thirty-day retention. Your pricing history has been deleted by a vendor's default setting.

**Wrong turn #3 — the runtime rules service.** The sophisticated-looking one. A central `RulesService` that every context calls synchronously for every decision.

It becomes a shared mutable brain: a single point of failure, a coupling point for every team, and — the detail that kills it — still no history of what it actually returned at the moment it mattered.

**What worked.** A **Product Catalog** context that publishes immutable, versioned product definitions, and consuming contexts that bind to a version and *record the binding*.

```
  ┌───────────────────────┐
  │   Product Catalog     │   savings-classic  v1 ─ v2 ─ v3
  │  (owns definitions,   │   each version immutable, dated,
  │   not customers)      │   published as an event
  └──────────┬────────────┘
             │ ProductVersionPublished
       ┌─────┴──────┬─────────────┐
       ▼            ▼             ▼
   Servicing      Statements  Onboarding
   binds v2       shows v2    offers v3
   for acct 91    terms       to new applicants
```

Three consequences worth spelling out.

Every account stores a `product_version_id`. **Not the rate — the version.** That single choice is what makes 2031 answerable.

Migrating customers between versions is an explicit, auditable domain event — `AccountMigratedToVersion` — usually with a notice period, sometimes requiring consent. It is a business process with a workflow and an owner. It is not a data update, and the day someone runs it as an `UPDATE` statement is the day you have lost the audit trail.

And Catalog *defines* while Servicing *applies*. Interest and fee calculation lives in Servicing, which reads whatever version the account is bound to. Definition and application are separate contexts because they have wildly different change rates — which is the actual lesson here.

**What it bought us.** Product managers ship a new version (new rates, new fee amounts, new tiers) without an engineering deploy. A new *kind* of rule, such as a fee triggered by something we'd never charged for, still needs code in Servicing. The Catalog only moves values the code already understands. Any historical pricing question is answerable from data. And the change-rate mismatch that had been tearing at the Ledger — weekly pricing volatility inside a system that should change once a year, if that — was resolved by moving the volatility to where it belonged.

**On the wall.**

> **R20.** When one part of a context changes weekly and the rest changes yearly, the fast part is a separate context trying to escape.
>
> **R21.** Bind to versions, not values, and store the binding. "What did we promise this customer?" must be answerable from data, not from git history.

---

## Chapter 9 — "We need a single view of the customer"

**The ask.** Support agents were opening six browser tabs to help one caller. Leadership, watching a support session, asked for Customer 360. It was a perfectly reasonable request.

**The surprise.** It sounds like a data problem. It is a **presentation problem**, and which reading you choose decides whether you build a screen or rebuild the company's data model.

**Wrong turn #1 — the canonical customer master.** A `CustomerService` — or, if there's budget, an MDM platform — becomes the one true customer record that every context must use.

The model has to satisfy everyone, so it acquires KYC fields, marketing consent, credit score, mail preferences, tax residency, vulnerability flags, business registration details. Two hundred columns. Thirty stakeholders. A change queue measured in months, with every team in the company waiting in it.

This is the Chapter 1 mistake again, only now it has a budget and a governance committee.

**Wrong turn #2 — the shared domain library.** To avoid duplicating structs, someone publishes `northbank-common-domain`, containing `Customer`, `Account`, `Money`, `Payment`. It is well-intentioned and well-written and it is a catastrophe.

A field added by one team triggers a version bump. Eleven services must upgrade and redeploy together. You have built a **distributed monolith**: all of the operational cost of microservices, none of the independence. And it happened via a pull request that looked like good hygiene.

**What worked.** Share identity. Do not share attributes.

```
        ┌──────────────────────────────┐
        │       Party (identity)       │
        │   party_id, links, aliases   │  small, stable,
        │   legal name only            │  boring on purpose
        └──────────────┬───────────────┘
                       │ party_id
      ┌────────────┬───┴────────┬─────────────┐
      ▼            ▼            ▼             ▼
  Onboarding    Lending      Payments     Servicing
  "Applicant"   "Borrower"  "Counterparty" "Accountholder"
  own model     own model    own model     own model
                       │
                       ▼
        ┌──────────────────────────────┐
        │  Agent Desktop (read model)  │
        │  composes from events;       │
        │  built for the support team  │
        └──────────────────────────────┘
```

**Party** owns only what is genuinely universal: the identifier, the links between identifiers, the legal name. It is deliberately tiny, and defending its tininess became a recurring job. Everything a specific context cares about lives in that context, in that context's words.

The 360 view is a **CQRS read model**, built from published events and owned by one engineering team that works day to day with support (Collections, which already owned Case Management). It is not a source of truth. It never writes back. It is optimised for a phone call, which is a completely different design target from consensus.

On sharing code, we ended up with a rule we never broke again: share **contracts** (event and API schemas, generated clients) and **technical libraries** (logging, tracing, crypto). Never share domain models. Duplicated structs are cheap. Coupled release trains are not.

**What it bought us.** Teams changed their model of a person without a cross-company negotiation. The support view got better because one team owned it and used it daily. And — the one nobody predicted — the compliance requirement to delete a customer stayed *tractable*, because deletion became a coordinated set of context-local operations against a single identifier, rather than an archaeology project across two hundred columns of unclear provenance. There were limits. Ledger postings and decision records must be kept for the legal retention period, so for those, "delete" means pseudonymise: the records stay, and the link from `party_id` to a real person is removed once retention allows.

**On the wall.**

> **R22.** Same person, different models, one shared identifier. Resist the canonical entity — it is a boundary-destroying machine.
>
> **R23.** Share contracts and infrastructure code. Never share domain models. The shared domain jar is how a distributed monolith is born.
>
> **R24.** "Single view of X" is almost always a read-model requirement, not a write-model one.

---

## Chapter 10 — "A loan is just an account"

**The ask.** Launch a personal loan product.

**The surprise.** There wasn't one, at first, and that was the danger. A loan genuinely *does* look like an account. It has a balance, a customer, and transactions. The pull to reuse the existing Accounts code was enormous — and, crucially, the estimate that assumed reuse was the one that got approved. Nobody chose the wrong architecture. The budget chose it.

**The wrong turn.** Add loan support to Servicing. Here is the `accounts` table, six months later:

```
  ...
  + interest_rate                  (null for current accounts)
  + term_months                    (null for current accounts)
  + apr                            (null)
  + arrears_stage                  (null)
  + collections_owner_id           (null)
  + early_settlement_quote_basis   (null)
  + forbearance_flag               (null)
```

Half the columns null for half the rows. That is the classic signature of two concepts sharing a table, and it's the easy part of the diagnosis.

The behavioural collisions are worse:

- **"Balance"** is an asset to the customer in one case and a liability in the other. The sign convention fights itself, forever, in every report.
- **Closing** a current account is trivial. Closing a loan means an early settlement quote with statutory interest rebate rules.
- **A missed payment** on a current account is an overdraft. On a loan it starts a regulated arrears process with mandated communications on a mandated timetable.

And so every lending change risked the deposit business, and vice versa. The teams started coordinating releases — which, as Chapter 14 will explain, is not a process problem. It is a boundary telling you something.

**What worked.** Lending became its own context — separate model, separate team, separate deploy — while the genuinely shared mechanics were recognised for what they were: a generic subdomain.

```
   ┌────────────────┐         ┌────────────────┐
   │    Deposits    │         │    Lending     │
   │  Accountholder │         │    Borrower    │
   │  overdraft     │         │    arrears     │
   └───────┬────────┘         └───────┬────────┘
           │ postings                 │ postings
           └────────────┬─────────────┘
                        ▼
            ┌───────────────────────┐
            │   Double-entry core   │  generic subdomain:
            │   debits, credits,    │  a library, or a thin
            │   balancing, audit    │  platform service
            └───────────────────────┘
```

Two naming notes. "Deposits" is what we had been calling Servicing; once Lending existed, "servicing" no longer said whose accounts. And the bottom box *is* Ledger. By this point Ledger had been stripped back to postings, holds and balances, running on an open-source double-entry library instead of the engine we had started writing ourselves. Overdraft terms, interest and fees had moved to Deposits.

The distinction that makes this work, and it took us a while to articulate:

The **double-entry engine is generic**. Every bank in the world needs the same one. Sharing it is correct — and it is safe to share *precisely because it is semantically empty*. It has no business language of its own, so it cannot leak meaning between contexts. That's the test for a safe shared component, and it is a much narrower test than "we both use this."

The **loan and the deposit account are not generic**. They share a shape and nothing else.

Collections and arrears then split off in turn, for the R14 reason: a new kind of human user (collections agents), different regulation, different cadence. By this point we recognised the pattern within a week rather than a year, which is the only real evidence that any of this was being learned.

**What it bought us.** Mostly, it bought us a working phrase. Structural similarity is the most reliable false signal in domain modelling. Two things with identical fields and different rules, lifecycles and owners are two things.

The test is not *"do these look alike?"* The test is: **"will these change for the same reason, at the same time, by the same team?"**

**On the wall.**

> **R25.** Reuse behaviour, not shape. Shared structure with different rules is a coincidence, not a design.
>
> **R26.** Generic, semantically-empty machinery (double-entry, money arithmetic, scheduling) is safe to share. Anything carrying business meaning is not.

---

# Act IV — Geography, scale, and people

## Chapter 11 — The second country

**The ask.** Launch in a second market. "It's the same product, just translated," said the board deck.

**The surprise.** It is not the same product. Lena, who came in to lead the German market, spent her first fortnight producing a list that ended the debate:

- **A separate licence.** Since Brexit, a UK bank cannot passport into the EU. Germany meant a new EU-licensed entity, with its own regulator, capital and board.
- Different payment rails, with different cut-offs and message formats.
- Different national identifier formats, and different KYC evidence rules.
- Different consumer-credit law: interest calculation conventions, mandatory cooling-off periods, different arrears timelines.
- A regulator wanting different reports on a different schedule.
- **Data residency**: certain customer data may not physically leave the country.

`[UNCERTAIN]` Residency rules differ substantially by jurisdiction and by data category; verify with counsel before designing your topology around them.

That last item is a constraint on *where bytes may sit*, and it will reshape your architecture whether or not the architects choose to participate.

**Wrong turn #1 — conditionals.** `if (market == "DE")` appears in Onboarding. Then in Servicing. Then in Ledger. Then in the reporting jobs. Each new market makes the code more expensive for every existing market, and you can prove it with a stopwatch: market three takes longer than market two, and market four takes longer still.

**Wrong turn #2 — the fork.** Copy the whole platform per country. Now every bug is fixed N times, every core improvement is a merge, and the second market's version drifts steadily until you have two different products sharing a logo and a board meeting.

**What worked.** Separate what is universal from what is jurisdictional, and let the boundary follow the law.

```
        ──  GLOBAL  (market-agnostic)  ──
        Double-entry core   ·   Product Catalog schema
        Party identity      ·   Card authorisation engine
                         │
          ┌──────────────┴───────────────┐
          ▼                              ▼
   ──  MARKET: UK  ──            ──  MARKET: DE  ──
   UK KYC policy                 DE KYC policy
   Faster Payments adapter       SEPA Inst adapter
   UK regulatory reporting       DE regulatory reporting
   UK credit policy              DE credit policy
   UK customer data store        DE customer data store
```

Three disciplines make this hold, and all three were tested:

**1. A market context is a real context, with a real team — not a config file.** Its job is to hold everything jurisdiction-specific so that the global contexts can remain ignorant of geography. Ignorance, here, is an asset.

**2. Global contexts never contain market conditionals.** If a global context needs to behave differently per market, it *asks* the market context for a policy value through a published contract — or, more often, the responsibility belonged in the market context all along and the request itself was the smell.

**3. No context spans a residency boundary.** A context holding both UK and DE restricted data must be deployed twice, once per jurisdiction, with no shared store. That is only possible if the boundary was drawn so that residency-bound data doesn't straddle it. This applied to Party too. The global Party index kept only the opaque `party_id` and the links between identifiers. The legal name it had held since Chapter 9 moved into each market's customer data store, so nothing personal sits in a global context.

Which means jurisdiction has to be a boundary force **from the start** — considered on day one, when there is only one market and it feels like premature abstraction. It isn't. It's the one force that cannot be retrofitted cheaply, because retrofitting it means splitting a context that has already grown a database.

**What it bought us.** When we scoped a third market, it was bounded work for a new market team, not a platform negotiation. Legal changes in one jurisdiction could not break another. And when the German regulator asked us to demonstrate that German data stays in Germany, the answer was a deployment topology diagram, produced in an afternoon, rather than a six-week data-flow investigation with an uncertain ending.

**On the wall.**

> **R27.** Jurisdiction is a boundary force. Draw contexts so that a legal requirement can be satisfied by deploying a context differently, never by splitting one.
>
> **R28.** Global contexts hold mechanics. Market contexts hold policy. A market conditional inside a global context is a boundary violation.

---

## Chapter 12 — Scale, and the multi-region trap

**The ask.** Four million customers. Operational-resilience rules (impact tolerances for important business services in the UK, DORA in the EU) that in practice meant surviving the loss of a cloud region. A target of continuous availability.

**The surprise.** Our first design was one logical ledger, replicated active-active across two regions, with distributed consensus on every posting. It was elegant on the whiteboard.

It also adds a cross-region round trip to the write path. Posting latency goes from single-digit milliseconds to tens of milliseconds. And during a network partition the system must choose between refusing writes and diverging — there is no third option, no configuration flag, no vendor. It is a property of the physics of the situation, and no amount of architecture will negotiate with the speed of light.

**The wrong turn.** Pursue global strong consistency for everything, then attempt to claw back performance with caching.

This is worth naming precisely, because it looks like a compromise and isn't. The cache reintroduces exactly the staleness you spent the consistency budget to eliminate — except now the staleness is undocumented, unbounded, and different for every caller. You paid full price and got a worse product.

**What worked.** Partition along boundaries that already exist in the domain, and be explicit about what each context actually needs.

**1. Cells.** Customers, and their accounts, are assigned to a cell — a complete, independent stack in one home region. A cell serves a slice of customers end to end. Cross-cell interaction happens only through the same asynchronous contracts we already use between contexts. Blast radius becomes one cell.

**2. Single writer per partition.** All writes for account X go to X's home region. That is what makes the Chapter 4 invariant enforceable with an ordinary local transaction. Other regions hold read replicas and, on failover, take ownership of the partition explicitly and visibly.

The cost is written down. Replication to the other region is asynchronous, so losing a region can lose the last few seconds of acknowledged postings. We stated that recovery point objective, agreed it with the regulator, and built the recovery: on failover, the new owner reconciles against the payment rails and the card scheme, which keep their own records of what we confirmed. If your RPO has to be zero, the alternative is synchronous replication to a second site close enough that the round trip is cheap.

**3. Classify each context honestly.**

| Context | Needs | Topology |
|---|---|---|
| Ledger | Strong, per-account | Single writer, home region, async replica |
| Card authorisation | Fast, available, tolerates staleness | Active in every region, own projection |
| Party index | Tiny, read-heavy, global | Replicated read-only everywhere |
| Product Catalog | Rarely written, read everywhere | Replicated read-only |
| Reporting | Batch, no availability need | One region, rebuilt from events |

**The topology falls out of boundaries we had already drawn for domain reasons.** We split card authorisation in Chapter 6 because of availability, years earlier, for reasons that had nothing to do with regions — and that split is exactly what now allows cards to keep working through a regional failover.

Good domain boundaries pay twice. The second payment arrives at infrastructure scale, and it's usually larger than the first.

**4. No end-to-end exactly-once.** Everything crossing a context boundary is at-least-once with idempotency keys (R12) and explicit ordering assumptions declared per stream. Assume duplicates. Assume reordering. Design so that both are boring.

**What it bought us.** Availability targets met per context, at the cost each context actually justifies — instead of every read in the bank paying the ledger's consistency price.

**On the wall.**

> **R29.** Choose consistency per context, never per platform. A platform-wide consistency policy means every context pays the strictest one's price.
>
> **R30.** Partition writes along an aggregate boundary. If your sharding key does not match your aggregate, you have a distributed transaction in disguise.

---

## Chapter 13 — Ten teams, sixty services, and Conway's law

**The ask.** None. Throughput simply fell, over about two quarters, and nobody could say why. Every team reported that things were fine. Every team was telling the truth.

**The surprise.** The architecture diagram was correct. It was the *second* diagram — the one nobody had drawn — that explained everything: which teams have to talk to each other to ship a feature.

A typical release now involved four teams, a sequenced deploy, and a shared spreadsheet with a tab called "order of operations." Priya found the spreadsheet and, to her credit, did not shout.

**Wrong turn #1 — the architecture team owns boundaries.** A central group reviews every service and contract change, to keep things coherent.

It becomes a queue. Worse, its members are the only people who understand the whole map — which is exactly *why* they can't keep up. And teams, being teams, route around them: the review becomes a formality applied after the decision, which is the worst of both worlds.

**Wrong turn #2 — the shared release train.** Fortnightly coordinated releases, "to keep things consistent."

This is a monolith's deployment schedule applied to a distributed system. You now pay distributed-system costs to obtain monolith release agility. Teams adopt it anyway, every day.

**Wrong turn #3 — services per developer.** Somebody notices that high-performing companies have many services, and concludes that many services cause high performance. Sixty services and ten teams means several services per person, each with its own pipeline, dashboards, on-call rota and dependency updates. The operational tax quietly consumes the capacity the services were supposed to free up.

**What worked.** Treat the bounded context as an **ownership boundary**, and align teams to it.

```
  Team Payments      owns  Initiation, Screening, SEPA adapter,
                           SWIFT adapter, Card refunds
  Team Accounts      owns  Ledger, Deposits, Statements,
                           Reconciliation
  Team Cards         owns  Authorisation, Card lifecycle
  Team Onboarding    owns  Onboarding, Party, KYC ACL,
                           Notifications
  Team Lending       owns  Origination, Loan servicing
  Team Collections   owns  Arrears, Case management,
                           Agent Desktop
  Team Market-UK     owns  UK policy, UK rails, UK reporting
  Team Market-DE     owns  DE policy, DE rails, DE reporting
  Team Risk          owns  Decisioning, Limits, Product Catalog
  Platform (enabling) owns runtime, pipelines, contract tooling
```

Product Catalog sits with Risk because, at Northbank, pricing is a risk-appetite decision. In another bank it might belong to a product team. What matters is that exactly one team owns it.

Four rules keep it working:

**One context, one team.** A team may own several contexts. A context is *never* owned by two teams. That situation is not a staffing arrangement — it is a boundary in the wrong place, and it will produce the coordination problem you're trying to staff your way out of.

**The context map is a first-class artefact**, maintained and versioned like code, naming every relationship: customer-supplier, conformist, partner, published language, separate ways. It is the map of coupling. When throughput drops, it is the document leadership should be reading, not the org chart.

**Contracts are the coordination unit.** Teams negotiate events and APIs — not schemas, not sprint plans. Contract changes follow expand-contract: add the new field, migrate consumers, remove the old. Never a synchronised cutover, because a synchronised cutover is a release train with better marketing.

**Platform is an enabling team, not a gatekeeper.** It makes the right thing easy — paved-road pipelines, contract testing, observability — and it does not approve designs. The moment it approves designs it becomes wrong turn #1.

On service count: it is an **output, not a target**. A team that cannot comfortably operate what it owns has too many services, regardless of how tidy the diagram looks.

`[UNCERTAIN]` Sensible service-per-team ratios vary enormously with tooling maturity; the reliable signal is on-call load and change failure rate, not a number somebody read in a blog post.

**What it bought us.** The number of teams involved in an average change dropped back toward one. That single metric predicted delivery performance better than any diagram we ever drew — including the good ones.

**On the wall.**

> **R31.** A bounded context is an ownership boundary. If two teams must coordinate a release, the boundary is in the wrong place — fix the boundary, not the process.
>
> **R32.** Maintain the context map as a living document. It is your coupling map, and coupling is what actually determines your speed.

---

## Chapter 14 — The boundary you got wrong

**The ask.** None. This chapter is the one every guide leaves out: **you will draw a boundary wrongly, and recovering from it is a skill you should practise on purpose.**

**The situation.** Early on, we split Statements out of Servicing, because generating statements felt like a separate concern. It felt obviously right at the time. It was one of the tidier decisions of that year.

Two years later:

- Every statement change required a Servicing change in the same release.
- The two exchanged around forty synchronous calls to render one statement.
- Statements held a near-complete copy of Servicing's model, permanently slightly behind.
- Both were owned by the same team, who had quietly started deploying them together and not mentioning it.

**The wrong turn — defend it.** Add a cache to reduce the chattiness. Add a shared library to reduce the duplication (see R23 for how that ends). Add a coordinated deploy script and a runbook.

Each of these treats a symptom, and each one increases the cost of the eventual correction. Boundaries acquire defenders, because somebody chose them and is still in the building. Sunk cost is a real force in architecture. It isn't on the list of eight because it never creates a boundary; it only keeps bad ones alive.

**The diagnostic.** A boundary is wrong when you see:

- **Chatty synchronous traffic** — many calls to serve one operation.
- **Lockstep deploys** — A and B always ship together.
- **A shared invariant** — a rule that neither side can enforce alone.
- **Mirrored models** — B stores most of A's data just to function.
- **A shared owner who wishes they weren't split** — the strongest signal by far, and the one least likely to be written down anywhere.

One of these is a smell. Three is a diagnosis.

**What worked — merge, then re-split.**

```
  step 1   collapse into one deployable,
           keep both as internal modules
           (no domain logic changes)

  step 2   let the real seam reveal itself
           — it is usually somewhere else
           entirely, and sometimes there
           is none

  step 3   re-split along the seam the code
           is actually showing you — if it
           still deserves splitting at all
```

Merging isn't a failure. It returns a boundary to the cheap-to-change state of Chapter 1 (R2), so that it can be moved at all. Consumers are protected by keeping the published contracts stable across the merge: expand-contract on APIs, the strangler pattern for callers, and a transactional outbox or change-data-capture plus a backfill for data. Avoid dual writes from application code; the two copies drift apart the first time one write fails.

In our case, the merged service stayed merged. There was no seam between "statements" and "servicing" at all. The one part with a real reason to stand apart was the *regulated content* of a statement (which fields the law requires, per market). That is jurisdiction, so it moved into the market contexts (R28). Rendering became a library.

And then the actual lesson, which took us longer to see than the fix. The original split was made on a **technical** concern ("generating documents is different work") rather than on a domain force. We checked afterwards: none of the eight forces from Act 0 applied, which is why it never worked.

**On the wall.**

> **R33.** Boundaries drawn on technical concerns (rendering, batch, "the API layer") fail. Boundaries drawn on domain forces hold.
>
> **R34.** Merging two services is a legitimate, healthy refactor. Architectures that only ever split are not evolving — they are accumulating.
>
> **R35.** Re-examine the map on a schedule, not only when it hurts. The domain moved; the boundaries should be allowed to move with it.

---

## The finished map

```
                         ┌─────────────┐
                         │  Mobile /   │
                         │  Web / BFF  │
                         └──────┬──────┘
                                │
        ┌───────────┬───────────┼────────────┬──────────────┐
        ▼           ▼           ▼            ▼              ▼
   ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌──────────┐ ┌────────────┐
   │Onboard- │ │ Payment │ │ Lending │ │  Cards   │ │  Deposits  │
   │  ing    │ │ Initn.  │ │         │ │          │ │            │
   └────┬────┘ └────┬────┘ └────┬────┘ └────┬─────┘ └─────┬──────┘
        │           │           │           │             │
        │      ┌────▼────┐      │           │             │
        │      │ Payment │      │           │             │
        │      │  Exec.  │      │           │             │
        │      │ (rails) │      │           │             │
        │      └────┬────┘      │           │             │
        │           │           │           │             │
        └───────────┴─────┬─────┴───────────┴─────────────┘
                          ▼
              ┌─────────────┐      ┌──────────────┐
              │   Ledger    │◄────►│Reconciliation│
              └──────┬──────┘      └──────────────┘
                     │ events
          ┌──────────┼────────────────┐
          ▼          ▼                ▼
     ┌────────┐ ┌─────────┐    ┌────────────┐
     │ Limits │ │  Agent  │    │ Regulatory │
     │        │ │ Desktop │    │ Reporting  │
     └────────┘ └─────────┘    └────────────┘

   used by the contexts above, not fed by Ledger:
     Screening ........ Payment Initiation, before PaymentRequested
     Decisioning ...... Onboarding, Lending
     Product Catalog .. publishes versions to Deposits, Lending, Onboarding
     Case Mgmt ........ Screening holds, Collections

   inside the top-row contexts:
     Lending: origination, loan servicing, Collections/arrears
     Cards: authorisation, card lifecycle
     Deposits: servicing, statements (merged back, Chapter 14)

   supporting:  Party (identity) · Notifications
   per market:  policy · rails adapter · local reporting
```

Nothing in this map came from the day-one whiteboard.

Every context was created when a **force** appeared — a new word, a new actor, a new law, a new latency requirement. Several of them exist because we merged an earlier guess and re-split it somewhere better. The map is not a plan that was executed. It is a record of what we learned, in the order we learned it.

If you take one thing from all of this: the goal was never to draw the right boundaries at the start. It was to stay cheap to be wrong for as long as possible, and to notice quickly when we were.

---

# Appendix A — The rules

**Starting out**

| | |
|---|---|
| **R1** | Services on day one = boundaries you are confident about. |
| **R2** | Enforce boundaries in code before deployment; modules are cheap to move. |

**Integration**

| | |
|---|---|
| **R3** | Never adopt an external model as your domain model. |
| **R4** | Adapters live inside the consuming context. |
| **R5** | Name the relationship type for every dependency. |

**Decomposition**

| | |
|---|---|
| **R6** | Different failure modes / latencies / legal semantics = different concepts. |
| **R7** | A growing type-enum with a switch is a context trying to be born. |
| **R8** | Separate intent from execution. |

**Consistency**

| | |
|---|---|
| **R9** | Aggregate boundary = invariant boundary, no wider. |
| **R10** | Distinguish invariants from policies. |
| **R11** | Append; never update. Corrections are new facts. |
| **R12** | Idempotency on every cross-context command. |

**Process and time**

| | |
|---|---|
| **R13** | Waits longer than a user tolerates are domain states, not calls. |
| **R14** | A new class of human user signals a new context. |

**Autonomy**

| | |
|---|---|
| **R15** | Availability / latency / consistency differences are boundary forces. |
| **R16** | Local replicas are the price of autonomy; state the staleness window. |

**Evidence**

| | |
|---|---|
| **R17** | Reconstructability is a per-context business requirement. |
| **R18** | Record decisions as domain objects, with rule versions. |
| **R19** | Reporting pulls; it never pushes changes upstream. |

**Change rate**

| | |
|---|---|
| **R20** | The fast-changing part of a context wants to be its own context. |
| **R21** | Bind to versions, store the binding. |

**Sharing**

| | |
|---|---|
| **R22** | Same person, different models, one identifier. |
| **R23** | Share contracts and infrastructure; never domain models. |
| **R24** | "Single view of X" is a read-model requirement. |
| **R25** | Reuse behaviour, not shape. |
| **R26** | Only semantically-empty machinery is safe to share. |

**Geography**

| | |
|---|---|
| **R27** | Jurisdiction is a boundary force; contexts must not straddle one. |
| **R28** | Global holds mechanics, market holds policy. |

**Scale**

| | |
|---|---|
| **R29** | Consistency is chosen per context, never per platform. |
| **R30** | Partition writes along aggregate boundaries. |

**People**

| | |
|---|---|
| **R31** | One context, one team; coordinated releases mean a wrong boundary. |
| **R32** | The context map is a living artefact — it maps your coupling. |

**Evolution**

| | |
|---|---|
| **R33** | Technical-concern boundaries fail; domain-force boundaries hold. |
| **R34** | Merging services is a healthy refactor. |
| **R35** | Re-examine boundaries on a schedule. |

---

# Appendix B — Anti-pattern quick index

If you recognise yourself in the left column, the chapter in the right column is the one to read.

| Symptom | Anti-pattern | Chapter |
|---|---|---|
| One service per noun | Entity decomposition | 1 |
| `integration-service` owned by nobody | Shared gateway | 2 |
| External status codes in your domain | Accidental conformist | 2 |
| `type` enum + giant switch | Merged contexts | 3 |
| Read-modify-write on a balance | Mutable truth | 4 |
| Two-phase commit for a transfer | Distributed transaction | 4 |
| Customer-wide locking | Over-wide aggregate | 4 |
| Timeout + circuit breaker on a review step | Latency modelled as infrastructure | 5 |
| Card auth calling the ledger | Requirement-set union | 6 |
| Central `AuditService` | Generic logging as evidence | 7 |
| Event sourcing everywhere | Pattern as policy | 7 |
| Regulator field in a core schema | Upstream contamination | 7 |
| Feature flags as pricing | Untraceable business rules | 8 |
| Canonical customer master | Boundary-destroying entity | 9 |
| `common-domain` shared jar | Distributed monolith | 9 |
| Nullable columns for half the rows | Two concepts, one table | 10 |
| `if (market == ...)` in a core service | Jurisdiction leak | 11 |
| Global active-active ledger | Platform-wide consistency | 12 |
| Fortnightly coordinated release | Monolith cadence, distributed cost | 13 |
| Adding a cache to a chatty pair | Defending a wrong boundary | 14 |

---

# Appendix C — If you start on Monday

Ten things, in order. They take about a week, and they save far more time than that.

1. **List the business capabilities, not the entities.** Verbs, not nouns.
2. **Run the eight forces** from Act 0 against each one. Where two or more stack up, mark a candidate boundary.
3. **Rank the candidates by confidence.** Build services for the top two or three. Everything else is a module with an enforced seam.
4. **Identify your core subdomain** and staff it properly. Buy the generic ones, even when building them would be more fun.
5. **Write the context map on day one**, including external systems and their relationship types. Keep it in the repo, next to the code it describes.
6. **Decide, per context:** what must be reconstructable, and for how long?
7. **Make every cross-context command idempotent** from the first line of code. Retrofitting this is miserable.
8. **Publish events in a published language** that is not any context's internal model.
9. **Assign each context exactly one owning team.** If you can't, you have too many contexts for your headcount — reduce the contexts, not the standard.
10. **Schedule a boundary review.** Expect to merge something within the year, and treat that as the process working rather than failing.

---

*Everything here is design guidance, not legal or regulatory advice. Specific obligations — capital, residency, reporting, consumer credit — differ by jurisdiction and licence type, and must be confirmed with your compliance and legal functions before they drive an architecture decision.*
