# Recurring REST API Design Problems in Enterprises

This guide uses a style based on ASD-STE100 Simplified Technical English. For the technical terms, see [Technical terms](#technical-terms).

Each entry has four parts:

1. **Problem**: what goes wrong and why.
2. **Wrong**: an example of the incorrect API.
3. **Fixed**: an example of the correct API.
4. **Rule**: the instruction to follow.

Conventions in the examples:

- The examples show only the important lines.
- Request bodies and response bodies use `application/json`, unless the example shows a different `Content-Type`.
- The examples do not show the version prefix (`/v1`). For versioning, see entry 28.
- Bodies use `snake_case`. Path parameters use `snake_case` in braces, for example `{order_id}`.
- Collections use the envelope in entry 27. Money uses the object in entry 25.
- IDs are opaque and have a type prefix (entry 5). `ord_01HQ...` is a short form of a full ID such as `ord_01HQ8Z9K2M3N4P5Q6R7S8T9V0W`.
- Error bodies use `application/problem+json` (entry 6). In short `text` examples, `→ 409 { "code": "..." }` is a short form of a full problem details body with `type`, `title`, `status` and this `code`.

## Contents

- [A. Resource modeling and naming](#a-resource-modeling-and-naming)
  - [1. RPC verbs in URLs](#1-rpc-verbs-in-urls)
  - [2. Different conventions in different teams](#2-different-conventions-in-different-teams)
  - [3. Deep nesting](#3-deep-nesting)
  - [4. Boolean flags instead of a lifecycle](#4-boolean-flags-instead-of-a-lifecycle)
  - [5. Internal identifiers and internal models in responses](#5-internal-identifiers-and-internal-models-in-responses)
- [B. HTTP semantics and status codes](#b-http-semantics-and-status-codes)
  - [6. HTTP 200 for failures](#6-http-200-for-failures)
  - [7. Incorrect status codes for create, validation and authorization](#7-incorrect-status-codes-for-create-validation-and-authorization)
  - [8. PUT for partial updates, and null versus absent fields](#8-put-for-partial-updates-and-null-versus-absent-fields)
  - [9. Destructive DELETE on data that other records use](#9-destructive-delete-on-data-that-other-records-use)
- [C. Errors](#c-errors)
  - [10. Errors that only a person can read](#10-errors-that-only-a-person-can-read)
  - [11. Stack traces and internal data in errors](#11-stack-traces-and-internal-data-in-errors)
- [D. Collections: pagination, filters and search](#d-collections-pagination-filters-and-search)
  - [12. Collections without a limit](#12-collections-without-a-limit)
  - [13. Offset pagination on large data that changes](#13-offset-pagination-on-large-data-that-changes)
  - [14. Total counts on each page](#14-total-counts-on-each-page)
  - [15. Lists that need one more request for each item](#15-lists-that-need-one-more-request-for-each-item)
  - [16. Too many filter parameters](#16-too-many-filter-parameters)
  - [17. Complex search in GET](#17-complex-search-in-get)
- [E. Changes to data: idempotency, concurrency, bulk and async](#e-changes-to-data-idempotency-concurrency-bulk-and-async)
  - [18. Non-idempotent POST and automatic retries](#18-non-idempotent-post-and-automatic-retries)
  - [19. Lost updates without optimistic concurrency](#19-lost-updates-without-optimistic-concurrency)
  - [20. Bulk operations with one status for all items](#20-bulk-operations-with-one-status-for-all-items)
  - [21. Long operations in one synchronous request](#21-long-operations-in-one-synchronous-request)
  - [22. Clients that poll for changes](#22-clients-that-poll-for-changes)
  - [23. Files in JSON as base64](#23-files-in-json-as-base64)
- [F. Data types and payload contracts](#f-data-types-and-payload-contracts)
  - [24. Dates and times that are not clear](#24-dates-and-times-that-are-not-clear)
  - [25. Money as a floating-point number](#25-money-as-a-floating-point-number)
  - [26. Numeric enums and enums that change](#26-numeric-enums-and-enums-that-change)
  - [27. Different response envelopes](#27-different-response-envelopes)
- [G. Versions and evolution](#g-versions-and-evolution)
  - [28. Breaking changes without a versioning strategy](#28-breaking-changes-without-a-versioning-strategy)
  - [29. Breaking changes in default values](#29-breaking-changes-in-default-values)
- [H. Security and multi-tenancy](#h-security-and-multi-tenancy)
  - [30. Mass assignment](#30-mass-assignment)
  - [31. Tenant identity from the request](#31-tenant-identity-from-the-request)
  - [32. Personal data and secrets in URLs](#32-personal-data-and-secrets-in-urls)
  - [33. Representations with too much data](#33-representations-with-too-much-data)
- [I. Operations: caches, limits and observability](#i-operations-caches-limits-and-observability)
  - [34. No cache support](#34-no-cache-support)
  - [35. Rate limits that clients cannot identify](#35-rate-limits-that-clients-cannot-identify)
  - [36. No correlation between services](#36-no-correlation-between-services)
  - [37. Documentation that is separate from the code](#37-documentation-that-is-separate-from-the-code)
- [Quick checklist](#quick-checklist)
- [Technical terms](#technical-terms)

---

## A. Resource modeling and naming

### 1. RPC verbs in URLs

**Problem**
The URLs contain the names of internal methods. Each new use case adds a new URL. All operations use `POST`. Because of this, caches, gateways and clients cannot use the HTTP method to control caching, retries and authorization.

**Wrong**
```http
POST /api/getUserById
POST /api/updateUserEmail
POST /api/deactivateUser
POST /api/getUserListByDepartment
```

**Fixed**
```http
GET    /users/{user_id}
PATCH  /users/{user_id}
GET    /users?department_id={department_id}
POST   /users/{user_id}/deactivations     # a state change that is not CRUD gets a sub-resource
```

**Rule**
Use nouns in the path. Use the HTTP method for the operation. Use a sub-resource for an operation that is not CRUD.

---

### 2. Different conventions in different teams

**Problem**
Each team uses its own casing, plural rules and identifier format. A consumer that uses five internal APIs must write five different mappers. The consumer cannot predict the format of a new endpoint.

**Wrong**
```http
GET /User/{userID}
GET /order-items?OrderId=1
GET /api/v1/invoiceList?CustomerID=7
```
```json
{ "userID": 1, "order_total": 10, "InvoiceDate": "..." }
```

**Fixed**
```http
GET /users/{user_id}
GET /orders/{order_id}/items
GET /invoices?customer_id={customer_id}
```
```json
{
  "user_id": "usr_01HQ8Z9K2M3N4P5Q6R7S8T9V0W",
  "order_total": { "amount_minor": 1000, "currency": "EUR" },
  "invoice_date": "2026-03-31"
}
```

**Rule**
- Use plural nouns in kebab-case for collections.
- Use one casing for bodies in all APIs of the organization: `snake_case` or `camelCase`.
- Use a linter in CI to enforce these rules, for example Spectral.

---

### 3. Deep nesting

**Problem**
The URL copies the join path of the database. A resource can have more than one parent, or the parent can become optional. When this occurs, all the paths become incorrect.

**Wrong**
```http
GET /customers/{customer_id}/orders/{order_id}/items/{item_id}/discounts/{discount_id}
```

**Fixed**
```http
GET /orders/{order_id}/items/{item_id}      # the item has no identity without its order
GET /discounts/{discount_id}
GET /orders?customer_id={customer_id}        # the parent becomes a filter
```

**Rule**
Use a maximum of one nesting level. Nest a resource only if it has no identity without its parent.

---

### 4. Boolean flags instead of a lifecycle

**Problem**
The state of the resource is in many independent flags. Some combinations of flags are not possible, for example `is_active: true` and `is_deleted: true`. Each new state adds one more flag and one more database migration.

**Wrong**
```json
{ "is_active": true, "is_suspended": false, "is_deleted": false, "is_pending_review": true }
```

**Fixed**
```json
{
  "status": "PENDING_REVIEW",
  "activated_at": null,
  "suspended_at": null
}
```
```http
POST /accounts/{account_id}/suspensions      # one explicit transition, with audit and authorization
```

**Rule**
Use one `status` field with documented transitions. Use a timestamp field for each important transition. Make each transition an explicit operation.

---

### 5. Internal identifiers and internal models in responses

**Problem**
The response shows sequential primary keys and internal columns. An attacker can guess the IDs of other records. When the team changes the database, the API also changes, and the change breaks clients.

**Wrong**
```json
{ "id": 45211, "customer_row_id": 992, "internal_status_flag_3": "Y", "legacy_sap_ref": "..." }
```

**Fixed**
```json
{
  "id": "ord_01HQ8Z9K2M3N4P5Q6R7S8T9V0W",
  "customer": { "id": "cus_01HQ8Z9K2M3N4P5Q6R7S8T9V0X" },
  "status": "CONFIRMED"
}
```

**Rule**
- Use opaque public IDs, for example a type prefix and a ULID or UUID.
- Return a DTO. Do not return the database entity.
- Opaque IDs make it harder to guess IDs. They do not prevent IDOR. Do an authorization check on each object in each request.
- ULID and UUIDv7 contain the creation time. If the creation time is sensitive, use UUIDv4.

---

## B. HTTP semantics and status codes

### 6. HTTP 200 for failures

**Problem**
All responses use status `200`, and a `success` field shows the result. Gateways, retry policies, circuit breakers, monitoring and client SDKs use the status code. These tools see a healthy API when the API has failures.

**Wrong**
```http
HTTP/1.1 200 OK

{ "success": false, "errorMessage": "Insufficient funds" }
```

**Fixed**
```http
HTTP/1.1 409 Conflict
Content-Type: application/problem+json

{
  "type": "https://api.example.com/problems/insufficient-funds",
  "title": "Insufficient funds",
  "status": 409,
  "code": "PAYMENT_INSUFFICIENT_FUNDS",
  "balance": { "amount_minor": 1200, "currency": "EUR" },
  "required": { "amount_minor": 4500, "currency": "EUR" }
}
```

**Rule**
- Use a 4xx or 5xx status for each failure.
- Use the problem details format (RFC 9457) for error bodies.
- Select one status code for each error type, and document it. For example, `409` or `422` are both correct for a business-rule failure. Use the same code in all APIs.

---

### 7. Incorrect status codes for create, validation and authorization

**Problem**
Some APIs return `200` for a create operation and do not send `Location`. Some return `500` for validation errors. Some use `401` and `403` as if they have the same meaning. Clients cannot know if they must log in again or if they will never get access. Alerts on 5xx errors become noise.

**Wrong**
```text
POST /orders          → 200 OK                     { "id": 123 }
POST /orders          → 500 Internal Server Error  { "error": "quantity must be > 0" }
GET  /admin/reports   → 401 Unauthorized           (the token is valid, the role is missing)
```

**Fixed**
```text
POST /orders          → 201 Created
                        Location: /orders/ord_01HQ...
POST /orders          → 422 Unprocessable Content  (the JSON is correct, the values are not valid)
POST /orders          → 400 Bad Request            (the JSON is malformed)
GET  /admin/reports   → 401 Unauthorized           (the token is expired)
                        WWW-Authenticate: Bearer error="invalid_token"
GET  /admin/reports   → 403 Forbidden              (the client is authenticated but has no permission)
```

**Rule**
- Return `201` and `Location` when you create a resource.
- Return `400` for malformed syntax. Return `422` for values that are not valid.
- Return `401` with `WWW-Authenticate` for missing, expired or invalid credentials. The client can fix this: it gets a new token and sends the request again.
- Return `403` for missing permissions. A new token with the same identity does not help.

---

### 8. PUT for partial updates, and null versus absent fields

**Problem**
The documentation says that `PUT` replaces the full resource, but clients send partial bodies. Some services keep the fields that are not in the body. Other services delete them. Also, clients cannot tell the server to clear a field. Teams add special values for each endpoint, for example `""`, `"NULL"` or a `fields_to_clear` array.

**Wrong**
```http
PUT /users/usr_01HQ...

{ "email": "new@example.com" }       # are phone and address kept or deleted? This is not specified.
```
```json
{ "middle_name": "", "fields_to_clear": ["phone"] }
```

**Fixed**
```http
PATCH /users/usr_01HQ...
Content-Type: application/merge-patch+json

{ "email": "new@example.com", "middle_name": null }
# a field that is not in the body: no change
# a field with null: the server clears the field

PUT /users/usr_01HQ...               # only with the full representation
{ "email": "...", "phone": "...", "address": { ... } }
```

**Rule**
- Use `PATCH` with JSON Merge Patch (RFC 7396) for partial updates.
- Use `PUT` only with the full representation.
- JSON Merge Patch replaces a full array. To change one item in an array, use JSON Patch (RFC 6902) or a sub-resource for the items.
- In Java, Kotlin and C#, a usual DTO cannot show the difference between an absent field and `null`. Use a wrapper type, for example `JsonNullable` from jackson-databind-nullable. OpenAPI Generator supports this type.

---

### 9. Destructive DELETE on data that other records use

**Problem**
A hard delete of a customer that invoices or audit records use can break legal retention rules. A cascade can also delete the related data without a warning, or a foreign key error can return a `500`.

**Wrong**
```text
DELETE /customers/cus_01HQ...   → 204    (the server also deletes the orders and invoices)
```

**Fixed**
```text
POST   /customers/cus_01HQ.../archivals  → 201
GET    /customers/cus_01HQ...            → 200 { "status": "ARCHIVED", "archived_at": "..." }
DELETE /customers/cus_01HQ...            → 409 { "code": "CUSTOMER_HAS_INVOICES" }
```

**Rule**
- Use an archive transition for data that other records use.
- If the API has a real `DELETE`, document the response for a repeated request. `204` and `404` are both correct, because `DELETE` is idempotent for the server state, not for the status code. Tell clients that a `404` on a retry of a `DELETE` means that the resource is already deleted.
- An archive operation does not erase data. For a GDPR erasure request, the server must still delete or anonymize the personal data.

---

## C. Errors

### 10. Errors that only a person can read

**Problem**
The error has no stable code and does not identify the field. Clients must parse the English message. When the text changes or the API translates it, the clients stop working.

**Wrong**
```json
{ "error": "Invalid value in field 'iban' for customer 992" }
```

**Fixed**
```http
HTTP/1.1 422 Unprocessable Content
Content-Type: application/problem+json

{
  "type": "https://api.example.com/problems/validation-error",
  "title": "Validation failed",
  "status": 422,
  "code": "VALIDATION_ERROR",
  "trace_id": "4bf92f3577b34da6a3ce929d0e0e4736",
  "errors": [
    { "pointer": "/bank_account/iban", "code": "IBAN_CHECKSUM_INVALID", "detail": "..." }
  ]
}
```

**Rule**
- Put a stable `code` in each error. The `code` is part of the API contract.
- Identify each incorrect field with a JSON Pointer (RFC 6901).
- The message text is for persons. A change to the text must not break clients.

---

### 11. Stack traces and internal data in errors

**Problem**
5xx responses show class names, SQL, host names and internal URLs. This data helps an attacker to find the framework versions, the database schema and the internal network. Security scanners and penetration tests report it as information disclosure (CWE-209). Also, clients start to parse these details, and then you cannot change them.

**Wrong**
```json
{
  "exception": "org.hibernate.exception.ConstraintViolationException",
  "sql": "insert into ORDERS ...",
  "host": "prd-app-07.internal"
}
```

**Fixed**
```http
HTTP/1.1 500 Internal Server Error
Content-Type: application/problem+json

{
  "type": "https://api.example.com/problems/internal-error",
  "title": "Internal server error",
  "status": 500,
  "code": "INTERNAL_ERROR",
  "trace_id": "4bf92f3577b34da6a3ce929d0e0e4736"
}
```

**Rule**
Write the details to the logs. Return only the `trace_id`. Use the `trace_id` to find the log entries.

---

## D. Collections: pagination, filters and search

### 12. Collections without a limit

**Problem**
`GET /orders` returns all rows. In a test with 200 rows, the response is fast. In production, with 4 million rows, the request times out or the service runs out of memory. One client can then make the service unavailable for all clients.

**Wrong**
```text
GET /orders   → 200  [ ...all rows... ]
```

**Fixed**
```text
GET /orders?limit=100
→ 200
{
  "items": [ ... ],
  "next_cursor": "c2lnbmVkLW9wYXF1ZS1jdXJzb3I",
  "has_more": true,
  "limit": 100
}
```

**Rule**
- Set a default limit and a maximum limit, for example 50 and 500.
- If the client requests more than the maximum, use the maximum and return the applied `limit` in the response. Document this behavior.

---

### 13. Offset pagination on large data that changes

**Problem**
A query with `OFFSET 85000` becomes slower as the offset increases. When other clients add or delete rows between two requests, the client gets some rows two times and does not get other rows. Nightly exports then do not contain all records.

**Wrong**
```http
GET /transactions?page=850&size=100&sort=created_at
```

**Fixed**
```text
GET /transactions?limit=100&cursor=c2lnbmVkLW9wYXF1ZS1jdXJzb3I
→ { "items": [ ... ], "next_cursor": "...", "has_more": true }
```

**Rule**
- Use keyset (cursor) pagination on a sort key that is stable and unique. Use a composite key, for example `(created_at, id)`, because `created_at` alone is not unique.
- Make the cursor opaque. Sign it, so that clients cannot change it. If clients must not read its contents, also encrypt it.
- Bind the cursor to the filters and the sort order of the first request. If the client changes them, return `400`.
- Offset pagination is satisfactory for small tables, for example in admin screens where the user goes directly to page N.

---

### 14. Total counts on each page

**Problem**
Each page runs `COUNT(*)` on a filtered join to show "Page 3 of 812". The count must read all matching rows, so on a large table it is often slower than the page query itself. Most clients never show the value.

**Wrong**
```json
{ "items": [ ... ], "total_count": 4318221, "total_pages": 43183 }
```

**Fixed**
```text
GET /orders?limit=50&include_total_estimate=true
→ { "items": [ ... ], "next_cursor": "...", "has_more": true, "total_count_estimate": 4300000 }
```

**Rule**
Do not calculate totals by default. Give the client an option to request an estimate. Document that the value is approximate.

---

### 15. Lists that need one more request for each item

**Problem**
The list endpoint returns only IDs. To show one screen, the client sends 1 + N requests. On mobile networks with high latency, the screen is very slow. Teams then make a special endpoint for each screen.

**Wrong**
```text
GET /orders                → { "items": [ { "id": "ord_01HQ...", "customer_id": "cus_01HQ..." }, ... ] }
GET /customers/cus_01HQ... → (50 times, one time for each order)
```

**Fixed**
```text
GET /orders?expand=customer&fields=id,total,customer.id,customer.name
→ {
    "items": [
      { "id": "ord_01HQ...",
        "total": { "amount_minor": 4500, "currency": "EUR" },
        "customer": { "id": "cus_01HQ...", "name": "ACME" } }
    ],
    "next_cursor": null,
    "has_more": false
  }
```

**Rule**
- Keep a list of the relations that clients can expand. Set a maximum expansion depth.
- Do an authorization check on each expanded object.
- A Backend for Frontend (BFF) is also a correct solution when screens need very different data.

---

### 16. Too many filter parameters

**Problem**
Each new UI filter adds a new query parameter. After two years, the endpoint has 40 parameters. Some parameters have the same meaning. There is no standard format for ranges or sets.

**Wrong**
```http
GET /orders?createdAfter=...&createdBefore=...&minTotal=10&maxTotal=100&statusIn=NEW,PAID&excludeCancelled=true&onlyVip=1
```

**Fixed**
```http
GET /orders?status=NEW&status=PAID&created_at.gte=2026-01-01T00:00:00Z&total.amount_minor.lte=10000&sort=-created_at&limit=50
```

**Rule**
- Select one filter grammar. Use it on all collections. Document it one time, in one location.
- Make sure that your frameworks and gateways can parse the grammar. Bracket syntax, for example `filter[created_at][gte]`, needs extra code in many frameworks.
- Do not use a comma to separate values if values can contain commas. Repeat the parameter.
- For complex filters, use a standard filter language, for example Google AIP-160, OData `$filter` or RSQL.

---

### 17. Complex search in GET

**Problem**
The search criteria make the URL longer than the limit, and the server returns `414`. Also, names, e-mail addresses and IBANs go into access logs, proxies and the browser history. For more about this risk, see entry 32.

**Wrong**
```http
GET /customers?query=%7B%22email%22%3A%22jan.kowalski%40example.com%22...   # a 6 KB URL
```

**Fixed**
```http
POST /customers/search
Content-Type: application/json

{ "email": "jan.kowalski@example.com", "created_at": { "gte": "2026-01-01T00:00:00Z" }, "limit": 50 }

→ 200 { "items": [ ... ], "next_cursor": "...", "has_more": true }

POST /customers/search                # next page: send the same criteria and the cursor
{ "email": "jan.kowalski@example.com", "created_at": { "gte": "2026-01-01T00:00:00Z" }, "cursor": "..." }
```

**Rule**
- Keep simple filters without personal data on `GET`, because caches can store these responses.
- Send complex criteria and personal data in the body of a `POST` to a search endpoint.
- The IETF HTTP working group defines a new method, `QUERY` (draft-ietf-httpbis-safe-method-w-body). It is safe and idempotent, it has a body, and caches can store its responses. Before you use it, check its standards status and make sure that your gateways, proxies and frameworks support it.

---

## E. Changes to data: idempotency, concurrency, bulk and async

### 18. Non-idempotent POST and automatic retries

**Problem**
A gateway timeout can occur after the server writes the payment. The client does not know if the payment exists, so it sends the same request again. The server then makes a second payment. The same defect makes duplicate orders and sells the same ticket two times.

**Wrong**
```http
POST /payments

{ "amount": { "amount_minor": 4500, "currency": "EUR" } }   # a retry makes a second payment
```

**Fixed**
```http
POST /payments
Idempotency-Key: 8f14e45f-ea0c-4b3f-9d3a-1c2b3d4e5f60

{ "amount": { "amount_minor": 4500, "currency": "EUR" } }
```
```text
→ 201 Created                         (first request)
→ 201 Created, the same body          (a retry in the retention period; the server sends the first response again)
  Idempotent-Replayed: true           (optional, not a standard header)
→ 409 Conflict                        (a request with the same key is still in progress)
→ 422 { "code": "IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_PAYLOAD" }
→ 400 { "code": "IDEMPOTENCY_KEY_MISSING" }   (the endpoint requires the key)
```

**Rule**
- Require an `Idempotency-Key` on each `POST` whose side effect must not occur two times, for example a payment, an order or a booking.
- Keep each key with its first response for a documented period, for example 24 hours. Scope the key to the client, so that two clients cannot use the same key by accident.
- Keep a hash of the request body with the key. Use it to find a reuse of the key with a different body.
- For a retry, return the first status and the first body.
- The `Idempotency-Key` header comes from an IETF Internet-Draft (draft-ietf-httpapi-idempotency-key-header). Stripe and many other payment APIs use the same pattern, so the behavior is stable in practice.

---

### 19. Lost updates without optimistic concurrency

**Problem**
Two users open the same record. Both users save their changes. The second save replaces the first save without a warning. The support team cannot reproduce the problem. The audit log shows only the second change.

**Wrong**
```http
PATCH /orders/ord_01HQ...

{ "shipping_address": "..." }      # the last write wins
```

**Fixed**
```text
GET   /orders/ord_01HQ...      → 200, ETag: "v7"
PATCH /orders/ord_01HQ...
      If-Match: "v7"           → 200, ETag: "v8"
                               → 412 Precondition Failed    (another client changed the record)
PATCH /orders/ord_01HQ...      → 428 Precondition Required  (the If-Match header is missing)
```

**Rule**
- Return an `ETag` on each resource that clients can change.
- Require `If-Match` on each change.
- Use strong ETags, for example from a version column. `If-Match` uses strong comparison, so a weak ETag (`W/"..."`) never matches.
- On `412`, the client must get the current version, show or merge the changes, and send the change again.

---

### 20. Bulk operations with one status for all items

**Problem**
An import of 1,000 items returns one `200` or one `500`. The client cannot find the 3 rows that failed, so it sends all rows again. Without idempotency, this makes duplicates of the 997 rows that the server accepted.

**Wrong**
```text
POST /users/bulk   → 500 { "error": "import failed" }
```

**Fixed**
```http
POST /users/batches
Idempotency-Key: 3c9a7f2e-...

{ "items": [ { "client_ref": "1", "email": "..." }, ... ] }
```
```json
{
  "results": [
    { "client_ref": "1", "status": 201, "id": "usr_01HQ..." },
    { "client_ref": "2", "status": 422,
      "error": { "type": "...", "title": "Email already exists", "code": "EMAIL_ALREADY_EXISTS" } }
  ],
  "succeeded": 997,
  "failed": 3
}
```

**Rule**
- Return `200` with a result for each item, also when some items fail. The client must read each item result. `207 Multi-Status` comes from WebDAV (RFC 4918), defines an XML body, and gives the client no more information.
- Return `400` or `422` if the full batch is not valid.
- Let the client send a reference for each item. Make the full batch idempotent with a key.
- Set a maximum batch size. Return `413` or `422` for a larger batch.

---

### 21. Long operations in one synchronous request

**Problem**
Reports, migrations and exports keep the request open for many minutes. The load balancer closes the connection after 60 seconds. The client sends the request again, and three copies of the job run at the same time.

**Wrong**
```text
POST /reports/annual     → (4 minutes)  → 504 Gateway Timeout
```

**Fixed**
```http
POST /reports
Idempotency-Key: 5d1e...

{ "type": "ANNUAL", "year": 2026 }
```
```text
→ 202 Accepted
  Location: /reports/rep_01HQ8Z...
  Retry-After: 10

GET /reports/rep_01HQ8Z...
→ 200 { "status": "RUNNING", "progress": 0.42 }
→ 200 { "status": "SUCCEEDED", "result_url": "https://...", "result_url_expires_at": "..." }
→ 200 { "status": "FAILED", "error": { "type": "...", "title": "...", "code": "REPORT_SOURCE_UNAVAILABLE" } }
```

**Rule**
- Return `202` with `Location` and `Retry-After`. Give the job a status resource.
- Include a `FAILED` state with a problem object.
- If the result is a file, return a short-lived pre-signed URL (see entry 23).

---

### 22. Clients that poll for changes

**Problem**
Many internal consumers send `?updated_since=` every few seconds. Most responses are empty, but the database has a constant scan load. When teams increase the interval to decrease the load, consumers see changes minutes late. Also, the query can miss rows that have the same timestamp as the last row, or rows from a transaction that commits after the query.

**Wrong**
```http
GET /orders?updated_since=2026-08-07T10:00:00Z      # each client, every 5 seconds
```

**Fixed**
```text
# internal consumers: publish events to a message broker (for example Kafka)
topic: orders.status-changed    key: ord_01HQ...    value: { "event_id": "evt_01HQ...", ... }

# external partners: webhooks
POST /webhooks
{ "url": "https://partner.example.com/hooks/orders", "events": ["order.status_changed"] }

# catch-up after an outage
GET /events?since_event_id=evt_01HQ...&limit=500
```

**Rule**
- Use a message broker for internal consumers. Use webhooks for external partners.
- Deliver each event at least one time. Put an `event_id` in each event, so that consumers can remove duplicates.
- Sign each webhook with HMAC over the body and a timestamp. The receiver rejects old timestamps, to prevent replay attacks. For a format, see the Standard Webhooks specification (`webhook-id`, `webhook-timestamp` and `webhook-signature` headers).
- Retry failed webhook deliveries with exponential backoff.
- Give consumers a catch-up endpoint for outages.

---

### 23. Files in JSON as base64

**Problem**
Base64 makes a file 33% larger. A 40 MB scan becomes a JSON string of approximately 53 MB. Each gateway and service on the path usually keeps the full JSON document in memory to parse it. Request size limits and heap limits then cause failures.

**Wrong**
```http
POST /documents

{ "filename": "scan.pdf", "content": "JVBERi0xLjQKJ..." }
```

**Fixed**
```text
POST /documents                         # 1. create the metadata and get an upload URL
→ 201 { "id": "doc_01HQ...", "upload_url": "https://storage.example.com/...", "expires_at": "..." }

PUT  {upload_url}                       # 2. upload the binary file directly to storage
POST /documents/doc_01HQ.../commits     # 3. confirm the upload
```

**Rule**
- For large files, use a pre-signed upload URL. For small files, `multipart/form-data` is satisfactory.
- Limit the size and the content type in the pre-signed URL.
- Scan each file for malware before other systems use it.
- A pre-signed URL contains a token. This is a permitted exception to entry 32, because the URL is short-lived and gives access to one object only.

---

## F. Data types and payload contracts

### 24. Dates and times that are not clear

**Problem**
Timestamps use local time or a locale format without an offset. When daylight saving time stops, one local hour occurs two times. When it starts, one local hour does not exist. Reconciliation between systems then fails two times each year. Also, `12/03/2026` is 12 March in most of Europe and 3 December in the USA.

**Wrong**
```json
{ "created": "12/03/2026 14:22", "dueDate": "2026-03-31T00:00:00" }
```

**Fixed**
```json
{
  "created_at": "2026-03-12T14:22:05Z",
  "due_date": "2026-03-31",
  "billing_time_zone": "Europe/Warsaw"
}
```

**Rule**
- For an instant, use RFC 3339 in UTC (`created_at`). Accept any offset in requests.
- For a business date, use a date without a time zone (`due_date`).
- When local meaning is important, add the IANA time zone name (`billing_time_zone`).
- For a future local event, for example a meeting at 09:00 in Warsaw, keep the local time and the IANA zone. Do not convert it to UTC, because the time zone rules can change.

---

### 25. Money as a floating-point number

**Problem**
Floating-point numbers cause rounding errors, for example `0.1 + 0.2` is `0.30000000000000004`. These errors add up in sums, and each language and JSON library can round a value differently. Also, the amount has no currency. In a company with many currencies, a total of `19.99` has no meaning.

**Wrong**
```json
{ "total": 19.99, "tax": 4.5988 }
```

**Fixed**
```json
{
  "total": { "amount_minor": 1999, "currency": "EUR" },
  "tax":   { "amount_minor": 460,  "currency": "EUR" }
}
```

**Rule**
- Use an integer in minor units, always with an ISO 4217 currency code.
- The number of minor units depends on the currency. For example, JPY has 0 decimal places, EUR has 2, and KWD has 3. Use the ISO 4217 exponent.
- For values that need more precision, for example unit prices and exchange rates, use a decimal string.
- Document the rounding rule in the API specification. Do not send it with each amount.

---

### 26. Numeric enums and enums that change

**Problem**
The status is an integer, and only a wiki page gives its meaning. When the team adds a value, strict client deserializers fail. Because of this, teams add new meanings to old values.

**Wrong**
```json
{ "status": 3 }
```

**Fixed**
```json
{ "status": "PARTIALLY_SHIPPED" }
```

**Rule**
- Use string enums. Document each value. Only add values. Do not remove or rename values in the same major version.
- Tell clients in the specification that they must accept unknown values. Some organizations mark these enums with the `x-extensible-enum` vendor extension. Not all code generators support it.
- Configure client deserializers to map unknown values to `UNKNOWN`. For example, in Jackson, add an `UNKNOWN` constant with `@JsonEnumDefaultValue`, and enable `READ_UNKNOWN_ENUM_VALUES_USING_DEFAULT_VALUE` (`DeserializationFeature` in Jackson 2, `EnumFeature` in Jackson 3).
- A new value in a response enum can break old clients. A new value in a request enum does not break clients.

---

### 27. Different response envelopes

**Problem**
Some endpoints return an object without an envelope. Some put the data in `data`. Others put it in `result.payload`. Each consumer must write special code for each endpoint. A later change to one format breaks clients.

**Wrong**
```text
GET /users/1      → { "id": "..." }
GET /users        → { "data": { "list": [ ... ] } }
GET /orders       → { "result": { "payload": [ ... ], "ok": true } }
```

**Fixed**
```text
GET /users/usr_01HQ...  → { "id": "usr_01HQ...", ... }
GET /users              → { "items": [ ... ], "next_cursor": null, "has_more": false }
GET /orders             → { "items": [ ... ], "next_cursor": null, "has_more": false }
```

**Rule**
- Return a single resource without an envelope.
- Return each collection in this envelope:
  - `items`: the array of resources. Always present.
  - `next_cursor`: the cursor for the next page, or `null`. Always present.
  - `has_more`: `true` or `false`. Always present.
  - `limit`: the applied page size. Optional.
  - `applied_filters`: the applied filters, including defaults. Optional (see entry 29).
  - `total_count_estimate`: only when the client requests it (see entry 14).

---

## G. Versions and evolution

### 28. Breaking changes without a versioning strategy

**Problem**
A team renames a field or makes its type stricter, because "only two clients use it". In an enterprise, nobody knows all the consumers. The change causes a failure in the production system of a partner on the same night.

**Wrong**
```text
# GET /orders/ord_01HQ... on Monday
{ "customer_name": "ACME" }

# the same URL on Wednesday
{ "customer": { "name": "ACME" } }
```

**Fixed**
```text
# Step 1: an additive change in v1. The old field stays. The specification marks it as deprecated.
GET /v1/orders/ord_01HQ...
→ 200 { "customer_name": "ACME", "customer": { "name": "ACME" } }

# Step 2: v2 removes the old field. v1 announces the date when it stops.
GET /v1/orders/ord_01HQ...
→ 200
  Deprecation: @1793491200
  Sunset: Mon, 01 Feb 2027 00:00:00 GMT
  Link: <https://api.example.com/docs/migrations/orders-v2>; rel="deprecation"
  Link: <https://api.example.com/v2/orders/ord_01HQ...>; rel="successor-version"

GET /v2/orders/ord_01HQ...
→ 200 { "customer": { "name": "ACME" } }
```

**Rule**
- Put the major version in the path.
- In one major version, make only additive changes. A new required request field is a breaking change. Stricter validation is also a breaking change.
- Additive changes are safe only if clients ignore unknown fields and accept unknown enum values (entry 26). Write this in the specification, and configure client deserializers for it.
- To deprecate a field, set `deprecated: true` on it in the OpenAPI specification and announce it in the changelog.
- To deprecate an endpoint or a version, send `Deprecation` (RFC 9745) and `Sunset` (RFC 8594) on each response. `Deprecation` is a Unix timestamp with `@` before it. `Sunset` is an HTTP date. These headers apply to the resource, not to one field.
- Identify each client, for example with the client ID in the token. Count the calls of each client to the old field or endpoint. Remove it only when the count is zero or after the sunset date.

---

### 29. Breaking changes in default values

**Problem**
The behavior changes but the schema does not change. For example, the default page size changes from 1,000 to 50. Or a filter that was optional now has the default value "active only". The contract tests pass, but batch jobs process only a part of the data, and nobody sees an error.

**Wrong**
```text
GET /orders    # yesterday: all orders. today: only status=OPEN and limit 50. Not documented.
```

**Fixed**
```text
GET /orders
→ { "items": [ ... ], "next_cursor": "...", "has_more": true,
    "limit": 50, "applied_filters": { "status": null } }
```

**Rule**
- Document each default value. Default values are part of the contract.
- Return the applied default values in the response.
- Change a default value only in a new major version.

---

## H. Security and multi-tenancy

### 30. Mass assignment

**Problem**
The server binds the request body directly to the entity. Because of this, the client can write each field of the model, for example `role`, `credit_limit`, `tenant_id` or `verified`.

**Wrong**
```text
PATCH /users/usr_01HQ...
{ "display_name": "Jan", "role": "ADMIN", "credit_limit": { "amount_minor": 99999999, "currency": "EUR" } }
→ 200   # the server applies all fields
```

**Fixed**
```text
PATCH /users/usr_01HQ...
{ "display_name": "Jan", "role": "ADMIN" }
→ 403 { "code": "FIELD_NOT_WRITABLE", "errors": [ { "pointer": "/role", "code": "FIELD_NOT_WRITABLE" } ] }

POST /users/usr_01HQ.../role-changes   # a privileged operation with its own authorization and audit
{ "role": "ADMIN", "reason": "ticket INC-4711" }
```

**Rule**
- For each role, keep a list of the fields that the role can write. Do not bind the request to the entity.
- Reject a request that contains a field that the client cannot write. Do not ignore the field without an error.
- Make privileged changes separate operations.

---

### 31. Tenant identity from the request

**Problem**
Some endpoints get `tenant_id` from the path, some from a header and some from the body. The server trusts the value. When a user changes the value, the user gets the data of a different customer. This is broken object level authorization, the first risk in the OWASP API Security Top 10 (API1:2023), and in a multi-tenant system it exposes the data of all customers.

**Wrong**
```http
GET /tenants/{tenant_id}/invoices          # the client sends tenant_id, and the server does not check it
X-Tenant-ID: 42
```

**Fixed**
```http
GET /invoices
Authorization: Bearer <token with a tenant claim>
# the server gets the tenant from the token and adds it to each query
```

**Rule**
- Get the tenant from the token. Apply the tenant filter to each query, for example with row-level security in the database.
- For a resource of a different tenant, return `404`, not `403`. Do not show that the resource exists.
- If a user has access to more than one tenant, let the user select the active tenant. Validate the selection against the tenants in the token.

---

### 32. Personal data and secrets in URLs

**Problem**
E-mail addresses, national ID numbers and tokens in paths or query strings go into access logs, APM traces, browser history, `Referer` headers and CDN caches. These systems keep the data for months or years, and many people can read them. You cannot delete the data from all of them for a GDPR request. A token in a log lets each reader of the log call the API.

**Wrong**
```http
GET /users?email=jan.kowalski@example.com
GET /users/79051234567/documents?access_token=eyJhbGciOi...
```

**Fixed**
```http
POST /users/search
{ "email": "jan.kowalski@example.com" }

GET /users/usr_01HQ8Z.../documents
Authorization: Bearer eyJhbGciOi...
```

**Rule**
- Do not put personal data or tokens in the URL. Use opaque IDs in the path.
- Send personal search criteria in a `POST` body (see entry 17).
- Send tokens in the `Authorization` header. The only exception is a short-lived pre-signed URL (see entry 23).

---

### 33. Representations with too much data

**Problem**
Admin, partner and self-service clients all use the same `UserDto`. Because of this, salaries, internal notes and password hashes go to clients that only show a name. The UI hides these fields, but the data is in the response.

**Wrong**
```json
{
  "id": "usr_01HQ...",
  "name": "Jan",
  "salary": { "amount_minor": 1200000, "currency": "EUR" },
  "password_hash": "$2b$...",
  "internal_risk_score": 0.82
}
```

**Fixed**
```text
GET /users/usr_01HQ...           → { "id": "usr_01HQ...", "name": "Jan" }
GET /users/usr_01HQ...?view=hr   → { "id": "usr_01HQ...", "name": "Jan", "salary": { ... } }   (only with the HR scope)
GET /users/usr_01HQ...?view=hr   → 403 { "code": "INSUFFICIENT_SCOPE" }                      (without the HR scope)
```

**Rule**
- The server decides which fields to return, from the scopes and roles in the token. The client does not decide.
- If the client requests a view without the necessary scope, return `403`.
- Never put secrets, for example password hashes, in any DTO.

---

## I. Operations: caches, limits and observability

### 34. No cache support

**Problem**
The responses have no `ETag` and no `Cache-Control`. Because of this, each consumer gets reference data again on each call, for example countries and the product catalog. The server must serialize the same data again each time.

**Wrong**
```text
GET /catalog/products   → 200  (the full body each time, without cache headers)
```

**Fixed**
```text
GET /catalog/products
→ 200
  ETag: "cat-2026-08-07-a91"
  Cache-Control: public, max-age=300, stale-while-revalidate=60

GET /catalog/products
  If-None-Match: "cat-2026-08-07-a91"
→ 304 Not Modified
```

**Rule**
- Return an `ETag` and `Cache-Control` for reference data.
- Use `public` only if the response is the same for all callers. `public` lets shared caches and CDNs keep a response to an authenticated request.
- If the response changes with a request header, add `Vary`, for example `Vary: Accept-Language`.
- For data that is specific to one customer, for example customer price lists, use `private`. Only the client can then keep a copy.
- For responses with personal or sensitive data, use `Cache-Control: no-store`.

---

### 35. Rate limits that clients cannot identify

**Problem**
The rate limiter returns `503`, or the gateway returns an HTML error page. Clients think that the service has an outage and send the request again immediately. This increases the overload.

**Wrong**
```text
→ 503 Service Unavailable
  <html><body>Service temporarily unavailable</body></html>
```

**Fixed**
```http
HTTP/1.1 429 Too Many Requests
Retry-After: 12
RateLimit-Policy: "default";q=1000;w=60
RateLimit: "default";r=0;t=12
Content-Type: application/problem+json

{ "type": "https://api.example.com/problems/rate-limit", "title": "Too many requests",
  "status": 429, "code": "RATE_LIMIT_EXCEEDED" }
```

**Rule**
- Return `429` when one client is over its quota. Return `503` with `Retry-After` when the full service has too much load.
- Always send `Retry-After` and a problem details body. Never send HTML.
- Clients must wait before a retry. Use exponential backoff with jitter.
- The `RateLimit` and `RateLimit-Policy` fields come from an IETF Internet-Draft (draft-ietf-httpapi-ratelimit-headers). The syntax changed between draft versions. Check the current version before you use them. Many APIs use the older `X-RateLimit-Limit`, `X-RateLimit-Remaining` and `X-RateLimit-Reset` headers.

---

### 36. No correlation between services

**Problem**
One user request goes through six services. When the request fails, the support team has only a timestamp and a screenshot. Each team searches its own logs and cannot find the related entries.

**Wrong**
```text
POST /orders  → 500  { "error": "internal error" }        # there is no ID to find the logs
```

**Fixed**
```text
POST /orders
traceparent: 00-4bf92f3577b34da6a3ce929d0e0e4736-00f067aa0ba902b7-01

→ 500
  { "type": "...", "title": "Internal server error", "status": 500,
    "code": "INTERNAL_ERROR", "trace_id": "4bf92f3577b34da6a3ce929d0e0e4736" }
```

**Rule**
- Use W3C Trace Context (`traceparent`) in requests between services.
- Accept the header if it is present. Make a new one if it is not present. Send it to each downstream service.
- At the public edge, do not trust the `traceparent` of an external client. Start a new trace and link it to the client trace.
- Return the `trace_id` in each error body. `traceparent` is a request header only. If you need a response header, use `X-Request-Id`, or `traceresponse` from the W3C Trace Context Level 2 draft.

---

### 37. Documentation that is separate from the code

**Problem**
A team writes the API documentation manually on a wiki page. After some weeks, the page and the code are different. Consumers use the documentation, and their integration fails. Then both teams must do more work.

**Wrong**
> "See the API specification in Confluence → Integrations → v3 (last edited 14 months ago)."

**Fixed**
```http
GET /openapi.json          # the specification in the repository; CI tests the service against it
GET /docs                  # documentation from the same specification
```

**Rule**
- Keep one OpenAPI specification in the repository with the code. Write it before the code (design-first), or generate it from the code in each build. Do not keep a manual copy in a wiki.
- In CI, lint the specification for names, the error schema and pagination.
- In CI, compare the specification with the last released version, for example with oasdiff. Stop the build on a breaking change (see entry 28).
- In CI, test the running service against the specification. Use contract tests on the provider side and on the consumer side.

---

## Quick checklist

- [ ] Use nouns in paths. Use the HTTP method for the operation. Use a sub-resource for an operation that is not CRUD.
- [ ] Use one convention for names, casing and errors in the organization. Enforce it with a linter in CI.
- [ ] Use one `status` field with documented transitions, not boolean flags. Make each transition an explicit operation.
- [ ] Use the correct status codes: `201` with `Location`, `400` or `422`, `401` or `403`, `409`, `412`, `428`, `429`.
- [ ] Use `PATCH` with JSON Merge Patch for partial updates. Use `PUT` only with the full representation. Archive data that other records use. Do not hard-delete it.
- [ ] Return `application/problem+json` (RFC 9457) with a stable `code` for each error. Do not return stack traces or internal data. Write them to the logs.
- [ ] Limit each collection. Use cursor pagination and one filter grammar. Use one collection envelope.
- [ ] Require `Idempotency-Key` on each `POST` whose side effect must not occur two times, for example a payment, an order or a booking.
- [ ] Use `ETag` and `If-Match` where clients can change the same resource at the same time.
- [ ] For bulk operations, return a result for each item. For long operations, return `202` and a status resource. For change notifications, use events or webhooks.
- [ ] For large files, use a pre-signed upload URL. Do not send files as base64 in JSON.
- [ ] Use RFC 3339 UTC instants, money in minor units with a currency, and string enums.
- [ ] In one major version, make only additive changes. Tell clients to ignore unknown fields and accept unknown enum values. Send `Deprecation` and `Sunset` before you remove an endpoint or a version.
- [ ] Document default values and return the applied defaults. Change a default only in a new major version.
- [ ] Keep the OpenAPI specification in the repository. Lint it and check it for breaking changes in CI.
- [ ] Get the tenant and the permissions from the token. Use opaque IDs. Do not put personal data in URLs.
- [ ] Accept only the fields that the caller can write. Return only the fields that the caller can see.
- [ ] Send cache headers. Return `429` with `Retry-After`. Put the `trace_id` in each error.

---

## Technical terms

ASD-STE100 permits technical names and technical verbs that are specific to a field. This guide uses these technical terms with these meanings only:

| Term | Meaning in this guide |
|---|---|
| additive change | A change that only adds optional fields, endpoints or enum values |
| breaking change | A change to the API that causes failures in existing clients |
| bulk operation, batch | One request that contains many items |
| cache (noun and verb) | A copy of a response that a client, proxy or CDN keeps; to keep this copy |
| consumer, client | A system that sends requests to the API |
| contract | The documented behavior of the API that clients can use |
| cursor | An opaque value that identifies the position in a collection |
| deserialize, serialize | To convert JSON to an object; to convert an object to JSON |
| DTO | Data transfer object: the type that the API returns, not the database entity |
| endpoint | One combination of an HTTP method and a path |
| envelope | The JSON object that contains a collection and its pagination data |
| idempotent | A repeated request has the same effect on the server state as one request |
| IDOR | Insecure direct object reference: access to an object without an authorization check |
| paginate, pagination | To split a collection into pages |
| poll | To send the same request again and again to find changes |
| pre-signed URL | A short-lived URL that contains a signed token and gives access to one storage object |
| problem details | The standard JSON error format of RFC 9457 (`application/problem+json`) |
| tenant | One customer organization in a shared system |
| webhook | An HTTP request that the API sends to a URL of the consumer when an event occurs |
