# Python 3 CLI and TUI Apps

Dec 24, 2026

Polished command-line and terminal UI apps: advanced argparse, Typer, config precedence, Rich, output hygiene, Textual, and testing. Goes deeper than Scripting Guide §6 and Toolbox §11.

## Contents

- [1. Pick the tool](#1-pick-the-tool)
- [2. argparse, advanced](#2-argparse-advanced)
- [3. Typer basics](#3-typer-basics)
- [4. Typer: subcommands, global options, exit, prompts](#4-typer-subcommands-global-options-exit-prompts)
- [5. Click, briefly](#5-click-briefly)
- [6. Config precedence](#6-config-precedence)
- [7. Rich essentials](#7-rich-essentials)
- [8. Rich: progress, spinner, Live](#8-rich-progress-spinner-live)
- [9. Output hygiene](#9-output-hygiene)
- [10. Interactive prompts](#10-interactive-prompts)
- [11. Shell completion](#11-shell-completion)
- [12. Textual TUI](#12-textual-tui)
- [13. Textual workers](#13-textual-workers)
- [14. Testing](#14-testing)
- [15. End-to-end: `logscan`](#15-end-to-end-logscan)
- [16. Startup speed with `lazy import`](#16-startup-speed-with-lazy-import)
- [17. Cheat sheet](#17-cheat-sheet)

## 1. Pick the tool

| Need | Use | Notes |
|---|---|---|
| zero dependencies, one-off tool | `argparse` | stdlib; fine up to ~10 options |
| many subcommands, type-driven, completion | **Typer** | built on Click; params come from type hints |
| custom parameter types, plugin groups | Click | Typer exposes the Click object via `typer.main.get_command(app)` |
| pretty output (tables, progress, logs) | Rich | works with all of the above |
| prompts with arrow-key selection | questionary / `rich.prompt` | §10 |
| full-screen interactive UI | Textual | §12 |

Third-party packages in this guide: `typer`, `rich`, `textual`, `platformdirs` (optional). Typer/Rich/Textual snippets are written against current releases; check `--help` / docs when upgrading, since these APIs move faster than the stdlib.

```bash
uv add typer rich textual platformdirs
uv add --dev pytest pytest-asyncio
```

## 2. argparse, advanced

Verified on 3.15: `suggest_on_error=True` (typo hints, default on) and `color=True` (colored help, default on) are real `ArgumentParser` parameters.

```python
import argparse
from datetime import datetime
from pathlib import Path

def iso_datetime(s: str) -> datetime:
    try:
        return datetime.fromisoformat(s)
    except ValueError:
        raise argparse.ArgumentTypeError(f"not an ISO date: {s!r}") from None

# parents=: shared options without add_help clash
common = argparse.ArgumentParser(add_help=False)
common.add_argument("-v", "--verbose", action="count", default=0)       # -vv -> 2
common.add_argument("--color", choices=["auto", "always", "never"], default="auto")

parser = argparse.ArgumentParser(
    prog="logscan",
    parents=[common],
    fromfile_prefix_chars="@",          # logscan @args.txt  (one arg per line)
    suggest_on_error=True,              # 3.14+: "maybe you meant 'scan'?"
    color=True,                         # 3.14+: colored help/errors (honors NO_COLOR)
)
sub = parser.add_subparsers(dest="cmd", required=True, metavar="COMMAND")

scan = sub.add_parser("scan", aliases=["s"], parents=[common], help="scan log files")
scan.add_argument("files", nargs="+", type=Path)                         # 1..n
scan.add_argument("--since", type=iso_datetime)
scan.add_argument("--level", choices=["DEBUG", "INFO", "WARNING", "ERROR"], default="INFO")
scan.add_argument("--top", type=int, nargs="?", const=10, default=None,  # --top | --top 5 | absent
                  help="show N most common messages (default 10)")
scan.add_argument("--follow", action=argparse.BooleanOptionalAction, default=False)  # --follow/--no-follow
fmt = scan.add_mutually_exclusive_group()
fmt.add_argument("--json", dest="fmt", action="store_const", const="json")
fmt.add_argument("--csv", dest="fmt", action="store_const", const="csv")
scan.set_defaults(fmt="table")
```

Dispatch with `set_defaults(func=...)` instead of an `if/elif` chain:

```python
import sys
from collections.abc import Callable, Sequence

def cmd_scan(ns: argparse.Namespace) -> int:
    print(f"scanning {len(ns.files)} files at {ns.level}+ as {ns.fmt}")
    return 0

def cmd_version(ns: argparse.Namespace) -> int:
    print("logscan 1.0")
    return 0

scan.set_defaults(func=cmd_scan)
sub.add_parser("version").set_defaults(func=cmd_version)

def main(argv: Sequence[str] | None = None) -> int:
    ns = parser.parse_args(argv)
    func: Callable[[argparse.Namespace], int] = ns.func
    return func(ns)

if __name__ == "__main__":
    sys.exit(main())
```

| Feature | Detail |
|---|---|
| `nargs="?"` + `const=` | optional value flag: bare `--top` uses `const` |
| `nargs="*"` / `"+"` / `argparse.REMAINDER` | `REMAINDER` for wrapper tools (`tool run -- cmd args`) |
| `type=` | any callable `str -> T`; raise `ArgumentTypeError` for a clean message |
| `choices=` | validated and shown in help; typo suggestions via `suggest_on_error` |
| `BooleanOptionalAction` | generates `--flag` / `--no-flag` |
| `parents=[...]` | share options; parent needs `add_help=False` |
| `parse_known_args()` | returns `(ns, leftovers)` for forwarding to another tool |
| `exit_on_error=False` | raise `ArgumentError` instead of exiting (embedding/tests) |

## 3. Typer basics

Typer reads signatures: `Annotated[T, typer.Option(...)]` for flags, `typer.Argument(...)` for positionals. A parameter with a default is an option; without one it is a required argument.

```python
from enum import StrEnum
from pathlib import Path
from typing import Annotated

import typer

app = typer.Typer(no_args_is_help=True, help="Scan and summarize log files.")

class Level(StrEnum):             # enum -> validated choices in --help and completion
    debug = "DEBUG"
    info = "INFO"
    warning = "WARNING"
    error = "ERROR"

@app.command()
def scan(
    files: Annotated[list[Path], typer.Argument(exists=True, dir_okay=False, readable=True,
                                               help="Log files to scan.")],
    level: Annotated[Level, typer.Option("--level", "-l", help="Minimum level.")] = Level.info,
    top: Annotated[int, typer.Option(min=1, max=100, help="Top N messages.")] = 10,
    as_json: Annotated[bool, typer.Option("--json", help="Machine-readable output.")] = False,
    token: Annotated[str | None, typer.Option(envvar="LOGSCAN_TOKEN", hidden=True)] = None,
) -> None:
    """Scan FILES and print a level summary."""
    ...

if __name__ == "__main__":
    app()
```

| Typer feature | Form |
|---|---|
| bool flag | `bool` option -> `--flag/--no-flag` automatically; rename with `typer.Option("--json")` |
| env var fallback | `typer.Option(envvar="X")` (CLI still wins) |
| multiple values | `list[str]` option -> `--tag a --tag b` |
| path validation | `typer.Argument(exists=True, file_okay=True, dir_okay=False, readable=True)` |
| numeric bounds | `min=`, `max=`, `clamp=True` |
| custom parser | `typer.Option(parser=my_func)` (`str -> T`) |
| help panels | `rich_help_panel="Advanced"` on an option or command |
| `no_args_is_help=True` | print help instead of a missing-argument error |

## 4. Typer: subcommands, global options, exit, prompts

```python
from typing import Annotated

import typer

app = typer.Typer(no_args_is_help=True)
cfg_app = typer.Typer(help="Manage configuration.", no_args_is_help=True)
app.add_typer(cfg_app, name="config")                       # logscan config show|set

@app.callback()
def main(
    ctx: typer.Context,
    verbose: Annotated[int, typer.Option("--verbose", "-v", count=True)] = 0,
    no_color: Annotated[bool, typer.Option("--no-color", envvar="NO_COLOR")] = False,
) -> None:
    """Global options go on the callback; share state through ctx.obj."""
    ctx.obj = {"verbose": verbose, "color": not no_color}

@cfg_app.command("show")
def config_show(ctx: typer.Context) -> None:
    typer.echo(f"verbose={ctx.obj['verbose']}")

@app.command()
def purge(
    ctx: typer.Context,
    path: Annotated[str, typer.Argument()],
    yes: Annotated[bool, typer.Option("--yes", "-y", help="Skip confirmation.")] = False,
    dry_run: Annotated[bool, typer.Option("--dry-run")] = False,
) -> None:
    if not yes and not typer.confirm(f"Delete everything under {path}?", default=False):
        raise typer.Abort()                                  # prints "Aborted!", exit 1
    if dry_run:
        typer.echo("would delete ...", err=True)
        raise typer.Exit(code=0)
    name = typer.prompt("Type the directory name to confirm")   # str by default
    if name != path:
        typer.secho("name mismatch", fg=typer.colors.RED, err=True)
        raise typer.Exit(code=2)                             # clean exit, no traceback
```

- `typer.Exit(code)` ends the command without a traceback; `typer.Abort()` is for user-cancel.
- `typer.prompt(..., hide_input=True)` for secrets; `typer.prompt(..., type=int)` converts.
- Option callbacks validate/transform: `typer.Option(callback=fn)` where `fn(value) -> value` raises `typer.BadParameter("...")`.
- Command order in `--help` follows definition order.

## 5. Click, briefly

Typer commands are Click commands; drop to Click for custom param types, command chaining, or lazy-loaded command groups.

```python
import click
import typer
from typer.main import get_command

app = typer.Typer()

@click.command()
@click.option("--count", default=1, show_default=True)
@click.argument("name")
def hello(count: int, name: str) -> None:
    for _ in range(count):
        click.echo(f"hello {name}")

click_cmd = get_command(app)       # Typer app -> click.Group (to mount into a Click app)
```

Prefer Typer for new apps; Click's decorator style is equivalent but untyped.

## 6. Config precedence

CLI flag > environment variable > config file > built-in default. Keep it one pure function so it is trivially testable.

```python
import os
import tomllib
from dataclasses import dataclass, fields, replace
from pathlib import Path
from typing import Any

APP = "logscan"

def config_path(app: str = APP) -> Path:
    base = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    return base / app / "config.toml"          # or platformdirs.user_config_path(app) / "config.toml"

@dataclass(slots=True, frozen=True)
class Settings:
    host: str = "localhost"
    port: int = 8080
    verbose: bool = False

def load_file(path: Path) -> dict[str, Any]:
    try:
        with path.open("rb") as f:             # tomllib requires binary mode
            return tomllib.load(f)
    except FileNotFoundError:
        return {}                              # a missing file is normal; a corrupt one should raise

def _bool(s: str) -> bool:
    return s.strip().lower() in {"1", "true", "yes", "on"}

def load_env(prefix: str = "LOGSCAN_") -> dict[str, Any]:
    conv: dict[str, Any] = {"host": str, "port": int, "verbose": _bool}
    return {k: c(os.environ[prefix + k.upper()]) for k, c in conv.items()
            if prefix + k.upper() in os.environ}

def resolve(cli: dict[str, Any], env: dict[str, Any], file: dict[str, Any]) -> Settings:
    known = {f.name for f in fields(Settings)}
    merged: dict[str, Any] = {}
    for layer in (file, env, cli):             # lowest priority first; later wins
        merged |= {k: v for k, v in layer.items() if k in known and v is not None}
    return replace(Settings(), **merged)       # None in CLI layer = "flag not given"
```

Use `default=None` (not the real default) for CLI options so "not given" is distinguishable:

```python
import argparse

p = argparse.ArgumentParser()
p.add_argument("--host")
p.add_argument("--port", type=int)
p.add_argument("--verbose", action=argparse.BooleanOptionalAction, default=None)
ns = p.parse_args()
settings = resolve(vars(ns), load_env(), load_file(config_path()))
```

Tested behavior: file `host="filehost", port=1`, env `LOGSCAN_PORT=2`, flag `--host clihost` -> `host=clihost, port=2`.

In Typer use `None` defaults the same way (`port: int | None = None`). Secrets: env or keyring, never in the config file or argv (visible in `ps`); see Toolbox §10.

## 7. Rich essentials

```python
from rich.console import Console
from rich.table import Table

out = Console()                      # data/results -> stdout
err = Console(stderr=True)           # progress, status, diagnostics -> stderr

err.print("[bold green]ok[/] scanned [cyan]12[/] files")     # markup
err.print("[red]error:[/] cannot read [bold]app.log[/]")
out.print_json(data={"errors": 3})                           # pretty JSON (not for pipes: see §9)

table = Table(title="Levels", header_style="bold magenta", show_lines=False)
table.add_column("Level", style="cyan", no_wrap=True)
table.add_column("Count", justify="right")
for level, n in {"INFO": 120, "ERROR": 3}.items():
    table.add_row(level, str(n))
out.print(table)

from rich.markup import escape
err.print(f"user input: {escape(user_text)}")                # escape untrusted text containing [brackets]
```

Rich honors `NO_COLOR`, strips styling when stdout is not a TTY, and `Console(width=...)` is auto-detected.

Pretty tracebacks and logging:

```python
import logging
from rich.logging import RichHandler
from rich.traceback import install

install(show_locals=False, suppress=[])       # replace sys.excepthook; show_locals can leak secrets

logging.basicConfig(
    level="INFO",
    format="%(message)s",
    datefmt="[%X]",
    handlers=[RichHandler(console=err, rich_tracebacks=True, markup=False, show_path=False)],
)
log = logging.getLogger("logscan")
log.info("starting")                           # goes to stderr, colored on TTY
```

## 8. Rich: progress, spinner, Live

```python
import time
from rich.console import Console
from rich.live import Live
from rich.progress import (BarColumn, MofNCompleteColumn, Progress, SpinnerColumn,
                           TaskProgressColumn, TextColumn, TimeRemainingColumn, track)
from rich.table import Table

err = Console(stderr=True)

# single loop
for path in track(paths, description="Scanning", console=err):
    ...

# multiple concurrent tasks
with Progress(
    SpinnerColumn(),
    TextColumn("[bold]{task.description}"),
    BarColumn(),
    TaskProgressColumn(),
    MofNCompleteColumn(),
    TimeRemainingColumn(),
    console=err,
    transient=True,                  # clear the bars when finished
) as progress:
    dl = progress.add_task("download", total=100)
    parse = progress.add_task("parse", total=None)       # None = indeterminate pulse
    while not progress.finished:
        progress.update(dl, advance=5)
        time.sleep(0.05)
        if progress.tasks[0].finished:
            progress.update(parse, total=1, completed=1)

# unknown duration: spinner
with err.status("Resolving dependencies...", spinner="dots"):
    time.sleep(1)

# live-updating table (tail -f style)
def render(stats: dict[str, int]) -> Table:
    t = Table()
    t.add_column("Level"); t.add_column("Count", justify="right")
    for k, v in stats.items():
        t.add_row(k, str(v))
    return t

stats = {"INFO": 0, "ERROR": 0}
with Live(render(stats), console=err, refresh_per_second=8) as live:
    for _ in range(50):
        stats["INFO"] += 1
        live.update(render(stats))
        time.sleep(0.05)
```

Wrap file reads: `with progress.wrap_file(f, total=size, description="read") as wf:`. Never mix `print()` into an active `Progress`/`Live`; use `progress.console.print(...)`.

## 9. Output hygiene

Rules: **stdout = data**, **stderr = everything for humans** (progress, logs, warnings, prompts). Then `tool | jq` and `tool > out.txt` just work.

```python
import json
import os
import sys
from typing import IO, Any

def use_color(stream: IO[str] = sys.stdout) -> bool:
    if os.environ.get("NO_COLOR"):                       # no-color.org: any non-empty value
        return False
    if os.environ.get("FORCE_COLOR"):
        return True
    return stream.isatty() and os.environ.get("TERM") != "dumb"

def emit(data: list[dict[str, Any]], *, as_json: bool) -> None:
    if as_json or not sys.stdout.isatty():               # piped -> machine format
        json.dump(data, sys.stdout, ensure_ascii=False, separators=(",", ":"))
        sys.stdout.write("\n")
    else:
        for row in data:                                 # human format (or a Rich table)
            print(*row.values(), sep="\t")
```

Tested: `NO_COLOR=1` -> color off; piped stdout -> `isatty()` is `False`.

Exit codes:

| Code | Meaning |
|---|---|
| 0 | success |
| 1 | generic failure (also what an uncaught exception gives) |
| 2 | usage error (argparse/Click use this) |
| 130 | killed by Ctrl-C (128 + SIGINT) |
| 141 | broken pipe (128 + SIGPIPE) |
| domain codes | e.g. `grep`-style: 1 = "no matches"; document them in `--help` epilog |

Entry point with SIGINT and broken-pipe handling (verified with `| head -2`):

```python
import os
import sys

def run() -> int:
    try:
        rc = main()
        sys.stdout.flush()                  # surfaces BrokenPipeError here, not at interpreter shutdown
        return rc
    except KeyboardInterrupt:
        print(file=sys.stderr)              # newline after ^C
        return 130
    except BrokenPipeError:
        # `tool | head`: point stdout at /dev/null so the shutdown flush stays quiet
        os.dup2(os.open(os.devnull, os.O_WRONLY), sys.stdout.fileno())
        return 141

if __name__ == "__main__":
    sys.exit(run())
```

Other hygiene:
- Errors: one line to stderr (`logscan: error: cannot read x.log`), traceback only with `-v`/`--debug`.
- Never prompt when `not sys.stdin.isatty()`; fail with a message telling which flag to pass (`--yes`).
- Stream results line by line (NDJSON) for long runs; do not buffer everything before printing.
- `--quiet` silences stderr chatter; `--json` must never mix human text into stdout.
- Respect `NO_COLOR`, `TERM=dumb`, and `COLUMNS`; use `shutil.get_terminal_size()` if you format manually.

## 10. Interactive prompts

```python
from rich.prompt import Confirm, IntPrompt, Prompt

name = Prompt.ask("Project name", default="demo")
env = Prompt.ask("Environment", choices=["dev", "staging", "prod"], default="dev")
workers = IntPrompt.ask("Workers", default=4)
if env == "prod" and not Confirm.ask("[red]Deploy to prod?[/]", default=False):
    raise SystemExit(1)
secret = Prompt.ask("Token", password=True)         # no echo
```

For arrow-key menus, checkboxes, and path autocompletion use `questionary` (`questionary.select("Pick", choices=[...]).ask()` returns `None` on Ctrl-C). Always provide a flag equivalent for every prompt so the tool stays scriptable.

## 11. Shell completion

- Typer: every app gets `--install-completion` and `--show-completion` (bash, zsh, fish, PowerShell) once installed as a command (§15). Disable with `typer.Typer(add_completion=False)`.
- Enums, `Path`, and `choices` complete automatically. Dynamic values: `typer.Option(autocompletion=func)` where `func(incomplete: str) -> list[str]` (or an iterable of strings).
- argparse: `argcomplete` (`# PYTHON_ARGCOMPLETE_OK` marker in the script, `argcomplete.autocomplete(parser)` before `parse_args`, then `eval "$(register-python-argcomplete logscan)"`).

## 12. Textual TUI

```python
from textual import on
from textual.app import App, ComposeResult
from textual.binding import Binding
from textual.containers import Horizontal
from textual.reactive import reactive
from textual.widgets import DataTable, Footer, Header, Input, Log, Static

class StatsBar(Static):
    count: reactive[int] = reactive(0)                   # assigning triggers watch_ + refresh

    def watch_count(self, value: int) -> None:           # called on every change
        self.update(f"{value} entries")

class LogViewer(App[None]):
    TITLE = "logscan"
    CSS = """
    Screen { layout: vertical; }
    #filter { dock: top; margin: 0 1; }
    #body { height: 1fr; }
    DataTable { width: 2fr; }
    Log { width: 1fr; border: round $primary; }
    StatsBar { dock: bottom; height: 1; background: $boost; padding: 0 1; }
    """
    # CSS_PATH = "logviewer.tcss"                        # external stylesheet; hot-reloads with `textual run --dev`
    BINDINGS = [
        Binding("q", "quit", "Quit"),
        Binding("r", "reload", "Reload"),
        Binding("/", "focus_filter", "Filter", show=True),
    ]

    def __init__(self, entries: list[tuple[str, str, str]]) -> None:
        super().__init__()
        self.entries = entries
        self.needle = ""

    def compose(self) -> ComposeResult:
        yield Header()
        yield Input(placeholder="filter...", id="filter")
        with Horizontal(id="body"):
            yield DataTable(cursor_type="row", zebra_stripes=True)
            yield Log(highlight=True)
        yield StatsBar()
        yield Footer()

    def on_mount(self) -> None:
        table = self.query_one(DataTable)
        table.add_columns("Time", "Level", "Message")
        self.refresh_table()

    def refresh_table(self) -> None:
        table = self.query_one(DataTable)
        table.clear()
        rows = [e for e in self.entries if self.needle.lower() in " ".join(e).lower()]
        table.add_rows(rows)
        self.query_one(StatsBar).count = len(rows)

    @on(Input.Changed, "#filter")                        # selector-scoped handler
    def filter_changed(self, event: Input.Changed) -> None:
        self.needle = event.value
        self.refresh_table()

    @on(DataTable.RowSelected)
    def show_detail(self, event: DataTable.RowSelected) -> None:
        log = self.query_one(Log)
        log.clear()
        log.write_line(" | ".join(map(str, event.data_table.get_row(event.row_key))))

    def action_focus_filter(self) -> None:
        self.query_one("#filter", Input).focus()

    def action_reload(self) -> None:
        self.notify("reloading...")

if __name__ == "__main__":
    LogViewer([("10:00:00", "INFO", "start"), ("10:00:01", "ERROR", "boom")]).run()
```

The first focusable widget (here the `Input`) gets focus on start, and a focused `Input` swallows printable keys. So `/` and `q` only act as bindings once focus is elsewhere (Tab to the table). For bindings that must always work, use non-printable keys (`ctrl+q`, `escape`) or `Binding(..., priority=True)`.

Dev loop: `textual run --dev logviewer.py` (live CSS reload), `textual console` in a second terminal receives `self.log(...)` / `print` output (stdout is owned by the UI).

| Concept | Rule |
|---|---|
| `compose()` | yield widgets; containers via `with` |
| `reactive` | `watch_<attr>(self, new)` / `validate_<attr>` / `compute_<attr>` |
| messages | handler `on_<widget>_<message>` or `@on(Message, "selector")` |
| actions | `Binding("q", "quit", ...)` calls `action_quit` |
| query | `self.query_one(Type)`, `self.query_one("#id", Type)`, `self.query(".cls")` |
| CSS units | `1fr` share of free space, `%`, cells; `dock`, `layout: horizontal/grid` |

## 13. Textual workers

Never block the UI thread. `@work` runs a coroutine as a worker task, or a function in a thread with `thread=True`.

```python
import asyncio
from pathlib import Path

from textual import work
from textual.app import App, ComposeResult
from textual.widgets import Footer, Log

class Tail(App[None]):
    BINDINGS = [("q", "quit", "Quit")]

    def __init__(self, path: Path) -> None:
        super().__init__()
        self.path = path

    def compose(self) -> ComposeResult:
        yield Log()
        yield Footer()

    def on_mount(self) -> None:
        self.follow()

    @work(exclusive=True)                                 # async worker; new call cancels the previous one
    async def follow(self) -> None:
        log = self.query_one(Log)
        with self.path.open(encoding="utf-8", errors="replace") as f:
            f.seek(0, 2)
            while True:
                if line := f.readline():
                    log.write_line(line.rstrip("\n"))
                else:
                    await asyncio.sleep(0.2)

    @work(thread=True)                                    # blocking I/O (requests, subprocess, sqlite)
    def load_remote(self, url: str) -> None:
        data = fetch_blocking(url)                        # your blocking call
        self.call_from_thread(self.query_one(Log).write_line, data)   # UI calls from a thread
```

Workers are cancelled automatically when their widget/app is removed. In thread workers check `get_current_worker().is_cancelled` in loops.

## 14. Testing

Typer: `CliRunner` invokes the app in-process; assert on exit code and output.

```python
import json
from pathlib import Path

from typer.testing import CliRunner

from logscan.cli import app

runner = CliRunner()

def test_scan_json(tmp_path: Path) -> None:
    log = tmp_path / "a.log"
    log.write_text("2026-12-24T10:00:00 ERROR boom\n", encoding="utf-8")
    result = runner.invoke(app, ["scan", str(log), "--json"])
    assert result.exit_code == 0, result.output
    assert json.loads(result.stdout)["ERROR"] == 1        # stdout must be pure JSON

def test_missing_file() -> None:
    result = runner.invoke(app, ["scan", "/nope.log"])
    assert result.exit_code == 2                          # Typer/Click usage error

def test_fail_on_error_exit_code(tmp_path: Path) -> None:
    log = tmp_path / "a.log"
    log.write_text("2026-12-24T10:00:00 ERROR boom\n", encoding="utf-8")
    result = runner.invoke(app, ["scan", str(log), "--fail-on-error"])
    assert result.exit_code == 1

# prompts: runner.invoke(app, ["purge", "/tmp/x"], input="y\nx\n") feeds stdin line by line
```

Textual: drive the real app headlessly with `run_test()` and the pilot.

```python
import pytest
from textual.widgets import DataTable

from logscan.tui import LogViewer

@pytest.mark.asyncio                                      # or anyio / asyncio_mode = "auto"
async def test_filter_narrows_rows() -> None:
    app = LogViewer([("10:00", "INFO", "start"), ("10:01", "ERROR", "boom")])
    async with app.run_test(size=(100, 30)) as pilot:    # app exits when the block ends
        table = app.query_one(DataTable)
        assert table.row_count == 2
        await pilot.click("#filter")                      # focus the filter explicitly
        await pilot.press(*"boom")                        # one key per character
        await pilot.pause()                               # let messages settle
        assert table.row_count == 1
```

- stdlib `argparse` apps: keep `main(argv) -> int` and use `capsys`; see Testing Guide §9.
- Test `resolve()` (§6) as a pure function; no filesystem needed.
- Textual snapshot testing exists as the `pytest-textual-snapshot` plugin (`snap_compare(app_path)`).

## 15. End-to-end: `logscan`

Layout: pure core (no I/O framework), thin CLI, optional TUI imported only when asked.

```text
logscan/
  pyproject.toml
  src/logscan/
    __init__.py
    core.py       # parsing + stats (stdlib only, fully testable)
    cli.py        # Typer app
    tui.py        # Textual app (optional extra)
```

`core.py` (run and verified):

```python
import re
from collections import Counter
from collections.abc import Iterable, Iterator
from dataclasses import dataclass
from pathlib import Path

LINE = re.compile(r"^(?P<ts>\S+)\s+(?P<level>DEBUG|INFO|WARNING|ERROR|CRITICAL)\s+(?P<msg>.*)$")
LEVELS = ("DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL")

@dataclass(slots=True, frozen=True)
class Entry:
    ts: str
    level: str
    msg: str

def parse(lines: Iterable[str]) -> Iterator[Entry]:
    for line in lines:
        if m := LINE.match(line.rstrip("\n")):
            yield Entry(**m.groupdict())

def read(path: Path) -> Iterator[Entry]:
    with path.open(encoding="utf-8", errors="replace") as f:
        yield from parse(f)

def at_least(entries: Iterable[Entry], level: str) -> Iterator[Entry]:
    floor = LEVELS.index(level)
    return (e for e in entries if LEVELS.index(e.level) >= floor)

def summarize(entries: Iterable[Entry]) -> Counter[str]:
    return Counter(e.level for e in entries)
```

`cli.py`: heavy imports (`rich`, `textual`) are lazy, so `logscan --version` and completion stay fast.

```python
import json
import sys
from enum import StrEnum
from pathlib import Path
from typing import Annotated

import typer

from . import core

lazy from rich.console import Console          # 3.15: bound on first use (module level only)
lazy from rich.table import Table

app = typer.Typer(no_args_is_help=True, help="Scan and explore log files.")

class Level(StrEnum):
    debug = "DEBUG"
    info = "INFO"
    warning = "WARNING"
    error = "ERROR"
    critical = "CRITICAL"

Files = Annotated[list[Path], typer.Argument(exists=True, dir_okay=False, readable=True)]

@app.callback()
def main(ctx: typer.Context, quiet: Annotated[bool, typer.Option("--quiet", "-q")] = False) -> None:
    ctx.obj = Console(stderr=True, quiet=quiet)         # human chatter -> stderr

@app.command()
def scan(
    ctx: typer.Context,
    files: Files,
    level: Annotated[Level, typer.Option("--level", "-l")] = Level.info,
    as_json: Annotated[bool, typer.Option("--json")] = False,
    fail_on_error: Annotated[bool, typer.Option(help="Exit 1 if any ERROR+ found.")] = False,
) -> None:
    """Count entries per level."""
    err: Console = ctx.obj
    entries = [e for f in files for e in core.at_least(core.read(f), level.value)]
    counts = core.summarize(entries)
    if as_json or not sys.stdout.isatty():
        typer.echo(json.dumps(counts))                  # stdout: data only
    else:
        table = Table("Level", "Count")
        for lv in core.LEVELS:
            if counts[lv]:
                table.add_row(lv, str(counts[lv]))
        Console().print(table)
    err.print(f"[dim]{len(entries)} entries from {len(files)} files[/]")
    if fail_on_error and (counts["ERROR"] or counts["CRITICAL"]):
        raise typer.Exit(1)

@app.command()
def tui(files: Files) -> None:
    """Interactive viewer."""
    from .tui import LogViewer                          # imported only for this command
    rows = [(e.ts, e.level, e.msg) for f in files for e in core.read(f)]
    LogViewer(rows).run()

```

No custom entry-point wrapper needed: Click (under Typer) already turns Ctrl-C into `Aborted!` with exit 1, and silences broken pipes (`| head`) with exit 1. Use the §9 `run()` wrapper only for plain argparse tools.

Usage:

```bash
logscan scan app.log --level warning              # table on a TTY
logscan scan app.log | jq .                       # auto JSON when piped
logscan scan *.log --fail-on-error -q || notify   # CI gate
logscan tui app.log
```

Packaging (details in Packaging and Project Setup guide):

```toml
[project]
name = "logscan"
version = "0.1.0"
requires-python = ">=3.15"
dependencies = ["typer>=0.15", "rich>=14"]
[project.optional-dependencies]
tui = ["textual>=3"]
[project.scripts]
logscan = "logscan.cli:app"
[build-system]
requires = ["hatchling"]
build-backend = "hatchling.build"
```

```bash
uv tool install .                 # isolated, on PATH; then: logscan --install-completion
uv tool install ".[tui]"
uvx --from . logscan scan a.log   # one-off run
```

Single-file alternative: PEP 723 header (`# /// script` with `dependencies = ["typer"]`) and `uv run logscan.py`; see Packaging guide.

## 16. Startup speed with `lazy import`

CLI latency is mostly import time; `--help` and completion should not import Rich or Textual. In 3.15 a `lazy` import is bound immediately but the module loads on first attribute access (module level only, `SyntaxError` inside functions).

```python
import sys

lazy import json
lazy from pathlib import Path

print("json" in sys.modules)      # False: nothing loaded yet
json.dumps({})                    # first use triggers the real import
print("json" in sys.modules)      # True
```

| Approach | Use when |
|---|---|
| `lazy import x` | module-level, used in some code paths; keeps normal import style |
| import inside function | pre-3.15 code, or per-command heavy deps (`tui` above) |
| `python -X importtime -c "import logscan.cli"` | find the slow imports (output on stderr, µs per module) |

Measure first: `hyperfine 'logscan --help'`. Lazy imports defer import-time errors and side effects to first use, so keep CI running a smoke test that touches each lazy module.

## 17. Cheat sheet

| Task | Code |
|---|---|
| subcommand dispatch | `sub.add_parser("x").set_defaults(func=f)`; `ns.func(ns)` |
| exclusive flags | `p.add_mutually_exclusive_group()` |
| `--x/--no-x` | `action=argparse.BooleanOptionalAction` |
| shared options | `parents=[common]` with `add_help=False` |
| args from file | `fromfile_prefix_chars="@"` |
| typo hint / color | `suggest_on_error=True`, `color=True` (3.14+, on by default) |
| Typer option | `Annotated[T, typer.Option("--x", "-x", envvar="X")] = default` |
| Typer subapp | `app.add_typer(sub, name="sub")` |
| global options | `@app.callback()` + `ctx.obj` |
| exit cleanly | `raise typer.Exit(code)`; cancel: `typer.Abort()` |
| config precedence | CLI > env > TOML file (`tomllib`, XDG) > defaults; CLI default `None` |
| data vs messages | stdout = data, stderr = humans (`Console(stderr=True)`) |
| machine output | `--json`; auto when `not sys.stdout.isatty()` |
| colors | honor `NO_COLOR`, `FORCE_COLOR`, `TERM=dumb`, `isatty()` |
| signals | `KeyboardInterrupt` -> 130; `BrokenPipeError` -> `dup2(devnull)` + 141 |
| progress | `track()` / `Progress(...)`; spinner `console.status()`; live `Live` |
| logging | `RichHandler(console=err, rich_tracebacks=True)` |
| TUI | `compose()` + `reactive` + `Binding` + `@work` |
| test CLI | `CliRunner().invoke(app, args)`; `result.exit_code`, `.stdout` |
| test TUI | `async with app.run_test() as pilot: await pilot.press(...)` |
| install | `[project.scripts]` + `uv tool install .` |
| fast startup | `lazy import` for heavy modules; `-X importtime` |

Checklist:
- [ ] every prompt has a flag equivalent; no prompts when stdin is not a TTY
- [ ] stdout holds only data; `--json` output is valid JSON
- [ ] errors are one line on stderr, nonzero exit code, traceback only with `--debug`
- [ ] Ctrl-C and `| head` exit quietly
- [ ] `NO_COLOR` respected; works with `TERM=dumb`
- [ ] `--help` runs without importing heavy dependencies
- [ ] config precedence covered by a unit test
- [ ] secrets never in argv or the config file
