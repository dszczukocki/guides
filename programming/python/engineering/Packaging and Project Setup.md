# Python 3 Packaging and Project Setup

Dec 24, 2026

Modern project workflow with uv and `pyproject.toml`: layout, dependencies, lockfiles, entry points, versioning, building, publishing, workspaces, Docker, CI. Goes deeper than Toolbox §12 and Scripting Guide §15.

## Contents

- [1. The stack](#1-the-stack)
- [2. Quickstart](#2-quickstart)
- [3. Layout](#3-layout)
- [4. pyproject.toml](#4-pyprojecttoml)
- [5. Dependencies day to day](#5-dependencies-day-to-day)
- [6. Lockfiles and reproducibility](#6-lockfiles-and-reproducibility)
- [7. Entry points and `python -m`](#7-entry-points-and-python--m)
- [8. Package data](#8-package-data)
- [9. Versioning](#9-versioning)
- [10. Build and inspect](#10-build-and-inspect)
- [11. Publish](#11-publish)
- [12. Workspaces (monorepo)](#12-workspaces-monorepo)
- [13. Scripts and tools](#13-scripts-and-tools)
- [14. Docker](#14-docker)
- [15. CI](#15-ci)
- [16. Without uv](#16-without-uv)
- [17. Cheat sheet](#17-cheat-sheet)

## 1. The stack

| Concern | Tool / standard |
|---|---|
| Python versions, venvs, deps, lock, run | `uv` |
| project metadata | `pyproject.toml` `[project]` (PEP 621) |
| dev-only deps | `[dependency-groups]` (PEP 735) |
| build backend | `uv_build`, `hatchling`, or `setuptools` |
| single-file scripts with deps | inline metadata (PEP 723) |
| lockfile | `uv.lock` (cross-platform); `pylock.toml` (PEP 751) for interop |
| publish | `uv publish` + PyPI trusted publishing |
| CLI tools | `uv tool install` / `uvx` |

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh      # or: brew install uv
uv self update
```

## 2. Quickstart

```bash
uv python install 3.15                # managed Python, no system Python needed
uv init --package logscan             # src layout + build backend + entry point
cd logscan
uv python pin 3.15                    # writes .python-version
uv add httpx "rich>=13"               # runtime deps -> [project.dependencies] + uv.lock
uv add --dev pytest ruff mypy         # -> [dependency-groups].dev
uv run logscan                        # syncs .venv automatically, then runs
uv run pytest
```

`uv run` always checks that `.venv` matches the lockfile before running, so you never need to activate the venv. To use it in your shell anyway: `source .venv/bin/activate`.

## 3. Layout

```text
logscan/
├── .python-version
├── pyproject.toml
├── uv.lock                 # commit it (apps AND libraries)
├── README.md
├── LICENSE
├── src/
│   └── logscan/
│       ├── __init__.py
│       ├── __main__.py     # python -m logscan
│       ├── cli.py
│       ├── py.typed        # ship type hints (PEP 561)
│       └── data/
│           └── patterns.toml
└── tests/
    └── test_cli.py
```

Why `src/`: tests run against the installed package, not whatever happens to be in the current directory. A missing file in the wheel then fails in CI, not in production.

## 4. pyproject.toml

```toml
[project]
name = "logscan"
version = "0.3.0"
description = "Scan log files for known error patterns"
readme = "README.md"
requires-python = ">=3.15"
license = "MIT"                              # SPDX expression (PEP 639)
license-files = ["LICENSE"]
authors = [{ name = "Your Name", email = "you@example.com" }]
keywords = ["logs", "cli"]
classifiers = [
    "Programming Language :: Python :: 3 :: Only",
    "Programming Language :: Python :: 3.15",
    "Typing :: Typed",
]
dependencies = [
    "httpx>=0.28,<1",
    "rich>=13",
]

[project.optional-dependencies]              # extras: pip install "logscan[yaml]"
yaml = ["pyyaml>=6"]
s3 = ["boto3>=1.35"]

[project.scripts]                            # console commands
logscan = "logscan.cli:main"

[project.entry-points."logscan.parsers"]     # plugin hook other packages can register into
nginx = "logscan.parsers.nginx:NginxParser"

[project.urls]
Homepage = "https://github.com/you/logscan"
Issues = "https://github.com/you/logscan/issues"
Changelog = "https://github.com/you/logscan/blob/main/CHANGELOG.md"

[dependency-groups]                          # never published, local/CI only
dev = ["pytest>=8", "pytest-cov", "ruff", "mypy"]
docs = ["mkdocs-material"]

[build-system]
requires = ["uv_build"]                      # `uv init` pins a compatible version range
build-backend = "uv_build"

[tool.uv]
default-groups = ["dev"]                     # groups installed by plain `uv sync`
```

Version specifiers:

```text
httpx>=0.28,<1        library: range, upper-bound only for known breaks
httpx~=0.28.1         compatible release: >=0.28.1, <0.29
httpx==0.28.1         exact: only in lockfiles, never in [project.dependencies]
tomli>=2; python_version < "3.11"         environment marker
pywin32; sys_platform == "win32"
mylib @ git+https://github.com/org/mylib@v1.2.0    direct reference (not allowed on PyPI)
```

## 5. Dependencies day to day

```bash
uv add "fastapi[standard]>=0.115"     # with extras
uv add --optional yaml pyyaml         # into an extra
uv add --group docs mkdocs-material   # into a named group
uv add --editable ../shared-lib       # local path dependency
uv add git+https://github.com/org/lib --tag v1.2.0
uv remove rich

uv tree                               # dependency tree
uv tree --outdated --depth 1          # what can be upgraded
uv lock --upgrade-package httpx       # bump one package in the lock
uv lock --upgrade                     # bump everything allowed by constraints

uv sync                               # install exactly the lock (removes extras not in it)
uv sync --all-extras --all-groups
uv sync --no-dev                      # production set
uv run --with ipython ipython         # temporary extra package, not added to project
```

Pin a source or index per package:

```toml
[tool.uv.sources]
torch = { index = "pytorch-cpu" }
shared-lib = { path = "../shared-lib", editable = true }
internal-sdk = { git = "https://github.com/org/internal-sdk", tag = "v2.1.0" }

[[tool.uv.index]]
name = "pytorch-cpu"
url = "https://download.pytorch.org/whl/cpu"
explicit = true                       # only used by packages that ask for it
```

## 6. Lockfiles and reproducibility

```bash
uv sync --locked       # CI: fail if uv.lock is out of date with pyproject.toml
uv sync --frozen       # Docker: install from uv.lock without checking pyproject
uv lock --check        # pre-commit: assert lock is current

# interop with tools that don't read uv.lock
uv export --format requirements-txt --no-dev --no-hashes > requirements.txt
uv export --format pylock.toml -o pylock.toml
```

```toml
[tool.uv]
exclude-newer = "2026-12-01T00:00:00Z"   # resolve as if it were this date: reproducible re-locks
```

Libraries: the lock pins your dev/CI environment only. Users resolve from `[project.dependencies]`, so keep those ranges wide.

## 7. Entry points and `python -m`

```python
# src/logscan/cli.py
import argparse
import sys
from collections.abc import Sequence
from importlib.metadata import version
from pathlib import Path

from logscan.patterns import load_patterns, scan

def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="logscan")
    parser.add_argument("files", nargs="+", type=Path)
    parser.add_argument("-V", "--version", action="version",
                        version=f"%(prog)s {version('logscan')}")
    args = parser.parse_args(argv)

    patterns = load_patterns()
    hits = 0
    for path in args.files:
        for lineno, name, line in scan(path, patterns):
            print(f"{path}:{lineno}: [{name}] {line}")
            hits += 1
    return 1 if hits else 0

# src/logscan/__main__.py
from logscan.cli import main
raise SystemExit(main())
```

The generated `logscan` script calls `sys.exit(main())`, so return an `int` exit code.

Discover plugins registered by other packages:

```python
from importlib.metadata import entry_points

def load_parsers() -> dict[str, type]:
    return {ep.name: ep.load() for ep in entry_points(group="logscan.parsers")}
```

Fast CLI startup with lazy imports (3.15, PEP 810): heavy modules load on first use, so `--help` and `--version` stay instant.

```python
# src/logscan/cli.py (top of module)
lazy import httpx                     # bound now, imported when first touched
lazy from rich.console import Console
# module level only: `lazy import` inside a function is a SyntaxError
```

```bash
python -X importtime -m logscan --version 2>&1 | sort -t'|' -k2 -n | tail   # find slow imports
```

## 8. Package data

```python
# src/logscan/patterns.py
import re
import tomllib
from collections.abc import Iterator
from importlib.resources import files
from pathlib import Path

def load_patterns() -> dict[str, re.Pattern[str]]:
    raw = files("logscan").joinpath("data/patterns.toml").read_text(encoding="utf-8")
    return {name: re.compile(rx) for name, rx in tomllib.loads(raw)["patterns"].items()}

def scan(path: Path, patterns: dict[str, re.Pattern[str]]) -> Iterator[tuple[int, str, str]]:
    with path.open(encoding="utf-8", errors="replace") as f:
        for lineno, line in enumerate(f, 1):
            for name, rx in patterns.items():
                if rx.search(line):
                    yield lineno, name, line.rstrip()
```

```toml
# src/logscan/data/patterns.toml
[patterns]
oom = 'OutOfMemoryError|Killed process \d+'
timeout = '(?i)timed? ?out'
traceback = '^Traceback \(most recent call last\)'
```

Use `importlib.resources`, never `Path(__file__).parent`. It works from wheels, zipapps, and frozen apps. Files inside the package directory are included by `uv_build` and `hatchling` by default.

3.15 runs in UTF-8 mode by default (PEP 686), so `open()` without `encoding=` is UTF-8 on every OS. Keep `encoding="utf-8"` anyway: linters flag a missing one (pylint W1514, ruff PLW1514), and it documents intent.

## 9. Versioning

Static version plus bump command:

```bash
uv version                    # show
uv version --bump minor       # 0.3.0 -> 0.4.0, rewrites pyproject.toml
uv version --bump patch --dry-run
```

Version from git tags (no version string in the repo):

```toml
[project]
name = "logscan"
dynamic = ["version"]

[build-system]
requires = ["hatchling", "hatch-vcs"]
build-backend = "hatchling.build"

[tool.hatch.version]
source = "vcs"                      # v1.4.0 tag -> 1.4.0; commits after -> 1.4.1.dev3+g1a2b3c

[tool.hatch.build.hooks.vcs]
version-file = "src/logscan/_version.py"
```

Read it at runtime:

```python
from importlib.metadata import PackageNotFoundError, version

try:
    __version__ = version("logscan")
except PackageNotFoundError:        # running from a source tree that isn't installed
    __version__ = "0.0.0+unknown"
```

## 10. Build and inspect

```bash
uv build                                  # dist/logscan-0.3.0.tar.gz + .whl
unzip -l dist/logscan-0.3.0-py3-none-any.whl
uvx twine check dist/*                    # README renders on PyPI, metadata valid
uvx check-wheel-contents dist/*.whl       # stray files, missing __init__, duplicates

# smoke test the wheel in a clean env, outside the source tree
uv run --isolated --no-project --with dist/logscan-0.3.0-py3-none-any.whl logscan --version
```

## 11. Publish

TestPyPI first:

```toml
[[tool.uv.index]]
name = "testpypi"
url = "https://test.pypi.org/simple/"
publish-url = "https://test.pypi.org/legacy/"
explicit = true
```

```bash
uv publish --index testpypi               # token via UV_PUBLISH_TOKEN or trusted publishing
uv run --with logscan --index https://test.pypi.org/simple/ --no-project logscan --version
```

Trusted publishing from GitHub Actions (no API tokens stored). Configure it on PyPI under *Publishing → add a new publisher*: repo, workflow `release.yml`, environment `pypi`.

```yaml
# .github/workflows/release.yml
name: release
on:
  push:
    tags: ["v*"]
jobs:
  publish:
    runs-on: ubuntu-latest
    environment: pypi
    permissions:
      id-token: write          # OIDC token for PyPI
      contents: read
    steps:
      - uses: actions/checkout@v5
        with:
          fetch-depth: 0       # needed by hatch-vcs to see tags
      - uses: astral-sh/setup-uv@v6
      - run: uv build
      - run: uv run --isolated --no-project --with dist/*.whl logscan --version
      - run: uv publish
```

## 12. Workspaces (monorepo)

```text
platform/
├── pyproject.toml            # workspace root
├── uv.lock                   # ONE lock for all members
└── packages/
    ├── core/pyproject.toml   # name = "platform-core"
    ├── api/pyproject.toml    # depends on platform-core
    └── worker/pyproject.toml
```

```toml
# platform/pyproject.toml
[project]
name = "platform"
version = "0.0.0"
requires-python = ">=3.15"
dependencies = ["platform-api", "platform-worker"]

[tool.uv.workspace]
members = ["packages/*"]

[tool.uv.sources]
platform-core = { workspace = true }
platform-api = { workspace = true }
platform-worker = { workspace = true }

# packages/api/pyproject.toml
[project]
name = "platform-api"
dependencies = ["platform-core", "fastapi>=0.115"]

[tool.uv.sources]
platform-core = { workspace = true }
```

```bash
uv sync --all-packages
uv run --package platform-api uvicorn platform_api.app:app --reload
uv build --package platform-core
```

## 13. Scripts and tools

Single-file script with its own dependencies (PEP 723):

```python
#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.15"
# dependencies = ["httpx>=0.28", "rich>=13"]
# ///
import httpx
from rich import print

r = httpx.get("https://pypi.org/pypi/uv/json", timeout=10)
print(f"[bold]uv[/] latest: {r.json()['info']['version']}")
```

```bash
chmod +x pypi_latest.py && ./pypi_latest.py   # uv builds a cached env on first run
uv add --script pypi_latest.py packaging      # edit the inline metadata
uv lock --script pypi_latest.py               # pypi_latest.py.lock for reproducibility
```

Global CLI tools in isolated envs:

```bash
uv tool install ruff                 # ~/.local/bin/ruff
uv tool install --editable .         # your own CLI, live-reloading from source
uv tool upgrade --all
uvx pyright src/                     # run once without installing (= uv tool run)
uvx --from 'httpie>=3' http GET https://httpbin.org/json
```

## 14. Docker

```dockerfile
# syntax=docker/dockerfile:1
FROM python:3.15-slim AS builder
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/     # pin a uv version tag in production
ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PYTHON_DOWNLOADS=0
WORKDIR /app

# 1) deps only: cached layer until uv.lock changes
RUN --mount=type=cache,target=/root/.cache/uv \
    --mount=type=bind,source=uv.lock,target=uv.lock \
    --mount=type=bind,source=pyproject.toml,target=pyproject.toml \
    uv sync --locked --no-install-project --no-dev

# 2) the project itself, installed non-editable into .venv
COPY . /app
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --locked --no-dev --no-editable

FROM python:3.15-slim
RUN groupadd --system app && useradd --system --gid app --no-create-home app
COPY --from=builder --chown=app:app /app/.venv /app/.venv
ENV PATH="/app/.venv/bin:$PATH" \
    PYTHONUNBUFFERED=1
USER app
ENTRYPOINT ["logscan"]
```

```text
# .dockerignore
.venv
.git
__pycache__
dist
.pytest_cache
.mypy_cache
.ruff_cache
```

The final image has the venv only: no uv, no source tree, no build tools.

## 15. CI

```yaml
# .github/workflows/ci.yml
name: ci
on: [push, pull_request]
jobs:
  lint:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v5
      - uses: astral-sh/setup-uv@v6
        with:
          enable-cache: true
      - run: uv sync --locked
      - run: uv run ruff format --check
      - run: uv run ruff check
      - run: uv run mypy

  test:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        resolution: ["highest", "lowest-direct"]   # test your lower bounds too
    steps:
      - uses: actions/checkout@v5
      - uses: astral-sh/setup-uv@v6               # Python version from .python-version (3.15)
        with:
          enable-cache: true
      - run: uv sync --resolution ${{ matrix.resolution }}
      - run: uv run pytest
```

`--resolution lowest-direct` installs the minimum version of each direct dependency, which catches `httpx>=0.20` when you actually need 0.27. It ignores the lock (no `--locked`) on purpose.

## 16. Without uv

```bash
python3 -m venv .venv
source .venv/bin/activate                  # Windows: .venv\Scripts\activate
python -m pip install -U pip
pip install -e ".[yaml]" --group dev       # pip 25.1+ supports --group (PEP 735)
python -m build                            # pip install build
python -m twine upload dist/*
pip freeze > requirements.lock             # crude lock; prefer pip-tools / uv export
```

## 17. Cheat sheet

```bash
uv init --package NAME      # new installable project (src layout, entry point)
uv init --lib NAME          # library with py.typed
uv init --script x.py       # PEP 723 script
uv add / remove PKG         # change deps + lock + sync
uv sync [--locked|--frozen] # install from lock
uv run CMD                  # run in project env
uv lock --upgrade-package P # bump one dep
uv tree --outdated          # what's stale
uv python install 3.15      # manage interpreters
uv python list              # installed + available
uv venv --python 3.15       # plain venv
uv pip install ...          # pip-compatible interface, fast
uv build && uv publish      # ship
uv tool install / uvx       # CLI tools
uv cache prune --ci         # shrink cache before saving it in CI
```
