# Python 3 Logging and Observability

Dec 24, 2026

Stdlib `logging` done right, structured logs (stdlib and structlog), correlation IDs, non-blocking handlers, then OpenTelemetry traces and metrics, Prometheus, Sentry and health checks. Goes deeper than Scripting Guide §12 and the `LOGLEVEL` pattern in Toolbox.

## Contents

- [1. The three signals](#1-the-three-signals)
- [2. Rules: libraries vs applications](#2-rules-libraries-vs-applications)
- [3. Logger API essentials](#3-logger-api-essentials)
- [4. Levels policy](#4-levels-policy)
- [5. `dictConfig`: the full application setup](#5-dictconfig-the-full-application-setup)
- [6. Structured JSON with the stdlib only](#6-structured-json-with-the-stdlib-only)
- [7. structlog](#7-structlog)
- [8. Request / correlation IDs with `contextvars`](#8-request--correlation-ids-with-contextvars)
- [9. Never log secrets: redaction filter](#9-never-log-secrets-redaction-filter)
- [10. Non-blocking logging: `QueueHandler` / `QueueListener`](#10-non-blocking-logging-queuehandler--queuelistener)
- [11. Files and rotation (only when you must write files)](#11-files-and-rotation-only-when-you-must-write-files)
- [12. uvicorn and gunicorn](#12-uvicorn-and-gunicorn)
- [13. OpenTelemetry setup (traces)](#13-opentelemetry-setup-traces)
- [14. Manual spans](#14-manual-spans)
- [15. Metrics](#15-metrics)
- [16. Auto-instrumentation](#16-auto-instrumentation)
- [17. Correlate logs with traces](#17-correlate-logs-with-traces)
- [18. Prometheus client (pull-based alternative)](#18-prometheus-client-pull-based-alternative)
- [19. Error tracking with Sentry](#19-error-tracking-with-sentry)
- [20. Health checks](#20-health-checks)
- [21. End to end: invoice-export worker](#21-end-to-end-invoice-export-worker)
- [22. Debugging the observability itself](#22-debugging-the-observability-itself)
- [23. Checklist](#23-checklist)

## 1. The three signals

| Signal | Answers | Tool | Cost |
|---|---|---|---|
| logs | what happened, in detail | `logging` (+ structlog) | per event, high volume |
| metrics | how much / how fast / how often | OpenTelemetry metrics, `prometheus_client` | per series, cheap, aggregated |
| traces | where did the time go across services | OpenTelemetry spans | per request, usually sampled |
| errors | what broke, grouped and deduplicated | Sentry | per unique issue |

Glue: one `trace_id` / `request_id` on every log line, span and error report.

## 2. Rules: libraries vs applications

| | Library | Application |
|---|---|---|
| logger | `logging.getLogger(__name__)` | same |
| handlers | only `NullHandler` on the top-level package | configured once, at the entry point |
| level / format | never set | set here |
| `basicConfig` / `dictConfig` | never | once, in `main()` |
| `print` | never | only for CLI output, not diagnostics |

```python
# mylib/__init__.py - the only handler a library may add
import logging

logging.getLogger(__name__).addHandler(logging.NullHandler())   # no "lastResort" stderr noise
```

Hierarchy: `app.billing.stripe` propagates to `app.billing`, `app`, then root. Configure the top of your tree once; never attach handlers to child loggers as well as the root (duplicate lines).

## 3. Logger API essentials

```python
import logging

logger = logging.getLogger(__name__)       # module-level; name = import path = hierarchy

def charge(order_id: int, amount_cents: int, token: str) -> None:
    # lazy %-style: formatting only happens if the record is emitted
    logger.info("charging order=%s amount=%d", order_id, amount_cents)

    # f-string = always formatted, defeats grouping in Sentry/Loki -> avoid in log calls
    # logger.info(f"charging order={order_id}")

    # expensive argument computation: guard it
    if logger.isEnabledFor(logging.DEBUG):
        logger.debug("payload=%s", build_debug_dump())

    try:
        gateway_charge(token, amount_cents)
    except TimeoutError:
        # inside `except` only: ERROR + traceback; same as exc_info=True
        logger.exception("gateway timeout order=%s", order_id)
        raise                              # log OR raise at one layer, not both everywhere
```

`extra` adds fields to the record (use for structured output, see §6):

```python
logger.info("order paid", extra={"order_id": 42, "amount_cents": 1999, "currency": "EUR"})
# extra keys must not collide with LogRecord attrs ("name", "message", "args", "module", ...)
# -> KeyError: "Attempt to overwrite 'name' in LogRecord"
```

`stacklevel` fixes the reported `module`/`lineno` in wrappers:

```python
def audit(action: str, **fields: object) -> None:
    # stacklevel=2: attribute the record to the caller of audit(), not to audit()
    logging.getLogger("app.audit").info("audit action=%s", action, extra=fields, stacklevel=2)
```

Other call forms:

```python
logger.error("failed", exc_info=exc)           # explicit exception instance
logger.warning("slow path", stack_info=True)   # current stack, no exception
level = logging.getLevelNamesMapping()["WARNING"]   # 3.11+: name -> int
logger.log(level, "dynamic level")                  # logger.log takes an int level
```

## 4. Levels policy

| Level | Use for | Prod default |
|---|---|---|
| `DEBUG` | internals, payload shapes, loop iterations | off |
| `INFO` | business events: job started/finished, order paid, config loaded | on |
| `WARNING` | recovered anomaly: retry, fallback, deprecated call, 4xx from a client | on |
| `ERROR` | operation failed, needs attention; request/job aborted | on, alerts |
| `CRITICAL` | process cannot continue (lost DB at startup, corrupt state) | on, pages |

- 4xx caused by callers is `INFO`/`WARNING`, not `ERROR`; error rate alerts then stay meaningful.
- One `ERROR` per failure, at the layer that handles it. Re-raised exceptions are logged once at the boundary.
- Third-party noise: `logging.getLogger("httpx").setLevel(logging.WARNING)`, `urllib3`, `botocore`, `sqlalchemy.engine` (INFO prints every SQL).

## 5. `dictConfig`: the full application setup

```python
# app/logging_setup.py
import atexit
import logging
import logging.config
import sys
from typing import Any

from app.logfilters import ContextFilter, RedactFilter     # defined in §8 and §9
from app.logjson import JsonFormatter                      # defined in §6
from app.logqueue import ExcQueueHandler                   # defined in §10

def configure_logging(*, level: str = "INFO", json_logs: bool = True) -> None:
    config: dict[str, Any] = {
        "version": 1,
        "disable_existing_loggers": False,          # keep uvicorn/library loggers alive
        "filters": {
            "context": {"()": ContextFilter},
            "redact": {"()": RedactFilter},
        },
        "formatters": {
            "console": {
                "format": "%(asctime)s %(levelname)-8s %(name)s [%(request_id)s] %(message)s",
                "datefmt": "%H:%M:%S",
            },
            "json": {"()": JsonFormatter},
        },
        "handlers": {
            "stdout": {                              # 12-factor: stdout, the platform collects it
                "class": "logging.StreamHandler",
                "stream": "ext://sys.stdout",
                "formatter": "json" if json_logs else "console",
            },
            "queue": {                               # 3.12+: QueueHandler + auto-created listener
                "class": ExcQueueHandler,                # QueueHandler subclass, keeps exc_info (§10)
                "handlers": ["stdout"],              # target handlers owned by the listener
                "respect_handler_level": True,
                "filters": ["context", "redact"],    # run in the caller's thread, before enqueue
            },
        },
        "loggers": {
            "app": {"level": level},                 # your code
            "httpx": {"level": "WARNING"},
            "urllib3": {"level": "WARNING"},
            "uvicorn.access": {"level": "INFO"},
        },
        "root": {"level": "WARNING", "handlers": ["queue"]},
    }
    logging.config.dictConfig(config)

    queue_handler = logging.getHandlerByName("queue")   # 3.12+
    assert queue_handler is not None
    listener = queue_handler.listener                   # type: ignore[attr-defined]
    listener.start()
    atexit.register(listener.stop)                      # flushes remaining records on exit
    logging.captureWarnings(True)                       # warnings.warn -> logger "py.warnings"
    sys.excepthook = _log_uncaught

def _log_uncaught(exc_type, exc, tb) -> None:
    if issubclass(exc_type, KeyboardInterrupt):
        sys.__excepthook__(exc_type, exc, tb)
        return
    logging.getLogger("app").critical("uncaught exception", exc_info=(exc_type, exc, tb))
```

Other config sources: `yaml.safe_load` of a `logging.yaml` -> `dictConfig`; `.ini` via `fileConfig` (legacy, no filters-by-class, no queue). Prefer the dict.

Manual equivalent of the `queue` handler (and the pre-3.12 way): §10.

## 6. Structured JSON with the stdlib only

```python
# app/logjson.py
import datetime as dt
import json
import logging

# attributes every LogRecord has; anything else came from `extra=` or a filter
_STD_ATTRS = frozenset(logging.LogRecord("", 0, "", 0, "", (), None).__dict__) | {"message", "asctime"}

class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        payload: dict[str, object] = {
            "ts": dt.datetime.fromtimestamp(record.created, dt.UTC).isoformat(timespec="milliseconds"),
            "level": record.levelname,
            "logger": record.name,
            "msg": record.getMessage(),
            "src": f"{record.module}:{record.lineno}",
        }
        if record.exc_info:
            payload["exc"] = self.formatException(record.exc_info)
        if record.stack_info:
            payload["stack"] = self.formatStack(record.stack_info)
        payload |= {k: v for k, v in record.__dict__.items() if k not in _STD_ATTRS}
        return json.dumps(payload, default=str, ensure_ascii=False)   # default=str: never crash on odd values
```

One line per event, no embedded newlines (tracebacks are JSON-escaped):

```json
{"ts": "2026-12-24T09:15:02.113+00:00", "level": "INFO", "logger": "app.billing", "msg": "order paid", "src": "billing:41", "request_id": "9f2c1a", "order_id": 42, "amount_cents": 1999}
```

## 7. structlog

`uv add structlog`. Processors are a pipeline `event_dict -> event_dict`; the last one renders.

```python
# app/slog.py
import logging
import sys

import structlog

def configure_structlog(*, level: int = logging.INFO, json_logs: bool = True) -> None:
    shared: list[structlog.typing.Processor] = [
        structlog.contextvars.merge_contextvars,            # request_id etc. bound via contextvars
        structlog.processors.add_log_level,
        structlog.processors.TimeStamper(fmt="iso", utc=True),
        structlog.processors.CallsiteParameterAdder(
            {structlog.processors.CallsiteParameter.MODULE, structlog.processors.CallsiteParameter.LINENO}
        ),
        structlog.processors.StackInfoRenderer(),
    ]
    renderer: structlog.typing.Processor = (
        structlog.processors.JSONRenderer()                 # prod: one JSON object per line
        if json_logs
        else structlog.dev.ConsoleRenderer(colors=sys.stdout.isatty())   # dev: pretty, with rich tracebacks if installed
    )
    if json_logs:
        shared.append(structlog.processors.dict_tracebacks)  # structured exception info
    structlog.configure(
        processors=[*shared, renderer],
        wrapper_class=structlog.make_filtering_bound_logger(level),   # cheap level filtering
        logger_factory=structlog.PrintLoggerFactory(),       # writes to stdout
        cache_logger_on_first_use=True,
    )
```

Usage: key/value events, bound context, contextvars:

```python
import structlog
from structlog.contextvars import bind_contextvars, clear_contextvars, bound_contextvars

log = structlog.get_logger()

async def handle(request) -> None:
    clear_contextvars()                                 # start of each request/job
    bind_contextvars(request_id=request.headers["x-request-id"], user_id=request.user.id)
    log.info("request.start", path=request.url.path)    # event name + fields, no format string

    order_log = log.bind(order_id=42)                   # immutable-style: returns a new logger
    order_log.info("order.paid", amount_cents=1999)

    with bound_contextvars(step="notify"):              # scoped binding
        log.warning("smtp.retry", attempt=2)

    try:
        await charge()
    except TimeoutError:
        log.exception("charge.failed")                  # exc_info is rendered by dict_tracebacks
        raise
```

Route stdlib loggers (uvicorn, SQLAlchemy, your libs) through the same pipeline with `ProcessorFormatter`:

```python
import logging
import structlog

def route_stdlib_through_structlog(shared: list[structlog.typing.Processor], renderer: structlog.typing.Processor) -> None:
    handler = logging.StreamHandler()
    handler.setFormatter(
        structlog.stdlib.ProcessorFormatter(
            foreign_pre_chain=shared,                          # applied to non-structlog records
            processors=[structlog.stdlib.ProcessorFormatter.remove_processors_meta, renderer],
        )
    )
    root = logging.getLogger()
    root.handlers[:] = [handler]
    root.setLevel(logging.INFO)

# and for structlog's own loggers to flow into stdlib handlers, configure with:
#   logger_factory=structlog.stdlib.LoggerFactory(),
#   processors=[*shared, structlog.stdlib.ProcessorFormatter.wrap_for_formatter]
```

| | stdlib JSON (§6) | structlog |
|---|---|---|
| dependencies | none | `structlog` |
| call style | `logger.info("msg %s", x, extra={...})` | `log.info("event", key=value)` |
| bound context | contextvars + Filter (§8) | `bind_contextvars`, `.bind()` |
| dev console | plain format | colored `ConsoleRenderer` |
| libraries | emit via stdlib | feed through `ProcessorFormatter` |

Rule of thumb: libraries use stdlib; apps may choose structlog. Mixing is fine via the bridge above.

## 8. Request / correlation IDs with `contextvars`

`ContextVar` values follow the asyncio task (each task copies the context at creation) and `asyncio.to_thread`, so concurrent requests never see each other's ID.

```python
# app/logfilters.py
import logging
import uuid
from contextvars import ContextVar, Token

request_id_var: ContextVar[str | None] = ContextVar("request_id", default=None)

def new_request_id() -> str:
    return uuid.uuid4().hex[:12]

class ContextFilter(logging.Filter):
    """Copy context into every record. Attach to HANDLERS (or the QueueHandler), not loggers:
    logger-level filters do not run for records propagated from child loggers."""

    def filter(self, record: logging.LogRecord) -> bool:
        record.request_id = request_id_var.get() or "-"
        return True
```

ASGI middleware (FastAPI/Starlette) that sets it and echoes it back:

```python
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response

class RequestIdMiddleware(BaseHTTPMiddleware):
    async def dispatch(self, request: Request, call_next) -> Response:
        rid = request.headers.get("x-request-id") or new_request_id()   # honor the edge proxy's ID
        token: Token[str | None] = request_id_var.set(rid)
        try:
            response = await call_next(request)
        finally:
            request_id_var.reset(token)
        response.headers["x-request-id"] = rid
        return response
```

Propagation gotchas:

```python
import asyncio

async def main() -> None:
    request_id_var.set("req-1")
    async with asyncio.TaskGroup() as tg:
        tg.create_task(work())                  # inherits req-1 (context copied at create_task)
    await asyncio.to_thread(blocking)           # context copied into the worker thread
    loop = asyncio.get_running_loop()
    await loop.run_in_executor(None, blocking)  # NOT copied -> request_id is "-"
    import contextvars
    await loop.run_in_executor(None, contextvars.copy_context().run, blocking)   # explicit copy
```

Plain `threading.Thread` and `ThreadPoolExecutor.submit` also start with an empty context; wrap with `contextvars.copy_context().run`.

Outgoing calls: forward the ID so downstream logs correlate:

```python
import httpx

async def call_inventory(client: httpx.AsyncClient, sku: str) -> dict:
    r = await client.get(f"/stock/{sku}", headers={"x-request-id": request_id_var.get() or ""})
    r.raise_for_status()
    return r.json()
```

With OpenTelemetry active, the W3C `traceparent` header (§17) replaces this: use `trace_id` as the correlation key.

## 9. Never log secrets: redaction filter

```python
# app/logfilters.py (continued)
import re

_SENSITIVE_KEYS = frozenset({"password", "passwd", "token", "access_token", "authorization", "api_key", "secret", "cookie"})
_PATTERNS: tuple[re.Pattern[str], ...] = (
    re.compile(r"(?i)\b(password|passwd|token|api[_-]?key|secret)\b(\s*[=:]\s*)([^\s,;&\"']+)"),
    re.compile(r"(?i)\b(bearer|basic)\s+[A-Za-z0-9._~+/=-]{8,}"),
    re.compile(r"\b\d{13,19}\b"),                                    # card-like numbers
)

def redact_text(text: str) -> str:
    text = _PATTERNS[0].sub(r"\1\2[REDACTED]", text)
    text = _PATTERNS[1].sub(r"\1 [REDACTED]", text)
    return _PATTERNS[2].sub("[REDACTED-PAN]", text)

class RedactFilter(logging.Filter):
    def filter(self, record: logging.LogRecord) -> bool:
        record.msg = redact_text(record.getMessage())   # merge args first, then scrub
        record.args = None
        for key in _SENSITIVE_KEYS & record.__dict__.keys():   # `extra=` fields by key name
            setattr(record, key, "[REDACTED]")
        return True
```

Verified behavior:

```python
logger.info("login password=%s from %s", "hunter2", "10.0.0.5")
# -> login password=[REDACTED] from 10.0.0.5
logger.info("calling api", extra={"token": "abc"})
# -> "token": "[REDACTED]"
```

Regex scrubbing is a safety net, not the design. Primary defenses: do not pass secrets to log calls, give secret types a safe repr, and never log whole request/response bodies or headers.

```python
from dataclasses import dataclass, field

@dataclass(slots=True)
class Credentials:
    user: str
    password: str = field(repr=False)           # repr(creds) -> Credentials(user='alice')
```

Also scrub exception text: tracebacks can contain URLs with `?token=...` or `user:pass@host`. Apply `redact_text` to `exc_text` in the formatter if your exceptions embed URLs.

## 10. Non-blocking logging: `QueueHandler` / `QueueListener`

A slow handler (network, disk, a pipe to a stalled collector) blocks the caller, including an event loop. Producers enqueue; one listener thread does the I/O.

Stock `QueueHandler.prepare` flattens `exc_info` into `record.msg` (the traceback ends up inside `msg`, and a JSON formatter never sees `exc_info`). In-process queues don't need that, so keep `exc_info`:

```python
# app/logqueue.py
import copy
import logging
import logging.handlers

class ExcQueueHandler(logging.handlers.QueueHandler):
    def prepare(self, record: logging.LogRecord) -> logging.LogRecord:
        record = copy.copy(record)                # never mutate the caller's record
        record.msg = record.getMessage()          # merge args now: later mutation can't change the text
        record.args = None
        return record                             # exc_info kept; not picklable -> in-process queues only
```

```python
import atexit
import logging
import logging.handlers
import queue
import sys

from app.logfilters import ContextFilter, RedactFilter
from app.logjson import JsonFormatter
from app.logqueue import ExcQueueHandler

def setup_queue_logging() -> None:
    q: queue.Queue[logging.LogRecord] = queue.Queue(maxsize=10_000)   # bounded: memory cap
    stdout = logging.StreamHandler(sys.stdout)
    stdout.setFormatter(JsonFormatter())

    qh = ExcQueueHandler(q)
    qh.addFilter(ContextFilter())                 # MUST run on the producer side (listener thread has no context)
    qh.addFilter(RedactFilter())
    logging.getLogger().addHandler(qh)

    listener = logging.handlers.QueueListener(q, stdout, respect_handler_level=True)
    listener.start()
    atexit.register(listener.stop)                # drains the queue
```

- Full bounded queue: `QueueHandler.enqueue` uses `put_nowait`, raises `queue.Full`, which goes to `Handler.handleError` (prints to stderr, record dropped). Choose drop-over-block deliberately; for lossless use an unbounded `SimpleQueue`.
- `dictConfig` equivalent is §5 (3.12+). Bound the queue there with a handler key `"queue": {"()": "queue.Queue", "maxsize": 10000}`.
- For async apps, this is the simplest way to keep log I/O off the loop. Stdout to a pipe can block when the reader is slow.
- Multiprocessing: pass a `multiprocessing.Queue` and attach the stock `QueueHandler` in each child (records must pickle); one listener in the parent.

## 11. Files and rotation (only when you must write files)

Containers and systemd: log to stdout and let the platform ship and rotate (12-factor). Use files only on bare VMs or desktop tools.

```python
import logging
from logging.handlers import RotatingFileHandler, TimedRotatingFileHandler
from pathlib import Path

log_dir = Path("/var/log/myapp")
log_dir.mkdir(parents=True, exist_ok=True)

# by size: app.log, app.log.1 ... app.log.5
by_size = RotatingFileHandler(log_dir / "app.log", maxBytes=20 * 1024 * 1024, backupCount=5, encoding="utf-8")

# by time: rotate at midnight UTC, keep 14 days, gzip via namer/rotator if needed
by_time = TimedRotatingFileHandler(log_dir / "app.log", when="midnight", utc=True, backupCount=14, encoding="utf-8")
```

- Rotation handlers are not safe across multiple processes writing the same file. One writer (QueueListener in one process), or `WatchedFileHandler` + external `logrotate`.
- Never rotate from `dictConfig` with relative paths; resolve against a configured dir.

Warnings:

```python
import logging
import warnings

logging.captureWarnings(True)                  # `warnings.warn` -> logger "py.warnings" (WARNING)
warnings.simplefilter("default", DeprecationWarning)   # show deprecations from your code in CI/dev
```

## 12. uvicorn and gunicorn

| Server | Loggers | Notes |
|---|---|---|
| uvicorn | `uvicorn`, `uvicorn.error`, `uvicorn.access` | access record args: `(client_addr, method, path, http_version, status_code)` |
| gunicorn | `gunicorn.error`, `gunicorn.access` | access log off by default; `--access-logfile -` for stdout |

```bash
uvicorn app.main:app --no-access-log                  # use your own request-log middleware instead
uvicorn app.main:app --log-config logging.json        # uvicorn applies the dictConfig (json/yaml/ini)
uvicorn app.main:app --log-level warning
```

```python
import uvicorn

# app owns logging: tell uvicorn not to configure anything
configure_logging(level="INFO", json_logs=True)
uvicorn.run("app.main:app", host="0.0.0.0", port=8000, log_config=None)
# uvicorn* loggers have no handlers and propagate to root -> same JSON pipeline
```

```python
# gunicorn.conf.py (gunicorn -k uvicorn_worker.UvicornWorker app.main:app)
accesslog = "-"            # stdout
errorlog = "-"
loglevel = "info"
logconfig_dict = {...}     # full dictConfig dict applied by gunicorn; same shape as §5
```

Pre-fork servers: initialize anything with threads (queue listener, OTel exporters, Sentry transport) after the fork, in `post_fork(server, worker)`, not at import in the master.

## 13. OpenTelemetry setup (traces)

```bash
uv add opentelemetry-api opentelemetry-sdk opentelemetry-exporter-otlp-proto-grpc
# HTTP variant: opentelemetry-exporter-otlp-proto-http
```

```python
# app/telemetry.py
from opentelemetry import trace
from opentelemetry.exporter.otlp.proto.grpc.trace_exporter import OTLPSpanExporter
from opentelemetry.sdk.resources import Resource
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor
from opentelemetry.sdk.trace.sampling import ParentBased, TraceIdRatioBased

def setup_tracing(service: str, version: str, env: str, sample_ratio: float = 0.1) -> TracerProvider:
    resource = Resource.create({
        "service.name": service,
        "service.version": version,
        "deployment.environment.name": env,
    })
    provider = TracerProvider(
        resource=resource,
        sampler=ParentBased(TraceIdRatioBased(sample_ratio)),   # follow the caller's decision, else sample 10%
    )
    # endpoint defaults to http://localhost:4317 or OTEL_EXPORTER_OTLP_ENDPOINT
    provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter()))   # async batching, never SimpleSpanProcessor in prod
    trace.set_tracer_provider(provider)                                    # once per process
    return provider                                                        # call provider.shutdown() on exit to flush
```

Config can come entirely from the environment (also used by auto-instrumentation):

```bash
OTEL_SERVICE_NAME=orders-api
OTEL_RESOURCE_ATTRIBUTES=service.version=1.4.2,deployment.environment.name=prod
OTEL_EXPORTER_OTLP_ENDPOINT=http://otel-collector:4317
OTEL_EXPORTER_OTLP_PROTOCOL=grpc                  # or http/protobuf (port 4318)
OTEL_TRACES_SAMPLER=parentbased_traceidratio
OTEL_TRACES_SAMPLER_ARG=0.1
```

Architecture: app -> OTLP -> OpenTelemetry Collector -> backend (Tempo/Jaeger/Honeycomb/Datadog). Export to a local Collector, not straight to the vendor: retries, sampling, redaction and routing live there.

## 14. Manual spans

```python
from opentelemetry import trace
from opentelemetry.trace import SpanKind, Status, StatusCode

tracer = trace.get_tracer(__name__)             # named after the instrumenting module

async def charge_card(order_id: int, amount_cents: int, currency: str) -> str:
    with tracer.start_as_current_span(
        "payments.charge",
        kind=SpanKind.CLIENT,
        attributes={"order.id": order_id, "payment.amount_cents": amount_cents, "payment.currency": currency},
    ) as span:
        span.add_event("gateway.request", {"attempt": 1})
        try:
            charge_id = await gateway.charge(order_id, amount_cents, currency)
        except gateway.CardDeclined as exc:
            # handled (not re-raised): record by hand
            span.record_exception(exc)
            span.set_status(Status(StatusCode.ERROR, "card declined"))
            span.set_attribute("payment.declined", True)
            raise PaymentFailed(order_id) from exc
        span.set_attribute("payment.charge_id", charge_id)
        return charge_id
```

- `start_as_current_span` defaults `record_exception=True` and `set_status_on_exception=True`: an exception that escapes the `with` block is recorded and the span is marked ERROR automatically. Call `record_exception` / `set_status` yourself only when you catch the error.
- Do not put PII, unbounded values (full SQL with literals, URLs with IDs) in span *names*; use low-cardinality names and put detail in attributes.
- Decorator form for whole functions:

```python
@tracer.start_as_current_span("orders.recalculate")
def recalculate(order_id: int) -> None: ...
```

Context propagation over HTTP (W3C `traceparent` header). Instrumented clients/servers do this for you; manual form for queues or custom transports:

```python
from opentelemetry import trace
from opentelemetry.propagate import extract, inject
from opentelemetry.trace import SpanKind

tracer = trace.get_tracer(__name__)

# producer: copy the current context into a carrier (HTTP headers, message attributes)
def publish(queue_client, body: bytes) -> None:
    with tracer.start_as_current_span("jobs.publish", kind=SpanKind.PRODUCER):
        carrier: dict[str, str] = {}
        inject(carrier)                              # adds "traceparent" (and "baggage" if set)
        queue_client.send(body, attributes=carrier)

# consumer: continue the trace
def consume(message) -> None:
    ctx = extract(message.attributes)                # Context built from the carrier
    with tracer.start_as_current_span("jobs.process", context=ctx, kind=SpanKind.CONSUMER) as span:
        span.set_attribute("messaging.message.id", message.id)
        handle(message.body)
```

Inside asyncio, the current span follows the task through `contextvars`, same as `request_id` in §8.

## 15. Metrics

```python
# app/telemetry.py (continued)
from opentelemetry import metrics
from opentelemetry.exporter.otlp.proto.grpc.metric_exporter import OTLPMetricExporter
from opentelemetry.sdk.metrics import MeterProvider
from opentelemetry.sdk.metrics.export import PeriodicExportingMetricReader
from opentelemetry.sdk.metrics.view import ExplicitBucketHistogramAggregation, View

def setup_metrics(resource: Resource) -> MeterProvider:
    reader = PeriodicExportingMetricReader(OTLPMetricExporter(), export_interval_millis=15_000)
    provider = MeterProvider(
        resource=resource,
        metric_readers=[reader],
        views=[                                      # custom buckets for latency-shaped histograms
            View(
                instrument_name="http.server.request.duration",
                aggregation=ExplicitBucketHistogramAggregation([0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10]),
            )
        ],
    )
    metrics.set_meter_provider(provider)
    return provider
```

Instruments:

```python
import time
from collections.abc import Iterable

from opentelemetry import metrics
from opentelemetry.metrics import CallbackOptions, Observation

meter = metrics.get_meter(__name__)

orders = meter.create_counter("orders.processed", unit="{order}", description="Orders processed")
latency = meter.create_histogram("order.duration", unit="s", description="Order processing time")
in_flight = meter.create_up_down_counter("orders.in_flight", unit="{order}")

def queue_depth(options: CallbackOptions) -> Iterable[Observation]:      # sampled on each export
    yield Observation(redis_queue_length(), {"queue": "orders"})

meter.create_observable_gauge("queue.depth", callbacks=[queue_depth], unit="{message}")

def process(order: Order) -> None:
    in_flight.add(1)
    start = time.perf_counter()
    status = "ok"
    try:
        run(order)
    except Exception:
        status = "error"
        raise
    finally:
        in_flight.add(-1)
        orders.add(1, {"status": status, "channel": order.channel})
        latency.record(time.perf_counter() - start, {"channel": order.channel})
```

| Instrument | Semantics | Example |
|---|---|---|
| Counter | only goes up | requests, bytes sent, errors |
| UpDownCounter | goes up and down (additive) | in-flight jobs, open connections |
| Histogram | distribution -> percentiles | latency, payload size |
| ObservableGauge | sampled value via callback | queue depth, cache size, temperature |

Attribute cardinality: every distinct attribute combination is a time series. `status`, `route template`, `channel` are fine; `user_id`, `order_id`, raw URL path are not (put those in logs and spans).

## 16. Auto-instrumentation

Zero-code route:

```bash
uv add opentelemetry-distro opentelemetry-exporter-otlp
uv run opentelemetry-bootstrap -a install              # installs instrumentation packages for libs found in the env

OTEL_SERVICE_NAME=orders-api \
OTEL_EXPORTER_OTLP_ENDPOINT=http://otel-collector:4317 \
OTEL_PYTHON_LOG_CORRELATION=true \
uv run opentelemetry-instrument uvicorn app.main:app --host 0.0.0.0
```

Explicit route (you control order and options; prefer in prod):

```bash
uv add opentelemetry-instrumentation-fastapi opentelemetry-instrumentation-httpx \
       opentelemetry-instrumentation-sqlalchemy opentelemetry-instrumentation-logging
```

```python
# app/main.py
from fastapi import FastAPI
from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor
from opentelemetry.instrumentation.httpx import HTTPXClientInstrumentor
from opentelemetry.instrumentation.logging import LoggingInstrumentor
from opentelemetry.instrumentation.sqlalchemy import SQLAlchemyInstrumentor

from app.db import engine                       # sync Engine; for AsyncEngine pass engine.sync_engine
from app.telemetry import setup_tracing

setup_tracing("orders-api", "1.4.2", "prod")
app = FastAPI()

FastAPIInstrumentor.instrument_app(app, excluded_urls="healthz,readyz,metrics")   # skip probe noise
HTTPXClientInstrumentor().instrument()          # client spans + traceparent injection on every httpx call
SQLAlchemyInstrumentor().instrument(engine=engine)
LoggingInstrumentor().instrument()              # adds otelTraceID/otelSpanID/otelServiceName to records
```

| Package | Spans for |
|---|---|
| `opentelemetry-instrumentation-fastapi` / `-asgi` | server span per request, route as name |
| `opentelemetry-instrumentation-httpx` / `-requests` | client span per outbound call |
| `opentelemetry-instrumentation-sqlalchemy` | one span per statement |
| `opentelemetry-instrumentation-psycopg` / `-redis` / `-celery` | drivers, cache, tasks |
| `opentelemetry-instrumentation-logging` | trace IDs on log records |

Pre-fork note: create providers per worker process (gunicorn `post_fork`), otherwise the exporter threads die in the child.

## 17. Correlate logs with traces

Stdlib filter, no dependency on `LoggingInstrumentor`:

```python
import logging

from opentelemetry import trace

class TraceFilter(logging.Filter):
    def filter(self, record: logging.LogRecord) -> bool:
        ctx = trace.get_current_span().get_span_context()
        if ctx.is_valid:                                  # False when there is no active span
            record.trace_id = format(ctx.trace_id, "032x")   # 32 hex chars, matches the backend UI
            record.span_id = format(ctx.span_id, "016x")
        return True
```

Add `"trace": {"()": TraceFilter}` to the `filters` in §5 and to the queue handler's filter list (producer side). `JsonFormatter` then emits `trace_id` and `span_id` automatically as extras; the backend (Grafana Loki -> Tempo, Datadog, Honeycomb) links the log line to its trace.

structlog processor:

```python
from opentelemetry import trace

def add_trace_ids(logger: object, method: str, event_dict: dict) -> dict:
    ctx = trace.get_current_span().get_span_context()
    if ctx.is_valid:
        event_dict["trace_id"] = format(ctx.trace_id, "032x")
        event_dict["span_id"] = format(ctx.span_id, "016x")
    return event_dict
# put it right after merge_contextvars in `shared` (§7)
```

Return the `trace_id` to clients on errors (`x-trace-id` header or in the problem-details body) so a support ticket maps to one trace.

## 18. Prometheus client (pull-based alternative)

```python
# uv add prometheus-client
import time

from prometheus_client import CONTENT_TYPE_LATEST, Counter, Gauge, Histogram, generate_latest
from fastapi import FastAPI, Request, Response

HTTP_REQUESTS = Counter("http_requests_total", "HTTP requests", ["method", "route", "status"])
HTTP_LATENCY = Histogram(
    "http_request_duration_seconds", "HTTP latency", ["method", "route"],
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10),
)
IN_FLIGHT = Gauge("http_requests_in_flight", "In-flight requests")

app = FastAPI()

@app.middleware("http")
async def metrics_mw(request: Request, call_next) -> Response:
    start = time.perf_counter()
    with IN_FLIGHT.track_inprogress():
        response = await call_next(request)
    route = request.scope.get("route")
    path = route.path if route else "unmatched"          # template "/orders/{id}", never the raw path
    HTTP_LATENCY.labels(request.method, path).observe(time.perf_counter() - start)
    HTTP_REQUESTS.labels(request.method, path, str(response.status_code)).inc()
    return response

@app.get("/metrics", include_in_schema=False)
def metrics_endpoint() -> Response:
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)
```

- Workers without HTTP: `from prometheus_client import start_http_server; start_http_server(9100)`.
- Timing helpers: `with HTTP_LATENCY.labels(...).time():` or `@HTTP_LATENCY.labels(...).time()`.
- Multi-process (gunicorn): set `PROMETHEUS_MULTIPROC_DIR`, use `multiprocess.MultiProcessCollector` in `/metrics`, clean the dir on start.
- Counters end in `_total`, durations in `_seconds`; use base units.
- OTel can export to Prometheus via the Collector (`prometheus` exporter / remote write), so choose one instrumentation API per service, not both.

Useful PromQL:

```promql
sum by (route) (rate(http_requests_total{status=~"5.."}[5m])) / sum by (route) (rate(http_requests_total[5m]))
histogram_quantile(0.95, sum by (le, route) (rate(http_request_duration_seconds_bucket[5m])))
```

## 19. Error tracking with Sentry

```python
# uv add "sentry-sdk[fastapi]"
import logging
import os
import re
from typing import Any

import sentry_sdk
from sentry_sdk.integrations.logging import LoggingIntegration

_SECRET = re.compile(r"(?i)(token|password|api[_-]?key|secret)=[^&\s]+")

def scrub(event: dict[str, Any], hint: dict[str, Any]) -> dict[str, Any] | None:
    request = event.get("request", {})
    request.pop("cookies", None)
    headers = request.get("headers", {})
    for name in ("authorization", "cookie", "x-api-key"):
        headers.pop(name, None)
    if url := request.get("url"):
        request["url"] = _SECRET.sub(r"\1=[REDACTED]", url)
    if "exc_info" in hint and isinstance(hint["exc_info"][1], ConnectionResetError):
        return None                                        # drop noise entirely
    return event

def setup_sentry(release: str) -> None:
    sentry_sdk.init(
        dsn=os.environ["SENTRY_DSN"],
        environment=os.environ.get("APP_ENV", "dev"),
        release=release,                                   # e.g. git sha, enables suspect commits / regressions
        send_default_pii=False,                            # no IPs, cookies, user data by default
        traces_sample_rate=0.05,                           # 5% of transactions get performance data
        before_send=scrub,                                 # last chance to scrub or drop error events
        integrations=[
            LoggingIntegration(
                level=logging.INFO,                        # INFO+ become breadcrumbs
                event_level=logging.ERROR,                 # ERROR+ become Sentry events
            )
        ],
    )
```

Enrich and report:

```python
sentry_sdk.set_tag("tenant", "acme")                   # indexed, searchable
sentry_sdk.set_user({"id": "u_123"})                   # ID only, no email/IP
sentry_sdk.set_context("order", {"id": 42, "items": 3})

try:
    sync_inventory()
except Exception as exc:
    sentry_sdk.capture_exception(exc)                  # only when you swallow it; `logger.exception` already reports via LoggingIntegration
```

- Level `ERROR` logs already create events through the logging integration; do not also call `capture_exception` for the same error (duplicate issues).
- Dynamic sampling: pass `traces_sampler=fn(sampling_context) -> float` instead of `traces_sample_rate` (e.g. 0 for probe routes); `before_send_transaction` scrubs transactions like `before_send` does errors.
- Sentry vs OTel: Sentry groups and alerts on errors; OTel gives the full trace. Use both; link them with the same `release`, `environment` and a shared `trace_id` tag if you export both.

## 20. Health checks

| Probe | Question | Checks | Failure means |
|---|---|---|---|
| liveness `/healthz` | is the process alive and not wedged? | nothing external | restart the container |
| readiness `/readyz` | can it serve traffic now? | DB, cache, required downstreams, with short timeouts | remove from load balancer, do not restart |
| startup | has initialization finished? | migrations, warmup | delay the other probes |

Never put dependency checks in liveness: a DB blip would restart every pod.

```python
import asyncio

from fastapi import FastAPI, Response, status
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncEngine

def add_health_routes(app: FastAPI, engine: AsyncEngine, redis) -> None:
    @app.get("/healthz", include_in_schema=False)
    async def liveness() -> dict[str, str]:
        return {"status": "ok"}

    @app.get("/readyz", include_in_schema=False)
    async def readiness(response: Response) -> dict[str, str]:
        async def db() -> None:
            async with engine.connect() as conn:
                await conn.execute(text("SELECT 1"))

        async def bounded(coro) -> None:
            async with asyncio.timeout(2):                   # a hung dependency must not hang the probe
                await coro

        checks = {"db": db(), "redis": redis.ping()}
        results = await asyncio.gather(*(bounded(c) for c in checks.values()), return_exceptions=True)
        report = {name: ("ok" if not isinstance(r, BaseException) else type(r).__name__)
                  for name, r in zip(checks, results, strict=True)}
        if any(v != "ok" for v in report.values()):
            response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE
        return report
```

Workers without HTTP: heartbeat file, checked by the orchestrator.

```python
# app/healthcheck.py - Docker: HEALTHCHECK CMD ["python", "-m", "app.healthcheck"]
import sys
import time
from pathlib import Path

HEARTBEAT = Path("/tmp/worker.alive")
MAX_AGE_S = 30.0

def main() -> int:
    try:
        age = time.time() - HEARTBEAT.stat().st_mtime
    except FileNotFoundError:
        return 1
    return 0 if age < MAX_AGE_S else 1

if __name__ == "__main__":
    sys.exit(main())
```

Exclude health endpoints from access logs, traces and metrics: they are 99% of the volume.

## 21. End to end: invoice-export worker

Layout: `app/observability.py` (all setup in one place), `app/worker.py` (business code only uses `logging`, `trace`, `metrics` APIs).

```python
# app/observability.py
import logging
import os

from app.logging_setup import configure_logging
from app.telemetry import setup_metrics, setup_tracing
from app.sentry_setup import setup_sentry

lazy import sentry_sdk              # 3.15: module-level only; loaded on first attribute access

def init(service: str, version: str) -> list:
    """Call exactly once, at process start (after fork for pre-fork servers)."""
    env = os.environ.get("APP_ENV", "dev")
    configure_logging(level=os.environ.get("LOG_LEVEL", "INFO"), json_logs=env != "dev")
    providers = []
    if os.environ.get("OTEL_EXPORTER_OTLP_ENDPOINT"):          # telemetry is opt-in by env
        tp = setup_tracing(service, version, env)
        providers += [tp, setup_metrics(tp.resource)]
    if os.environ.get("SENTRY_DSN"):
        setup_sentry(version)
    logging.getLogger("app").info("observability ready service=%s version=%s env=%s", service, version, env)
    return providers

def shutdown(providers: list) -> None:
    for p in providers:
        p.shutdown()                                           # flush spans/metrics
    if os.environ.get("SENTRY_DSN"):
        sentry_sdk.flush(timeout=5)
```

```python
# app/worker.py
import asyncio
import logging
import signal
import time
from dataclasses import dataclass, field
from pathlib import Path

from opentelemetry import metrics, trace
from opentelemetry.trace import SpanKind, Status, StatusCode

from app import observability
from app.logfilters import new_request_id, request_id_var

logger = logging.getLogger(__name__)
tracer = trace.get_tracer(__name__)
meter = metrics.get_meter(__name__)

jobs_total = meter.create_counter("invoice.export.jobs", unit="{job}")
job_seconds = meter.create_histogram("invoice.export.duration", unit="s")
in_flight = meter.create_up_down_counter("invoice.export.in_flight", unit="{job}")

HEARTBEAT = Path("/tmp/worker.alive")
CONCURRENCY = 8

@dataclass(frozen=True, slots=True)
class Job:
    invoice_id: int
    tenant: str
    id: str = field(default_factory=new_request_id)

async def export_invoice(job: Job) -> None:
    request_id_var.set(job.id)                           # per-task context: no leakage between jobs
    in_flight.add(1)
    started = time.perf_counter()
    outcome = "ok"
    with tracer.start_as_current_span(
        "invoice.export", kind=SpanKind.CONSUMER,
        attributes={"invoice.id": job.invoice_id, "tenant": job.tenant},
    ) as span:
        try:
            logger.info("export started invoice=%s", job.invoice_id, extra={"tenant": job.tenant})
            await render_pdf(job)
            await upload(job)
            logger.info("export finished invoice=%s", job.invoice_id)
        except TimeoutError as exc:                      # expected, retriable: WARNING, not ERROR
            outcome = "timeout"
            span.record_exception(exc)
            span.set_status(Status(StatusCode.ERROR, "upload timeout"))
            logger.warning("export timeout invoice=%s, requeueing", job.invoice_id)
            await requeue(job)
        except Exception:
            outcome = "error"
            logger.exception("export failed invoice=%s", job.invoice_id)   # -> Sentry event too
            raise                                         # span auto-marked ERROR on escape
        finally:
            in_flight.add(-1)
            attrs = {"outcome": outcome}                  # low cardinality only
            jobs_total.add(1, attrs)
            job_seconds.record(time.perf_counter() - started, attrs)

async def run(queue: "asyncio.Queue[Job]", stop: asyncio.Event) -> None:
    sem = asyncio.Semaphore(CONCURRENCY)

    async def guarded(job: Job) -> None:
        async with sem:
            try:
                await export_invoice(job)
            except Exception:
                pass                                      # already logged and counted; keep the worker alive

    async with asyncio.TaskGroup() as tg:
        while not stop.is_set():
            HEARTBEAT.touch()                             # liveness signal (§20)
            try:
                async with asyncio.timeout(5):
                    job = await queue.get()
            except TimeoutError:
                continue
            tg.create_task(guarded(job))                  # each task copies the context -> own request_id
    logger.info("worker drained and stopped")

async def main() -> None:
    providers = observability.init("invoice-worker", "1.4.2")
    stop = asyncio.Event()
    loop = asyncio.get_running_loop()
    for sig in (signal.SIGINT, signal.SIGTERM):
        loop.add_signal_handler(sig, stop.set)            # graceful shutdown, see Async guide
    try:
        await run(await connect_queue(), stop)
    finally:
        observability.shutdown(providers)                 # flush before exit

if __name__ == "__main__":
    asyncio.run(main())
```

Resulting log line, correlated with its trace and tenant:

```json
{"ts": "2026-12-24T09:15:02.113+00:00", "level": "INFO", "logger": "app.worker", "msg": "export started invoice=981", "src": "worker:40", "tenant": "acme", "request_id": "9f2c1a7b30de", "trace_id": "5b8efff798038103d269b633813fc60c", "span_id": "eee19b7ec3c1b174"}
```

## 22. Debugging the observability itself

```bash
OTEL_LOG_LEVEL=debug opentelemetry-instrument python -m app.worker       # exporter/SDK diagnostics
OTEL_TRACES_EXPORTER=console OTEL_METRICS_EXPORTER=console python -m app.worker   # print spans/metrics, no Collector
python -X importtime -c "import app.observability" 2>&1 | sort -t'|' -k2 -n | tail   # what slows startup
```

```python
sentry_sdk.init(dsn=..., debug=True)                    # SDK prints what it sends
```

Tests: assert logs with `caplog` (Testing Guide), spans with `InMemorySpanExporter` from `opentelemetry.sdk.trace.export.in_memory_span_exporter` and `SimpleSpanProcessor`.

## 23. Checklist

Logging:
- [ ] `getLogger(__name__)` everywhere; libraries add only `NullHandler`
- [ ] One `dictConfig` at the entry point, `disable_existing_loggers: False`
- [ ] stdout, JSON in prod, readable console in dev; no files in containers
- [ ] `%s` args, never f-strings in log calls; `logger.exception` only inside `except`
- [ ] Log-or-raise once per failure; levels per §4
- [ ] `QueueHandler`/`QueueListener` so I/O never blocks the loop; listener stopped via `atexit`
- [ ] `ContextFilter` on handlers (producer side of the queue); `contextvars` copied into threads/executors
- [ ] Redaction filter plus "do not pass secrets" discipline; `repr=False` on secret fields
- [ ] `captureWarnings(True)`; uvicorn/gunicorn loggers routed through the same pipeline

Telemetry:
- [ ] `service.name`, `service.version`, `deployment.environment.name` on every signal
- [ ] `BatchSpanProcessor` + OTLP to a Collector; `ParentBased(TraceIdRatioBased(...))` sampling
- [ ] Low-cardinality span names and metric attributes; IDs only in logs/span attributes
- [ ] Providers created once per worker process; `shutdown()` on exit
- [ ] `trace_id`/`span_id` in every log line; trace ID returned on error responses
- [ ] Health endpoints excluded from tracing, metrics and access logs
- [ ] Sentry: `send_default_pii=False`, `before_send` scrubbing, `release` set, no duplicate capture
- [ ] `/healthz` (no dependencies) vs `/readyz` (dependencies, timeouts); worker heartbeat

Cheat sheet:

| Need | Use |
|---|---|
| add context to all lines | `ContextVar` + handler `Filter` |
| extra fields in JSON | `extra={...}` -> formatter dumps non-standard attrs |
| non-blocking | `QueueHandler` + `QueueListener` (`queue_handler` in dictConfig 3.12+) |
| wrapper reports caller line | `stacklevel=2` |
| deprecation warnings in logs | `logging.captureWarnings(True)` |
| continue trace across a queue | `inject()` / `extract()` + `start_as_current_span(context=ctx)` |
| span error when caught | `record_exception` + `set_status(Status(StatusCode.ERROR))` |
| percentile latency | Histogram, never a gauge of "last latency" |
| quick local trace view | `OTEL_TRACES_EXPORTER=console` |
