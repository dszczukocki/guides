# Python 3 Web APIs with FastAPI

Dec 24, 2026

Production FastAPI on Python 3.15: layout, lifespan, pydantic v2, DI, errors, auth, pagination, streaming, testing, and deployment. Examples build one bookmarks API. DB details are in the Databases and SQL guide; security depth is in Secure Coding.

## Contents

- [1. Stack and layout](#1-stack-and-layout)
- [2. Settings](#2-settings)
- [3. App factory and lifespan](#3-app-factory-and-lifespan)
- [4. Schemas with pydantic v2](#4-schemas-with-pydantic-v2)
- [5. Dependency injection](#5-dependency-injection)
- [6. Routers, services, async vs sync](#6-routers-services-async-vs-sync)
- [7. Errors and RFC 9457 problem details](#7-errors-and-rfc-9457-problem-details)
- [8. Auth: OAuth2 password + JWT, scopes, API keys](#8-auth-oauth2-password--jwt-scopes-api-keys)
- [9. Cursor pagination](#9-cursor-pagination)
- [10. Background tasks vs task queues](#10-background-tasks-vs-task-queues)
- [11. Streaming responses and SSE](#11-streaming-responses-and-sse)
- [12. File uploads](#12-file-uploads)
- [13. WebSockets (brief)](#13-websockets-brief)
- [14. Middleware](#14-middleware)
- [15. OpenAPI customization](#15-openapi-customization)
- [16. Testing](#16-testing)
- [17. Running and deploying](#17-running-and-deploying)
- [18. Health, readiness, graceful shutdown](#18-health-readiness-graceful-shutdown)
- [19. Performance](#19-performance)
- [20. Checklist](#20-checklist)

## 1. Stack and layout

```bash
uv add "fastapi[standard]" pydantic-settings "sqlalchemy[asyncio]" asyncpg pyjwt pwdlib[argon2]
uv add --dev pytest pytest-asyncio httpx
# fastapi[standard] = uvicorn, httpx, python-multipart (forms/uploads), the `fastapi` CLI, email-validator
```

```text
bookmarks/
├── pyproject.toml
├── src/bookmarks/
│   ├── main.py            # create_app(), lifespan, middleware, handlers
│   ├── settings.py        # pydantic-settings
│   ├── deps.py            # Annotated DI aliases: SessionDep, CurrentUser, ...
│   ├── errors.py          # domain exceptions + RFC 9457 handlers
│   ├── security.py        # JWT, password hashing, API keys
│   ├── db.py              # engine/sessionmaker factory, ORM models
│   ├── schemas/           # pydantic request/response models (API contract)
│   │   └── bookmarks.py
│   ├── repositories/      # SQL only, returns ORM objects
│   │   └── bookmarks.py
│   ├── services/          # business rules, transactions, calls repos + external APIs
│   │   └── bookmarks.py
│   └── routers/           # HTTP only: parse, call service, map to response
│       ├── bookmarks.py
│       ├── auth.py
│       └── health.py
└── tests/
    ├── conftest.py
    └── test_bookmarks.py
```

| Layer | Knows about | Must not know about |
|---|---|---|
| router | FastAPI, schemas, services | SQL, sessions' internals |
| service | repositories, domain errors, httpx | `Request`, `HTTPException`, status codes |
| repository | SQLAlchemy session, ORM models | pydantic schemas, HTTP |
| schemas | pydantic | ORM, DB |

## 2. Settings

```python
# settings.py
from functools import lru_cache

from pydantic import Field, PostgresDsn, SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_prefix="BOOKMARKS_",          # BOOKMARKS_DATABASE_URL=...
        env_file=".env",                  # dev only; real env vars win
        env_nested_delimiter="__",        # BOOKMARKS_JWT__TTL_MINUTES=30 for nested models
        extra="ignore",
    )

    env: str = "dev"
    database_url: PostgresDsn
    jwt_secret: SecretStr                 # repr shows '**********'
    jwt_ttl_minutes: int = Field(default=30, ge=1, le=1440)
    cors_origins: list[str] = []          # env value is JSON: '["https://app.example.com"]'
    metadata_timeout_s: float = 5.0
    root_path: str = ""

    @property
    def is_prod(self) -> bool:
        return self.env == "prod"

@lru_cache
def get_settings() -> Settings:
    return Settings()                     # validated once; missing vars fail at startup
```

Use `get_settings` as a dependency so tests can override it (§16). Secrets handling beyond this: Toolbox § config & secrets.

## 3. App factory and lifespan

One `httpx.AsyncClient` and one DB engine per process, created in lifespan, closed on shutdown.

```python
# main.py
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

import httpx
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from bookmarks.errors import register_error_handlers
from bookmarks.middleware import RequestIdMiddleware, TimingMiddleware
from bookmarks.routers import auth, bookmarks, health
from bookmarks.settings import Settings, get_settings

def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()

    @asynccontextmanager
    async def lifespan(app: FastAPI) -> AsyncIterator[None]:
        engine = create_async_engine(
            str(settings.database_url), pool_size=10, max_overflow=5, pool_pre_ping=True,
        )
        http = httpx.AsyncClient(
            timeout=httpx.Timeout(settings.metadata_timeout_s, connect=2.0),
            limits=httpx.Limits(max_connections=100, max_keepalive_connections=20),
            headers={"User-Agent": "bookmarks-api/1.0"},
            follow_redirects=True,
        )
        app.state.settings = settings
        app.state.sessionmaker = async_sessionmaker(engine, expire_on_commit=False)
        app.state.http = http
        app.state.ready = True
        try:
            yield                          # app serves requests here
        finally:
            app.state.ready = False        # readiness flips first (§18)
            await http.aclose()
            await engine.dispose()

    app = FastAPI(
        title="Bookmarks API",
        version="1.4.0",
        lifespan=lifespan,
        root_path=settings.root_path,
        docs_url=None if settings.is_prod else "/docs",
        redoc_url=None,
        openapi_url=None if settings.is_prod else "/openapi.json",
    )

    # middleware: last added = outermost
    app.add_middleware(TimingMiddleware)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PATCH", "DELETE"],
        allow_headers=["Authorization", "Content-Type", "X-Request-ID"],
        expose_headers=["X-Request-ID"],
    )
    app.add_middleware(RequestIdMiddleware)

    register_error_handlers(app)
    app.include_router(health.router)
    app.include_router(auth.router)
    app.include_router(bookmarks.router, prefix="/v1")
    return app

app = create_app()                         # target for `fastapi run src/bookmarks/main.py`
```

Lifespan can also `yield {"http": http}` and read it via `request.state.http`; `app.state` is used here because it also works when tests drive `app.router.lifespan_context` directly.

## 4. Schemas with pydantic v2

Separate input and output models. Never return ORM objects without a response model.

```python
# schemas/bookmarks.py
from datetime import datetime
from typing import Annotated, Self
from uuid import UUID

from pydantic import (
    AfterValidator, AwareDatetime, BaseModel, ConfigDict, Field, HttpUrl,
    field_validator, model_validator,
)

def _normalize_tag(tag: str) -> str:
    return tag.strip().lower().replace(" ", "-")

Tag = Annotated[str, Field(min_length=1, max_length=32), AfterValidator(_normalize_tag)]

class _Input(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)   # 422 on unknown fields

class BookmarkCreate(_Input):
    url: HttpUrl
    title: Annotated[str | None, Field(max_length=200)] = None
    tags: Annotated[list[Tag], Field(max_length=20)] = []
    remind_at: AwareDatetime | None = None          # rejects naive datetimes

    @field_validator("tags")
    @classmethod
    def dedupe_tags(cls, v: list[str]) -> list[str]:
        return list(dict.fromkeys(v))                # keep order

class BookmarkUpdate(_Input):                        # PATCH: everything optional
    title: Annotated[str | None, Field(max_length=200)] = None
    tags: list[Tag] | None = None
    archived: bool | None = None

    @model_validator(mode="after")
    def not_empty(self) -> Self:
        if not self.model_fields_set:
            raise ValueError("at least one field is required")
        return self

class BookmarkOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)  # build from ORM objects

    id: UUID
    url: HttpUrl
    title: str | None
    tags: list[str]
    archived: bool
    created_at: datetime

class Page[T](BaseModel):                            # PEP 695 generic response envelope
    items: list[T]
    next_cursor: str | None = None
```

```python
# PATCH semantics: only fields the client actually sent
changes = payload.model_dump(exclude_unset=True)     # {"archived": True}, not every None
```

| `model_config` key | Use |
|---|---|
| `extra="forbid"` | input models: typos become 422 instead of silently dropped |
| `from_attributes=True` | output models built from ORM rows / dataclasses |
| `str_strip_whitespace=True` | trim all strings |
| `frozen=True` | hashable, immutable value objects |
| `populate_by_name=True` | accept both field name and alias |

Query/path/body constraints with `Annotated`:

```python
from typing import Annotated, Literal
from uuid import UUID

from fastapi import APIRouter, Body, Path, Query
from pydantic import BaseModel, Field

router = APIRouter()

class BookmarkFilters(BaseModel):                    # query-parameter model (FastAPI 0.115+)
    model_config = {"extra": "forbid"}
    tag: list[str] = []                              # ?tag=python&tag=web
    q: Annotated[str | None, Field(min_length=2, max_length=100)] = None
    archived: bool = False
    sort: Literal["created_at", "title"] = "created_at"

@router.get("/bookmarks/{bookmark_id}")
async def get_one(bookmark_id: Annotated[UUID, Path()]) -> BookmarkOut: ...

@router.get("/bookmarks")
async def list_all(filters: Annotated[BookmarkFilters, Query()]) -> Page[BookmarkOut]: ...

@router.post("/bookmarks/{bookmark_id}/notes")
async def add_note(
    bookmark_id: UUID,
    text: Annotated[str, Body(embed=True, min_length=1, max_length=5000)],   # {"text": "..."}
) -> None: ...
```

## 5. Dependency injection

```python
# deps.py
from collections.abc import AsyncIterator
from typing import Annotated

import httpx
from fastapi import Depends, Request
from sqlalchemy.ext.asyncio import AsyncSession

from bookmarks.repositories.bookmarks import BookmarkRepository
from bookmarks.services.bookmarks import BookmarkService
from bookmarks.settings import Settings, get_settings

async def get_session(request: Request) -> AsyncIterator[AsyncSession]:
    async with request.app.state.sessionmaker() as session:   # closed after the response
        yield session

def get_http(request: Request) -> httpx.AsyncClient:
    return request.app.state.http

SessionDep = Annotated[AsyncSession, Depends(get_session)]
HttpDep = Annotated[httpx.AsyncClient, Depends(get_http)]
SettingsDep = Annotated[Settings, Depends(get_settings)]

def get_bookmark_service(session: SessionDep, http: HttpDep) -> BookmarkService:
    return BookmarkService(BookmarkRepository(session), http)

BookmarkServiceDep = Annotated[BookmarkService, Depends(get_bookmark_service)]
```

Rules:

- A dependency is resolved once per request (cached): `SessionDep` in a router and in a nested dep is the same session. `Depends(fn, use_cache=False)` opts out.
- `def` dependencies run in the threadpool; trivial ones like `get_http` above are cheap but `async def` avoids the thread hop.
- Code after `yield` runs after the endpoint; wrap it in `try/finally` (or a context manager) so cleanup runs when the endpoint raises.
- Router-level deps: `APIRouter(dependencies=[Depends(require_api_key)])` for side-effect-only checks.

## 6. Routers, services, async vs sync

```python
# services/bookmarks.py
from dataclasses import dataclass
from uuid import UUID

import httpx

from bookmarks.db import Bookmark
from bookmarks.errors import BookmarkNotFound, DuplicateBookmark
from bookmarks.repositories.bookmarks import BookmarkRepository
from bookmarks.schemas.bookmarks import BookmarkCreate

@dataclass(slots=True)
class BookmarkService:
    repo: BookmarkRepository
    http: httpx.AsyncClient

    async def create(self, owner_id: UUID, data: BookmarkCreate) -> Bookmark:
        url = str(data.url)
        if await self.repo.exists(owner_id, url):
            raise DuplicateBookmark(url)
        title = data.title or await self._fetch_title(url)
        bookmark = await self.repo.add(owner_id=owner_id, url=url, title=title, tags=data.tags)
        await self.repo.session.commit()
        return bookmark

    async def get(self, owner_id: UUID, bookmark_id: UUID) -> Bookmark:
        if (b := await self.repo.get(owner_id, bookmark_id)) is None:
            raise BookmarkNotFound(bookmark_id)
        return b

    async def _fetch_title(self, url: str) -> str | None:
        try:
            r = await self.http.get(url, headers={"Accept": "text/html"})
            r.raise_for_status()
        except httpx.HTTPError:
            return None                          # enrichment is best-effort
        start, end = r.text.find("<title>"), r.text.find("</title>")
        return r.text[start + 7 : end].strip()[:200] if 0 <= start < end else None
```

```python
# routers/bookmarks.py
from uuid import UUID

from fastapi import APIRouter, Response, status

from bookmarks.deps import BookmarkServiceDep, CurrentUser, WriteUser
from bookmarks.schemas.bookmarks import BookmarkCreate, BookmarkOut

router = APIRouter(prefix="/bookmarks", tags=["bookmarks"])

@router.post("", status_code=status.HTTP_201_CREATED)
async def create_bookmark(
    payload: BookmarkCreate, user: WriteUser, svc: BookmarkServiceDep, response: Response,
) -> BookmarkOut:                                # return type = response_model (validated + filtered)
    b = await svc.create(user.id, payload)
    response.headers["Location"] = f"/v1/bookmarks/{b.id}"
    return BookmarkOut.model_validate(b)

@router.get("/{bookmark_id}")
async def get_bookmark(bookmark_id: UUID, user: CurrentUser, svc: BookmarkServiceDep) -> BookmarkOut:
    return BookmarkOut.model_validate(await svc.get(user.id, bookmark_id))

@router.delete("/{bookmark_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_bookmark(bookmark_id: UUID, user: WriteUser, svc: BookmarkServiceDep) -> None:
    await svc.delete(user.id, bookmark_id)
```

| Endpoint / dep | Runs on | Use for |
|---|---|---|
| `async def` | event loop | async libs only (httpx, asyncpg, SQLAlchemy async, redis.asyncio) |
| `def` | AnyIO threadpool (default 40 threads) | blocking libs (boto3, `requests`, sync DB drivers, PIL) |
| `async def` calling blocking code | event loop, **blocked** | never; it stalls every request in the worker |

```python
import anyio.to_thread
import boto3
from fastapi.concurrency import run_in_threadpool

s3 = boto3.client("s3")

@router.get("/{bookmark_id}/snapshot-url")
async def snapshot_url(bookmark_id: UUID, user: CurrentUser) -> dict[str, str]:
    url = await run_in_threadpool(                   # blocking call inside async endpoint
        s3.generate_presigned_url, "get_object",
        Params={"Bucket": "snapshots", "Key": f"{user.id}/{bookmark_id}.html"}, ExpiresIn=300,
    )
    return {"url": url}

# raise threadpool size if many sync endpoints block on I/O.
# Must run inside the event loop (it raises at import time), so do it in lifespan:
#     async def lifespan(app):
#         anyio.to_thread.current_default_thread_limiter().total_tokens = 100
#         ...
```

## 7. Errors and RFC 9457 problem details

Services raise domain errors; one place maps them to HTTP.

```python
# errors.py
from http import HTTPStatus
from typing import Any
from uuid import UUID

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

PROBLEM_JSON = "application/problem+json"

class DomainError(Exception):
    status: int = 400
    type_: str = "about:blank"
    title: str = "Bad request"

    def __init__(self, detail: str, **extra: Any) -> None:
        super().__init__(detail)
        self.detail, self.extra = detail, extra

class BookmarkNotFound(DomainError):
    status, type_, title = 404, "https://api.example.com/problems/not-found", "Bookmark not found"
    def __init__(self, bookmark_id: UUID) -> None:
        super().__init__(f"bookmark {bookmark_id} does not exist")

class DuplicateBookmark(DomainError):
    status, type_, title = 409, "https://api.example.com/problems/duplicate", "Already bookmarked"
    def __init__(self, url: str) -> None:
        super().__init__(f"{url} is already bookmarked", url=url)

def problem(request: Request, status: int, title: str, detail: str | None = None,
            type_: str = "about:blank", headers: dict[str, str] | None = None,
            **extra: Any) -> JSONResponse:
    body = {"type": type_, "title": title, "status": status, "detail": detail,
            "instance": request.url.path,
            "request_id": getattr(request.state, "request_id", None), **extra}
    return JSONResponse({k: v for k, v in body.items() if v is not None},
                        status_code=status, media_type=PROBLEM_JSON, headers=headers)

def register_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(DomainError)
    async def domain_error(request: Request, exc: DomainError) -> JSONResponse:
        return problem(request, exc.status, exc.title, exc.detail, exc.type_, **exc.extra)

    @app.exception_handler(StarletteHTTPException)          # also catches fastapi.HTTPException
    async def http_error(request: Request, exc: StarletteHTTPException) -> JSONResponse:
        return problem(request, exc.status_code, HTTPStatus(exc.status_code).phrase,
                       str(exc.detail), headers=exc.headers)

    @app.exception_handler(RequestValidationError)
    async def validation_error(request: Request, exc: RequestValidationError) -> JSONResponse:
        errors = [{"loc": list(e["loc"]), "msg": e["msg"], "type": e["type"]} for e in exc.errors()]
        return problem(request, 422, "Validation failed", errors=errors)

    @app.exception_handler(Exception)                       # last resort: no stack traces to clients
    async def unhandled(request: Request, exc: Exception) -> JSONResponse:
        return problem(request, 500, "Internal Server Error")
```

```json
{"type": "https://api.example.com/problems/duplicate", "title": "Already bookmarked",
 "status": 409, "detail": "https://peps.python.org/ is already bookmarked",
 "instance": "/v1/bookmarks", "request_id": "01JG...", "url": "https://peps.python.org/"}
```

- `HTTPException` in routers/deps is fine for HTTP-only concerns (401, 403); keep it out of services.
- The `Exception` handler is invoked by Starlette's outermost error middleware: the exception is still logged and re-raised, and inner middleware (e.g. request id header) won't run on that response.
- Don't echo `exc.errors()` `input` fields back: they can contain passwords.

## 8. Auth: OAuth2 password + JWT, scopes, API keys

Hashing, key rotation, and token storage details: Secure Coding guide.

```python
# security.py
from datetime import UTC, datetime, timedelta
from typing import Any
from uuid import UUID

import jwt                                            # PyJWT
from pwdlib import PasswordHash

password_hash = PasswordHash.recommended()            # argon2id
ALGORITHM = "HS256"
AUDIENCE = "bookmarks-api"

def create_access_token(user_id: UUID, scopes: list[str], secret: str, ttl: timedelta) -> str:
    now = datetime.now(UTC)
    claims = {"sub": str(user_id), "scope": " ".join(scopes), "aud": AUDIENCE,
              "iat": now, "exp": now + ttl}
    return jwt.encode(claims, secret, algorithm=ALGORITHM)

def decode_access_token(token: str, secret: str) -> dict[str, Any]:
    return jwt.decode(
        token, secret,
        algorithms=[ALGORITHM],                       # pin it; never trust the header's alg
        audience=AUDIENCE,
        options={"require": ["exp", "sub", "aud"]},
        leeway=10,
    )
```

```python
# deps.py (continued)
import hmac
from dataclasses import dataclass
from typing import Annotated
from uuid import UUID

import jwt
from fastapi import Depends, HTTPException, Security, status
from fastapi.security import APIKeyHeader, OAuth2PasswordBearer, SecurityScopes

from bookmarks.security import decode_access_token

oauth2 = OAuth2PasswordBearer(
    tokenUrl="auth/token",
    scopes={"bookmarks:read": "Read bookmarks", "bookmarks:write": "Modify bookmarks"},
)

@dataclass(frozen=True, slots=True)
class Principal:
    id: UUID
    scopes: frozenset[str]

async def get_principal(
    security_scopes: SecurityScopes,
    token: Annotated[str, Depends(oauth2)],
    settings: SettingsDep,
) -> Principal:
    challenge = f'Bearer scope="{security_scopes.scope_str}"' if security_scopes.scopes else "Bearer"
    unauthorized = HTTPException(status.HTTP_401_UNAUTHORIZED, "invalid or expired token",
                                 headers={"WWW-Authenticate": challenge})
    try:
        claims = decode_access_token(token, settings.jwt_secret.get_secret_value())
    except jwt.InvalidTokenError:                     # covers expired, bad signature, bad aud
        raise unauthorized from None
    granted = frozenset(claims.get("scope", "").split())
    if missing := set(security_scopes.scopes) - granted:
        raise HTTPException(status.HTTP_403_FORBIDDEN, f"missing scopes: {sorted(missing)}",
                            headers={"WWW-Authenticate": challenge})
    return Principal(UUID(claims["sub"]), granted)

CurrentUser = Annotated[Principal, Security(get_principal, scopes=["bookmarks:read"])]
WriteUser = Annotated[Principal, Security(get_principal, scopes=["bookmarks:write"])]

# machine-to-machine: API key header, compared in constant time
api_key_header = APIKeyHeader(name="X-API-Key", auto_error=False)

async def require_api_key(
    key: Annotated[str | None, Depends(api_key_header)], settings: SettingsDep,
) -> None:
    expected = settings.jwt_secret.get_secret_value()  # use a dedicated secret in real code
    if key is None or not hmac.compare_digest(key.encode(), expected.encode()):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "invalid API key")
```

```python
# routers/auth.py
from datetime import timedelta
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.security import OAuth2PasswordRequestForm
from pydantic import BaseModel

from bookmarks.deps import SessionDep, SettingsDep
from bookmarks.repositories.users import UserRepository
from bookmarks.security import create_access_token, password_hash

router = APIRouter(prefix="/auth", tags=["auth"])

class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in: int

@router.post("/token")
async def login(
    form: Annotated[OAuth2PasswordRequestForm, Depends()],   # form fields: username, password, scope
    session: SessionDep,
    settings: SettingsDep,
) -> Token:
    user = await UserRepository(session).by_email(form.username)
    # verify even when user is missing to keep timing similar
    ok = password_hash.verify(form.password, user.password_hash if user else _DUMMY_HASH)
    if user is None or not ok:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "incorrect email or password",
                            headers={"WWW-Authenticate": "Bearer"})
    scopes = [s for s in form.scopes if s in user.allowed_scopes]
    ttl = timedelta(minutes=settings.jwt_ttl_minutes)
    token = create_access_token(user.id, scopes, settings.jwt_secret.get_secret_value(), ttl)
    return Token(access_token=token, expires_in=int(ttl.total_seconds()))

_DUMMY_HASH = password_hash.hash("timing-equalizer")
```

Argon2 verification is CPU-heavy (~tens of ms): with heavy login traffic, run it via `run_in_threadpool`.

## 9. Cursor pagination

Offset pagination skips/duplicates rows under concurrent inserts and gets slower with depth. Keyset on `(created_at, id)` doesn't.

```python
# pagination.py
import base64
import json
from dataclasses import dataclass
from datetime import datetime
from uuid import UUID

from fastapi import HTTPException

@dataclass(frozen=True, slots=True)
class Cursor:
    created_at: datetime
    id: UUID

    def encode(self) -> str:
        raw = json.dumps([self.created_at.isoformat(), str(self.id)]).encode()
        return base64.urlsafe_b64encode(raw).decode().rstrip("=")

    @classmethod
    def decode(cls, token: str) -> Cursor:
        try:
            ts, id_ = json.loads(base64.urlsafe_b64decode(token + "=" * (-len(token) % 4)))
            return cls(datetime.fromisoformat(ts), UUID(id_))
        except (ValueError, TypeError) as e:
            raise HTTPException(400, "invalid cursor") from e
```

```python
# repositories/bookmarks.py (excerpt)
from sqlalchemy import select, tuple_

async def page(self, owner_id: UUID, after: Cursor | None, limit: int) -> list[Bookmark]:
    stmt = (select(Bookmark).where(Bookmark.owner_id == owner_id)
            .order_by(Bookmark.created_at.desc(), Bookmark.id.desc())
            .limit(limit + 1))                         # +1 tells us if there's a next page
    if after:
        stmt = stmt.where(tuple_(Bookmark.created_at, Bookmark.id) < (after.created_at, after.id))
    return list((await self.session.scalars(stmt)).all())
```

```python
# router
@router.get("")
async def list_bookmarks(
    user: CurrentUser,
    svc: BookmarkServiceDep,
    cursor: str | None = None,
    limit: Annotated[int, Query(ge=1, le=100)] = 25,
) -> Page[BookmarkOut]:
    rows = await svc.repo.page(user.id, Cursor.decode(cursor) if cursor else None, limit)
    has_more = len(rows) > limit
    rows = rows[:limit]
    nxt = Cursor(rows[-1].created_at, rows[-1].id).encode() if has_more else None
    return Page[BookmarkOut](items=[BookmarkOut.model_validate(r) for r in rows], next_cursor=nxt)
```

Index: `CREATE INDEX ON bookmarks (owner_id, created_at DESC, id DESC)`. Sign the cursor (HMAC) if clients must not craft them.

## 10. Background tasks vs task queues

```python
from fastapi import BackgroundTasks

async def send_welcome_email(email: str) -> None: ...

@router.post("/import", status_code=202)
async def import_bookmarks(user: WriteUser, tasks: BackgroundTasks) -> dict[str, str]:
    tasks.add_task(send_welcome_email, "user@example.com")   # runs after the response is sent
    return {"status": "accepted"}
```

| | `BackgroundTasks` | Queue (arq, taskiq, Celery, Dramatiq) |
|---|---|---|
| runs in | same worker process, after response | separate worker processes |
| survives restart/deploy | no, lost | yes (broker persists) |
| retries, scheduling, visibility | no | yes |
| use for | audit log write, cache warmup, best-effort email | imports, exports, webhooks, anything that must happen |

```python
# arq (asyncio-native, Redis): enqueue from the API, run in `arq bookmarks.worker.WorkerSettings`
from arq import create_pool
from arq.connections import RedisSettings

# lifespan: app.state.arq = await create_pool(RedisSettings.from_dsn(settings.redis_url))
@router.post("/exports", status_code=202)
async def start_export(user: WriteUser, request: Request) -> dict[str, str]:
    job = await request.app.state.arq.enqueue_job("export_bookmarks", str(user.id))
    return {"job_id": job.job_id, "status_url": f"/v1/exports/{job.job_id}"}
```

## 11. Streaming responses and SSE

```python
import asyncio
import json
from collections.abc import AsyncIterator

from fastapi import Request
from fastapi.responses import StreamingResponse

@router.get("/export.ndjson")
async def export_ndjson(user: CurrentUser, svc: BookmarkServiceDep) -> StreamingResponse:
    async def rows() -> AsyncIterator[bytes]:
        async for b in svc.repo.stream(user.id):     # server-side cursor, constant memory
            yield (BookmarkOut.model_validate(b).model_dump_json() + "\n").encode()
    return StreamingResponse(rows(), media_type="application/x-ndjson",
                             headers={"Content-Disposition": 'attachment; filename="bookmarks.ndjson"'})

@router.get("/events")
async def events(request: Request, user: CurrentUser) -> StreamingResponse:
    queue: asyncio.Queue[dict] = request.app.state.broker.subscribe(user.id)

    async def sse() -> AsyncIterator[str]:
        event_id = 0
        try:
            while True:
                try:
                    msg = await asyncio.wait_for(queue.get(), timeout=15)
                except TimeoutError:
                    yield ": keepalive\n\n"           # comment line keeps proxies from timing out
                    continue
                except asyncio.QueueShutDown:         # broker shut the queue down (3.13+)
                    return
                event_id += 1
                yield f"id: {event_id}\nevent: {msg['type']}\ndata: {json.dumps(msg)}\n\n"
        finally:
            request.app.state.broker.unsubscribe(user.id, queue)   # runs on client disconnect

    return StreamingResponse(sse(), media_type="text/event-stream",
                             headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"})
```

- Client disconnect cancels the generator (`CancelledError` at the current `await`); cleanup goes in `finally`.
- On shutdown, call `queue.shutdown()` on every subscriber queue so streams end instead of blocking graceful shutdown.
- `X-Accel-Buffering: no` disables nginx buffering for this response.

## 12. File uploads

```python
import hashlib
import uuid
from pathlib import Path
from typing import Annotated

import aiofiles
from fastapi import File, HTTPException, UploadFile

UPLOAD_DIR = Path("/var/lib/bookmarks/uploads")
MAX_BYTES = 10 * 1024 * 1024
ALLOWED = {"text/html", "application/json", "text/csv"}

@router.post("/import/file", status_code=201)
async def upload_import(
    user: WriteUser,
    file: Annotated[UploadFile, File(description="Netscape HTML, JSON or CSV export")],
) -> dict[str, str | int]:
    if file.content_type not in ALLOWED:              # client-supplied: a hint, not proof
        raise HTTPException(415, f"unsupported type {file.content_type}")
    dest = UPLOAD_DIR / f"{uuid.uuid4()}.upload"      # never use file.filename as a path
    digest, size = hashlib.sha256(), 0
    async with aiofiles.open(dest, "wb") as out:
        while chunk := await file.read(1024 * 1024):  # 1 MiB chunks, bounded memory
            size += len(chunk)
            if size > MAX_BYTES:
                await out.close()
                dest.unlink(missing_ok=True)
                raise HTTPException(413, "file too large")
            digest.update(chunk)
            await out.write(chunk)
    return {"id": dest.stem, "sha256": digest.hexdigest(), "bytes": size}
```

`UploadFile` is spooled (memory, then a temp file) by Starlette before your code runs; also cap body size at the proxy (`client_max_body_size` in nginx). For large files, prefer presigned S3 uploads and skip the API entirely.

## 13. WebSockets (brief)

```python
import jwt
from fastapi import WebSocket, WebSocketDisconnect, WebSocketException, status

from bookmarks.deps import SettingsDep
from bookmarks.security import decode_access_token

@router.websocket("/ws")
async def ws_updates(ws: WebSocket, settings: SettingsDep) -> None:
    token = ws.query_params.get("token")               # browsers can't set WS headers
    try:
        principal = decode_access_token(token or "", settings.jwt_secret.get_secret_value())
    except jwt.InvalidTokenError:
        raise WebSocketException(code=status.WS_1008_POLICY_VIOLATION)
    await ws.accept()
    try:
        while True:
            msg = await ws.receive_json()
            if msg.get("type") == "ping":
                await ws.send_json({"type": "pong"})
    except WebSocketDisconnect:
        pass                                           # client went away; clean up subscriptions
```

Multiple workers don't share connections: fan out through Redis pub/sub. One-way server push? Use SSE (§11): plain HTTP, auto-reconnect, works through proxies.

## 14. Middleware

Prefer pure ASGI middleware: `BaseHTTPMiddleware` / `@app.middleware("http")` are simpler but add overhead and have quirks with streaming and contextvars.

```python
# middleware.py
import time
import uuid
from contextvars import ContextVar

from starlette.datastructures import MutableHeaders
from starlette.types import ASGIApp, Message, Receive, Scope, Send

request_id_var: ContextVar[str] = ContextVar("request_id", default="-")   # read by logging filter

class RequestIdMiddleware:
    def __init__(self, app: ASGIApp, header: str = "x-request-id") -> None:
        self.app, self.header = app, header

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            return await self.app(scope, receive, send)
        incoming = dict(scope["headers"]).get(self.header.encode(), b"").decode()
        rid = incoming if 0 < len(incoming) <= 64 else uuid.uuid4().hex   # bound untrusted input
        scope.setdefault("state", {})["request_id"] = rid                  # -> request.state.request_id
        token = request_id_var.set(rid)

        async def send_with_id(message: Message) -> None:
            if message["type"] == "http.response.start":
                MutableHeaders(scope=message).append(self.header, rid)
            await send(message)
        try:
            await self.app(scope, receive, send_with_id)
        finally:
            request_id_var.reset(token)

class TimingMiddleware:
    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            return await self.app(scope, receive, send)
        start = time.perf_counter()

        async def send_timed(message: Message) -> None:
            if message["type"] == "http.response.start":
                ms = (time.perf_counter() - start) * 1000
                MutableHeaders(scope=message).append("server-timing", f"app;dur={ms:.1f}")
            await send(message)
        await self.app(scope, receive, send_timed)
```

| Middleware | Notes |
|---|---|
| `CORSMiddleware` | explicit origins; `allow_origins=["*"]` cannot be combined with credentials |
| `GZipMiddleware(minimum_size=1000)` | skip if the proxy compresses; don't gzip SSE |
| `TrustedHostMiddleware(allowed_hosts=[...])` | reject spoofed Host headers |
| request id / timing | pure ASGI as above; metrics and tracing: Logging and Observability guide |

## 15. OpenAPI customization

```python
from fastapi import APIRouter, FastAPI
from fastapi.routing import APIRoute
from pydantic import BaseModel, HttpUrl

from bookmarks.schemas.problem import Problem   # pydantic model mirroring §7 body

def operation_id(route: APIRoute) -> str:
    return f"{route.tags[0]}-{route.name}" if route.tags else route.name   # stable client method names

app = FastAPI(
    title="Bookmarks API",
    version="1.4.0",
    summary="Save, tag and search links.",
    generate_unique_id_function=operation_id,
    openapi_tags=[{"name": "bookmarks", "description": "CRUD and search"},
                  {"name": "auth", "description": "OAuth2 token endpoint"}],
    servers=[{"url": "https://api.example.com", "description": "prod"}],
    swagger_ui_parameters={"persistAuthorization": True},
)

router = APIRouter(
    prefix="/bookmarks", tags=["bookmarks"],
    responses={401: {"model": Problem}, 404: {"model": Problem, "description": "Not found"}},
)

@router.post("", status_code=201, summary="Create a bookmark",
             responses={409: {"model": Problem, "description": "URL already bookmarked"}})
async def create_bookmark(payload: BookmarkCreate, user: WriteUser) -> BookmarkOut:
    """Markdown docstring becomes the operation description in /docs."""
    ...

# example payloads in the schema
class BookmarkCreate(BaseModel):
    model_config = {"json_schema_extra": {"examples": [
        {"url": "https://peps.python.org/pep-0810/", "tags": ["python", "pep"]}]}}
    url: HttpUrl
    tags: list[str] = []
```

```bash
# export schema for client generation / contract diffing in CI
uv run python -c 'import json; from bookmarks.main import app; print(json.dumps(app.openapi()))' > openapi.json
```

`include_in_schema=False` hides internal routes (health, metrics).

## 16. Testing

Full pytest patterns: Testing Guide. FastAPI specifics: in-process ASGI transport, dependency overrides, lifespan.

```python
# tests/conftest.py
from collections.abc import AsyncIterator
from uuid import UUID

import httpx
import pytest
from fastapi import FastAPI

from bookmarks.deps import Principal, get_http, get_principal
from bookmarks.main import create_app
from bookmarks.settings import Settings, get_settings

USER = Principal(UUID("0193f3a2-7c1e-7000-8000-000000000001"),
                 frozenset({"bookmarks:read", "bookmarks:write"}))

def metadata_handler(request: httpx.Request) -> httpx.Response:   # fake external site
    return httpx.Response(200, html="<html><title>PEP 810</title></html>")

@pytest.fixture
def user() -> Principal:                             # tests request it; never import from conftest
    return USER

@pytest.fixture
def settings() -> Settings:
    return Settings(database_url="postgresql+asyncpg://test:test@localhost:5433/bookmarks_test",
                    jwt_secret="test-secret-at-least-32-bytes-long!!", env="test")

@pytest.fixture
async def app(settings: Settings) -> AsyncIterator[FastAPI]:
    app = create_app(settings)
    fake_http = httpx.AsyncClient(transport=httpx.MockTransport(metadata_handler))
    app.dependency_overrides |= {
        get_settings: lambda: settings,
        get_principal: lambda: USER,                 # skip JWT in most tests
        get_http: lambda: fake_http,
    }
    async with app.router.lifespan_context(app):     # ASGITransport does not run lifespan
        yield app
    await fake_http.aclose()
    app.dependency_overrides.clear()

@pytest.fixture
async def client(app: FastAPI) -> AsyncIterator[httpx.AsyncClient]:
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://test") as c:
        yield c
```

```python
# tests/test_bookmarks.py   (pyproject: [tool.pytest.ini_options] asyncio_mode = "auto")
from datetime import timedelta
from uuid import uuid4

import httpx

from bookmarks.deps import Principal, get_principal
from bookmarks.security import create_access_token

async def test_create_fetches_title(client: httpx.AsyncClient) -> None:
    r = await client.post("/v1/bookmarks", json={"url": "https://peps.python.org/pep-0810/"})
    assert r.status_code == 201, r.text
    body = r.json()
    assert body["title"] == "PEP 810"
    assert r.headers["location"] == f"/v1/bookmarks/{body['id']}"
    assert "x-request-id" in r.headers

async def test_duplicate_is_problem_json(client: httpx.AsyncClient) -> None:
    payload = {"url": "https://example.com/"}
    await client.post("/v1/bookmarks", json=payload)
    r = await client.post("/v1/bookmarks", json=payload)
    assert r.status_code == 409
    assert r.headers["content-type"].startswith("application/problem+json")
    assert r.json()["type"].endswith("/duplicate")

async def test_unknown_field_rejected(client: httpx.AsyncClient) -> None:
    r = await client.post("/v1/bookmarks", json={"url": "https://example.com", "titel": "x"})
    assert r.status_code == 422
    assert r.json()["errors"][0]["loc"] == ["body", "titel"]

async def test_missing_scope_forbidden(app, client: httpx.AsyncClient, user: Principal) -> None:
    del app.dependency_overrides[get_principal]       # exercise real auth
    token = create_access_token(user.id, ["bookmarks:read"], "test-secret-at-least-32-bytes-long!!",
                                timedelta(minutes=5))
    r = await client.delete(f"/v1/bookmarks/{uuid4()}", headers={"Authorization": f"Bearer {token}"})
    assert r.status_code == 403
```

- Override the function object passed to `Depends`, not the `Annotated` alias.
- DB isolation: run each test in a transaction that's rolled back, or a throwaway Postgres via testcontainers (Databases and SQL guide).
- Sync alternative: `fastapi.testclient.TestClient(app)` as a context manager runs lifespan too.

## 17. Running and deploying

```bash
fastapi dev src/bookmarks/main.py                   # auto-reload, 127.0.0.1:8000, debug-friendly
fastapi run src/bookmarks/main.py --workers 4       # production defaults, 0.0.0.0:8000, no reload

# plain uvicorn, behind a reverse proxy (nginx, Traefik, ALB)
uvicorn bookmarks.main:app --host 0.0.0.0 --port 8000 --workers 4 \
  --proxy-headers --forwarded-allow-ips="10.0.0.0/8" \
  --root-path /api \
  --timeout-graceful-shutdown 20 --timeout-keep-alive 5 \
  --no-server-header
```

| Concern | Setting |
|---|---|
| workers | ~1 per CPU core; in Kubernetes prefer 1 worker per pod and scale pods |
| real client IP / https scheme | `--proxy-headers` + `--forwarded-allow-ips` (only trust your proxy) |
| mounted under a prefix (`/api`) | proxy strips prefix, app sets `root_path="/api"` so docs/redirects work |
| keep-alive | app `--timeout-keep-alive` lower than the load balancer idle timeout |
| graceful shutdown | `--timeout-graceful-shutdown` lower than orchestrator grace period (k8s default 30s) |
| container image | uv multi-stage Dockerfile: Packaging and Project Setup guide; `CMD ["fastapi", "run", "src/bookmarks/main.py"]` exec form so SIGTERM reaches uvicorn |

## 18. Health, readiness, graceful shutdown

```python
# routers/health.py
import asyncio

from fastapi import APIRouter, Request, Response
from sqlalchemy import text

router = APIRouter(include_in_schema=False)

@router.get("/livez")
async def livez() -> dict[str, str]:
    return {"status": "ok"}                          # process is alive; never check dependencies here

@router.get("/readyz")
async def readyz(request: Request, response: Response) -> dict[str, str]:
    if not getattr(request.app.state, "ready", False):
        response.status_code = 503
        return {"status": "shutting down"}
    try:
        async with request.app.state.sessionmaker() as s:
            async with asyncio.timeout(1):
                await s.execute(text("SELECT 1"))
    except Exception:
        response.status_code = 503
        return {"status": "db unavailable"}
    return {"status": "ok"}
```

Shutdown sequence on SIGTERM:

1. Orchestrator removes pod from endpoints (add a `preStop` sleep of a few seconds so this propagates).
2. Uvicorn stops accepting connections, waits for in-flight requests up to `--timeout-graceful-shutdown`.
3. Lifespan `finally` runs: close httpx client, dispose engine, shut down SSE queues, flush telemetry.

Liveness that checks the DB turns a DB outage into a restart storm: keep DB checks in readiness only.

## 19. Performance

| Issue | Fix |
|---|---|
| blocking call in `async def` (requests, `time.sleep`, sync DB, heavy CPU) | async lib, `def` endpoint, or `run_in_threadpool` |
| new `httpx.AsyncClient` per request | one client from lifespan (connection pooling, TLS reuse) |
| returning big `dict`s with no model | declare return type: pydantic v2 serializes to JSON in Rust |
| huge JSON lists | paginate (§9) or stream NDJSON (§11) |
| N+1 queries | eager loading (`selectinload`): Databases and SQL guide |
| CPU-bound work (image resizing, PDF) | task queue (§10) or `ProcessPoolExecutor`/`InterpreterPoolExecutor` (Async and Concurrency guide) |
| slow cold start from heavy imports | 3.15 `lazy import` for rarely used modules |

```python
# routers/exports.py: reportlab is only loaded on the first PDF export request (3.15)
lazy import reportlab.pdfgen.canvas

from fastapi import APIRouter

router = APIRouter()
```

Declared return types are the fast path: pydantic serializes them straight to JSON bytes. `ORJSONResponse` (`default_response_class=ORJSONResponse`) only helps for raw dicts without a model. Recent FastAPI releases may deprecate it, so check your version's docs before adopting it.

Diagnose a live worker without restarting it (3.15):

```bash
python -m asyncio ps 4242                          # tasks of a running uvicorn worker
python -m asyncio pstree 4242                      # await tree: find what a stuck request is waiting on
python -m profiling.sampling attach --async-aware --flamegraph -o api.html 4242
python -m profiling.sampling attach --live 4242    # top-like view while you load-test
```

Load test with `oha`, `wrk`, or `locust` against `fastapi run` (not `fastapi dev`) with the production worker count.

## 20. Checklist

- [ ] App factory `create_app(settings)`; shared httpx client + DB engine created in lifespan, closed in `finally`
- [ ] Settings via pydantic-settings, `SecretStr` for secrets, `get_settings` as an overridable dependency
- [ ] Separate `XCreate` / `XUpdate` / `XOut` models; inputs `extra="forbid"`; PATCH uses `exclude_unset=True`
- [ ] Return type annotations on every endpoint (validation, filtering, docs)
- [ ] `Annotated` DI aliases (`SessionDep`, `CurrentUser`); yield deps clean up in `try/finally`
- [ ] No blocking calls in `async def`; sync libs in `def` endpoints or `run_in_threadpool`
- [ ] Services raise domain errors; handlers emit `application/problem+json`; no stack traces to clients
- [ ] JWT: pinned algorithm, `aud`/`exp` required, short TTL; scopes via `Security`; API keys compared with `hmac.compare_digest`
- [ ] Cursor pagination with `limit` capped and an index matching the sort
- [ ] `BackgroundTasks` only for best-effort work; anything important goes to a queue
- [ ] Uploads: size cap, generated filenames, chunked writes, proxy body limit
- [ ] Pure ASGI middleware for request id and timing; explicit CORS origins
- [ ] Docs/OpenAPI disabled or protected in prod; stable `operation_id`s; schema exported in CI
- [ ] Tests use `httpx.AsyncClient(transport=httpx.ASGITransport(app=app))`, `dependency_overrides`, and run lifespan
- [ ] `fastapi run` / uvicorn with `--proxy-headers --forwarded-allow-ips`, `root_path` under a prefix
- [ ] `/livez` (no deps) and `/readyz` (deps + shutdown flag); graceful-shutdown timeout below the orchestrator's
