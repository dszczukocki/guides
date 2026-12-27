# Python 3 Scripting Guide

Oct 4, 2026

## Contents

- [1. Script basics](#1-script-basics)
- [2. Strings & f-strings](#2-strings--f-strings)
- [3. Collections](#3-collections)
- [4. Control flow & functions](#4-control-flow--functions)
- [5. Files & paths](#5-files--paths)
- [6. CLI arguments & stdin](#6-cli-arguments--stdin)
- [7. Running shell commands](#7-running-shell-commands)
- [8. OS, environment & file operations](#8-os-environment--file-operations)
- [9. JSON, CSV, TOML](#9-json-csv-toml)
- [10. Regex](#10-regex)
- [11. Dates & time](#11-dates--time)
- [12. Errors, exit codes & logging](#12-errors-exit-codes--logging)
- [13. HTTP requests](#13-http-requests)
- [14. Concurrency](#14-concurrency)
- [15. Virtual environments & packages](#15-virtual-environments--packages)
- [16. Built-in tools & one-liners](#16-built-in-tools--one-liners)
- [17. Starter template](#17-starter-template)

## 1. Script basics

```python
#!/usr/bin/env python3
"""One-line description of the script."""


def main() -> None:
    print("Hello")


if __name__ == "__main__":   # runs only when executed, not when imported
    main()
```

```bash
chmod +x script.py
./script.py                     # uses the shebang
python3 script.py
python3 -i script.py            # run, then stay in the REPL
python3 -m package.module       # run a module as a script
python3 -c 'import sys; print(sys.version)'
python3 -V
```

## 2. Strings & f-strings

```python
name, n, pi = "Ada", 42, 3.14159

f"{name} has {n} items"      # 'Ada has 42 items'
f"{pi:.2f}"                  # '3.14'
f"{n:05d}"                   # '00042'
f"[{name:>6}]"               # '[   Ada]'  (< left, ^ center)
f"{1234567:,}"               # '1,234,567'
f"{0.256:.1%}"               # '25.6%'
f"{255:x} {255:b}"           # 'ff 11111111'
f"{n=}"                      # 'n=42'  (3.8+)

s = "  Hello, World  "
s.strip()                    # 'Hello, World'  (also lstrip/rstrip)
s.lower(), s.upper(), s.title()
s.split(",")                 # ['  Hello', ' World  ']
"-".join(["a", "b", "c"])     # 'a-b-c'
s.replace("World", "Py")
s.strip().startswith("Hel")  # True
"World" in s                 # True
s.find("World")              # 9  (-1 if missing)
"report.txt".removesuffix(".txt")   # 'report'  (3.9+)
"abcdef"[1:4], "abcdef"[::-1]       # 'bcd', 'fedcba'
"42".isdigit(), "7".zfill(3)        # True, '007'
"a\nb\n".splitlines()                # ['a', 'b']

r"C:\temp\new"               # raw string, backslashes kept
"""multi
line"""
```

## 3. Collections

```python
# list
nums = [3, 1, 2]
nums.append(4); nums.extend([5, 6]); nums.insert(0, 0)
nums.pop()            # removes + returns last
nums.remove(3)        # removes first match
nums[-1], nums[:2], len(nums)
sorted(nums, reverse=True)   # new list
nums.sort(key=abs)           # in place

# dict
d = {"a": 1, "b": 2}
d["c"] = 3
d.get("x", 0)                       # 0, no KeyError
d.setdefault("tags", []).append("t")
d.pop("a", None)
for key, value in d.items():
    print(key, value)
merged = d | {"z": 9}               # 3.9+  (or {**d, "z": 9})

# set
a, b = {1, 2, 3}, {2, 3, 4}
a | b, a & b, a - b, a ^ b         # union, intersection, difference, symmetric

# unpacking
x, y = 1, 2
x, y = y, x                         # swap
first, *rest = [1, 2, 3]            # 1, [2, 3]

# comprehensions
evens_sq = [x * x for x in range(10) if x % 2 == 0]
lengths = {w: len(w) for w in ["py", "code"]}
letters = {c for c in "hello"}
total = sum(x for x in range(100))  # generator, no list built

# iteration helpers
for i, item in enumerate(["a", "b"], start=1):
    print(i, item)
for name, age in zip(["Ada", "Alan"], [36, 41]):
    print(name, age)
people = [{"name": "Ada", "age": 36}, {"name": "Alan", "age": 41}]
sorted(people, key=lambda p: p["age"], reverse=True)
any(x > 2 for x in nums), all(x >= 0 for x in nums)

# collections
from collections import Counter, defaultdict, deque
Counter("mississippi").most_common(2)   # [('i', 4), ('s', 4)]
groups = defaultdict(list)
groups["py"].append("main.py")
last5 = deque(maxlen=5)                 # keeps only last 5 appended
```

## 4. Control flow & functions

```python
if x > 10:
    size = "big"
elif x == 0:
    size = "zero"
else:
    size = "small"

size = "big" if x > 10 else "small"     # ternary

for i in range(0, 10, 2):               # 0 2 4 6 8
    if i == 4:
        continue
    if i == 8:
        break
else:
    print("runs only if loop did not break")

while (line := input("> ")) != "quit":  # walrus, 3.8+
    print(line)

# pattern matching, 3.10+
match cmd.split():
    case ["go", direction]:
        print("going", direction)
    case ["quit" | "exit"]:
        raise SystemExit(0)
    case _:
        print("unknown command")
```

```python
def greet(name: str, greeting: str = "Hi") -> str:
    return f"{greeting}, {name}"

def log(*args, **kwargs):           # args = tuple, kwargs = dict
    print(args, kwargs)

def f(a, /, b, *, c):               # a positional-only, c keyword-only
    ...

greet("Ada", greeting="Hello")
log(1, 2, level="info")             # (1, 2) {'level': 'info'}
opts = {"greeting": "Yo"}
greet("Ada", **opts)                # unpack dict into kwargs

square = lambda x: x * x

def read_chunks(path, size=65536):  # generator: lazy, memory-friendly
    with open(path, "rb") as fh:
        while chunk := fh.read(size):
            yield chunk

from functools import lru_cache
@lru_cache(maxsize=None)            # memoize
def fib(n): return n if n < 2 else fib(n - 1) + fib(n - 2)
```

## 5. Files & paths

Prefer `pathlib`; always pass `encoding="utf-8"` for text.

```python
from pathlib import Path

p = Path("data") / "report.txt"
p.name, p.stem, p.suffix, p.parent   # 'report.txt', 'report', '.txt', Path('data')
p.exists(), p.is_file(), p.is_dir()
p.resolve()                          # absolute path
Path.home(), Path.cwd()
HERE = Path(__file__).resolve().parent   # folder of this script

p.parent.mkdir(parents=True, exist_ok=True)
p.write_text("hello\n", encoding="utf-8")
text = p.read_text(encoding="utf-8")
lines = text.splitlines()
p.write_bytes(b"\x00\x01"); p.read_bytes()
p.stat().st_size, p.stat().st_mtime  # bytes, epoch seconds

p.with_suffix(".bak")                # Path('data/report.bak')
p.with_name("other.txt")
p = p.rename("data/new.txt")         # returns the new Path
p.unlink(missing_ok=True)

# listing
list(Path(".").glob("*.py"))
list(Path(".").rglob("*.log"))       # recursive
[f for f in Path(".").iterdir() if f.is_file()]
```

```python
# open(): stream large files line by line
with open("big.txt", encoding="utf-8") as f:
    for line in f:
        print(line.rstrip("\n"))

with open("out.txt", "a", encoding="utf-8") as f:
    f.write("appended line\n")
    print("print works too", file=f)

# modes: r read | w overwrite | a append | x create, fail if exists | + read/write | b binary

with open("in.txt", encoding="utf-8") as src, open("out.txt", "w", encoding="utf-8") as dst:
    for line in src:
        dst.write(line.upper())

open("messy.txt", encoding="utf-8", errors="replace")   # tolerate bad bytes
```

## 6. CLI arguments & stdin

```python
import sys
sys.argv                 # ['script.py', 'arg1', 'arg2']
sys.argv[1:]             # arguments only
```

```python
import argparse
from pathlib import Path

parser = argparse.ArgumentParser(description="Process files.")
parser.add_argument("files", nargs="+", type=Path, help="input files")
parser.add_argument("-o", "--output", default="out.txt")
parser.add_argument("-n", "--count", type=int, default=10)
parser.add_argument("-v", "--verbose", action="store_true")
parser.add_argument("--mode", choices=["fast", "safe"], default="safe")
parser.add_argument("--tag", action="append", default=[])   # --tag a --tag b
args = parser.parse_args()

args.files, args.output, args.count, args.verbose, args.mode, args.tag
```

```bash
python3 tool.py a.txt b.txt -n 5 -v --mode fast --tag x --tag y
python3 tool.py -h          # auto-generated help
```

```python
# subcommands: tool.py add NAME | tool.py rm NAME --force
parser = argparse.ArgumentParser()
sub = parser.add_subparsers(dest="cmd", required=True)
add = sub.add_parser("add")
add.add_argument("name")
rm = sub.add_parser("rm")
rm.add_argument("name")
rm.add_argument("--force", action="store_true")
args = parser.parse_args()
if args.cmd == "add":
    print("adding", args.name)
```

```python
# stdin: works with pipes (cat file | python3 script.py)
for line in sys.stdin:
    print(line.rstrip("\n").upper())

data = sys.stdin.read()          # everything at once
sys.stdin.isatty()               # False when input is piped

# stdin OR file arguments, like cat
import fileinput
for line in fileinput.input():   # reads files in sys.argv[1:], else stdin
    print(line, end="")

name = input("Name: ")
from getpass import getpass
password = getpass("Password: ")   # hidden input
```

## 7. Running shell commands

Pass a list, not a string; use `shell=True` only with trusted input.

```python
import os
import shlex
import subprocess

# run, capture, raise CalledProcessError on non-zero exit
r = subprocess.run(["ls", "-l"], capture_output=True, text=True, check=True)
r.stdout, r.stderr, r.returncode

# handle failure yourself
r = subprocess.run(["grep", "-q", "TODO", "main.py"])
found = r.returncode == 0

# one-shot output
sha = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()

# feed stdin
subprocess.run(["sort"], input="b\na\n", capture_output=True, text=True).stdout  # 'a\nb\n'

# working dir, timeout, extra env vars
subprocess.run(["make", "build"], cwd="/path/to/project", timeout=300,
               env={**os.environ, "DEBUG": "1"}, check=True)

# discard output
subprocess.run(["apt-get", "update"], stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT)

# shell features (pipes, globs)
subprocess.run("ls *.py | wc -l", shell=True, check=True)

# stream output live
with subprocess.Popen(["ping", "-c", "3", "localhost"], stdout=subprocess.PIPE, text=True) as proc:
    for line in proc.stdout:
        print(line, end="")
proc.returncode

# errors to catch
try:
    subprocess.run(["false"], check=True, timeout=10)
except subprocess.CalledProcessError as e:
    print("exit code", e.returncode)
except subprocess.TimeoutExpired:
    print("timed out")
except FileNotFoundError:
    print("command not installed")

shlex.quote("my file.txt")       # "'my file.txt'"  safe in shell strings
shlex.split("cmd --opt 'a b'")   # ['cmd', '--opt', 'a b']
```

## 8. OS, environment & file operations

```python
import os, platform, shutil, sys, tempfile
from pathlib import Path

# environment variables
os.environ.get("HOME")
api_key = os.environ.get("API_KEY", "default")
os.environ["MY_VAR"] = "1"          # inherited by child processes
token = os.environ["TOKEN"]          # KeyError if missing (fail fast)

# system info
os.getcwd(); os.chdir("/tmp")
os.cpu_count(), os.getpid()
platform.system()                    # 'Linux' | 'Darwin' | 'Windows'
sys.platform                         # 'linux' | 'darwin' | 'win32'
sys.executable                       # path of running interpreter

# copy, move, delete
shutil.copy("a.txt", "b.txt")
shutil.copy2("a.txt", "backup/")     # keeps timestamps
shutil.copytree("src", "dst", dirs_exist_ok=True)
shutil.move("old_dir", "new_dir")
shutil.rmtree("build", ignore_errors=True)   # delete folder tree, no undo
os.remove("file.txt")                # or Path(...).unlink()

# tools & disk
shutil.which("git")                  # '/usr/bin/git' or None
shutil.disk_usage("/").free          # bytes
shutil.make_archive("backup", "zip", "folder")    # -> backup.zip
shutil.unpack_archive("backup.zip", "restore/")

# walk a tree
for root, dirs, files in os.walk("."):
    dirs[:] = [d for d in dirs if not d.startswith(".")]   # skip hidden dirs
    for name in files:
        print(os.path.join(root, name))

# temp files, auto-cleaned
with tempfile.TemporaryDirectory() as tmp:
    (Path(tmp) / "scratch.txt").write_text("temp")
with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f:
    f.write("keep me")
    print(f.name)
```

## 9. JSON, CSV, TOML

```python
import json
from datetime import datetime

data = {"name": "Ada", "tags": ["x", "y"]}
s = json.dumps(data, indent=2, ensure_ascii=False)   # dict -> str
obj = json.loads(s)                                  # str -> dict

with open("data.json", "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
with open("data.json", encoding="utf-8") as f:
    data = json.load(f)

json.dumps({"when": datetime.now()}, default=str)    # serialize dates, Paths...

# JSON Lines (one object per line)
with open("events.jsonl", encoding="utf-8") as f:
    events = [json.loads(line) for line in f if line.strip()]
```

```python
import csv

with open("in.csv", newline="", encoding="utf-8") as f:
    for row in csv.DictReader(f):        # row = {'name': 'Ada', 'age': '36'} (all str)
        print(row["name"], int(row["age"]))

rows = [{"name": "Ada", "age": 36}, {"name": "Alan", "age": 41}]
with open("out.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=["name", "age"])
    w.writeheader()
    w.writerows(rows)

with open("in.csv", newline="", encoding="utf-8") as f:
    reader = csv.reader(f, delimiter=";")   # lists instead of dicts
    header = next(reader)
    for row in reader:
        ...
```

```python
import tomllib                           # 3.11+, read-only
with open("pyproject.toml", "rb") as f:  # binary mode required
    cfg = tomllib.load(f)
```

```bash
python3 -m json.tool data.json           # pretty-print / validate JSON
```

## 10. Regex

Always use raw strings `r"..."` for patterns.

```python
import re

text = "Order 123 shipped 2026-10-04, order 456 pending"

re.search(r"\d+", text).group()          # '123'  (first match; None if no match)
re.findall(r"\d+", text)                 # ['123', '2026', '10', '04', '456']
re.sub(r"\d", "#", "a1b2")               # 'a#b#'
re.split(r"[,;]\s*", "a, b;c")           # ['a', 'b', 'c']
bool(re.fullmatch(r"\d{4}", "2026"))     # True  (whole string must match)

# named groups
m = re.search(r"(?P<y>\d{4})-(?P<m>\d{2})-(?P<d>\d{2})", text)
if m:
    m.group("y"), m.groupdict()          # '2026', {'y': '2026', 'm': '10', 'd': '04'}

# iterate with positions, case-insensitive
for m in re.finditer(r"order (\d+)", text, re.IGNORECASE):
    print(m.group(1), m.span())          # 123 (0, 9) / 456 (30, 39)

# compile once, reuse
EMAIL = re.compile(r"[\w.+-]+@[\w-]+\.[\w.]+")
EMAIL.findall("mail a@b.com or c.d@e.org")   # ['a@b.com', 'c.d@e.org']

# backreferences & function replacement
re.sub(r"(\w+)@(\w+)", r"\2 at \1", "user@host")              # 'host at user'
re.sub(r"\d+", lambda m: str(int(m.group()) * 2), "a1 b20")   # 'a2 b40'

# flags: re.I ignore case | re.M ^$ per line | re.S dot matches newline | re.X verbose
re.findall(r"^\w+", "one\ntwo", re.M)    # ['one', 'two']
```

## 11. Dates & time

```python
from datetime import date, datetime, timedelta, timezone
from zoneinfo import ZoneInfo            # 3.9+ (Windows: pip install tzdata)

now = datetime.now()                     # local, naive
utc_now = datetime.now(timezone.utc)     # aware, prefer for logs/storage
today = date.today()

now.strftime("%Y-%m-%d %H:%M:%S")        # '2026-10-04 14:30:00'
now.strftime("%Y%m%d_%H%M%S")            # filename-safe stamp
now.isoformat()                          # '2026-10-04T14:30:00.123456'
datetime.fromisoformat("2026-10-04T14:30:00")
datetime.strptime("04/10/2026 09:15", "%d/%m/%Y %H:%M")

now + timedelta(days=7, hours=3)
(date(2026, 12, 25) - today).days        # days between dates
(datetime(2026, 1, 2) - datetime(2026, 1, 1)).total_seconds()   # 86400.0
now.replace(hour=0, minute=0, second=0, microsecond=0)          # start of day

ts = utc_now.timestamp()                 # epoch seconds (float)
datetime.fromtimestamp(ts, tz=timezone.utc)

utc_now.astimezone(ZoneInfo("Europe/Berlin"))   # convert time zone
```

```python
import time

start = time.perf_counter()
time.sleep(0.5)
print(f"took {time.perf_counter() - start:.3f}s")

int(time.time())                         # current epoch seconds
```

## 12. Errors, exit codes & logging

```python
import sys
from contextlib import suppress
from pathlib import Path

try:
    value = int(raw)
except ValueError as e:
    print(f"bad number: {e}")
except (KeyError, IndexError):
    pass
else:
    print("runs if no exception")
finally:
    print("always runs")

raise ValueError("count must be positive")

try:
    cfg = Path("config.toml").read_text()
except FileNotFoundError as err:
    raise RuntimeError("config missing") from err   # keep original cause

class ConfigError(Exception):
    """Custom error for this script."""

with suppress(FileNotFoundError):        # ignore an expected error
    Path("tmp.lock").unlink()

# exit codes
sys.exit(0)                              # success
sys.exit(1)                              # failure
sys.exit("error: missing file")          # prints to stderr, exit code 1
print("warning: slow disk", file=sys.stderr)

import traceback
traceback.print_exc()                    # inside except: print full traceback
```

```python
import logging

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)-8s %(name)s: %(message)s",
    handlers=[logging.StreamHandler(), logging.FileHandler("app.log", encoding="utf-8")],
)
log = logging.getLogger(__name__)

log.debug("hidden at INFO level")
log.info("processing %s", "file.txt")   # lazy %-formatting
log.warning("disk at %d%%", 91)
log.error("upload failed")
try:
    1 / 0
except ZeroDivisionError:
    log.exception("math broke")          # ERROR + traceback
```

## 13. HTTP requests

Standard library (no install):

```python
import json
import urllib.error
import urllib.parse
import urllib.request

url = "https://api.github.com/repos/python/cpython"
req = urllib.request.Request(url, headers={"User-Agent": "my-script"})
try:
    with urllib.request.urlopen(req, timeout=10) as r:
        data = json.load(r)
except urllib.error.HTTPError as e:      # 4xx / 5xx
    print(e.code, e.reason)
except urllib.error.URLError as e:       # DNS, connection refused...
    print(e.reason)

# POST JSON
body = json.dumps({"q": "test"}).encode()
req = urllib.request.Request("https://httpbin.org/post", data=body, method="POST",
                             headers={"Content-Type": "application/json"})
with urllib.request.urlopen(req, timeout=10) as r:
    print(r.status, json.load(r))

urllib.parse.urlencode({"q": "a b", "page": 2})   # 'q=a+b&page=2'
urllib.parse.urlparse("https://x.com/a?b=1").query  # 'b=1'
urllib.request.urlretrieve("https://example.com/f.zip", "f.zip")   # download
```

`requests` (`python3 -m pip install requests`):

```python
import requests

r = requests.get("https://api.github.com/search/repositories",
                 params={"q": "python"}, timeout=10)
r.raise_for_status()                     # HTTPError on 4xx/5xx
r.status_code, r.headers["content-type"], r.json()

requests.post(url, json={"k": "v"},
              headers={"Authorization": f"Bearer {token}"}, timeout=10)

with requests.Session() as s:            # reuse connection + headers
    s.headers["User-Agent"] = "my-script"
    s.get(url, timeout=10)

# stream a large download
with requests.get(url, stream=True, timeout=30) as r:
    r.raise_for_status()
    with open("big.bin", "wb") as f:
        for chunk in r.iter_content(chunk_size=1 << 16):
            f.write(chunk)
```

## 14. Concurrency

Threads for I/O (network, disk), processes for CPU-heavy work.

```python
from concurrent.futures import ThreadPoolExecutor, ProcessPoolExecutor, as_completed
import urllib.request

def fetch(url):
    with urllib.request.urlopen(url, timeout=10) as r:
        return len(r.read())

urls = ["https://example.com", "https://python.org"]

# results in input order
with ThreadPoolExecutor(max_workers=8) as pool:
    sizes = list(pool.map(fetch, urls))

# results as they finish, per-task errors
with ThreadPoolExecutor(max_workers=8) as pool:
    futures = {pool.submit(fetch, u): u for u in urls}
    for fut in as_completed(futures):
        url = futures[fut]
        try:
            print(url, fut.result())
        except Exception as e:
            print(url, "failed:", e)

# CPU-bound: processes; must sit under the main guard
def crunch(n):
    return sum(i * i for i in range(n))

if __name__ == "__main__":
    with ProcessPoolExecutor() as pool:   # defaults to CPU count
        print(list(pool.map(crunch, [10**6] * 4)))
```

```python
import asyncio

async def work(i):
    await asyncio.sleep(1)
    return i * 2

async def main():
    results = await asyncio.gather(*(work(i) for i in range(5)))   # ~1s total
    print(results)                        # [0, 2, 4, 6, 8]

asyncio.run(main())
```

## 15. Virtual environments & packages

```bash
python3 -m venv .venv
source .venv/bin/activate          # Linux / macOS
.venv\Scripts\activate             # Windows cmd  (PowerShell: .venv\Scripts\Activate.ps1)
deactivate

python -m pip install requests
python -m pip install "requests>=2.31,<3"
python -m pip install -r requirements.txt
python -m pip freeze > requirements.txt
python -m pip list --outdated
python -m pip show requests
python -m pip uninstall requests
python -m pip install --upgrade pip

.venv/bin/python script.py         # use the venv without activating
```

Single-file script with its own dependencies (inline metadata, PEP 723):

```python
# /// script
# requires-python = ">=3.11"
# dependencies = ["requests", "rich"]
# ///
import requests
```

```bash
uv run script.py                   # creates a temp env with the deps, then runs
```

## 16. Built-in tools & one-liners

```bash
python3 -m http.server 8000                 # serve current folder
python3 -m json.tool data.json              # pretty-print JSON
python3 -m zipfile -c out.zip folder/       # zip  (-e in.zip dest/ to extract)
python3 -m tarfile -c out.tar.gz folder/    # tar.gz  (-e to extract)
python3 -m timeit "sum(range(1000))"        # micro-benchmark
python3 -m cProfile -s cumtime script.py    # profile
python3 -m pdb script.py                    # debugger (n next, s step, c continue, p var)
python3 -m calendar 2026
python3 -m uuid                             # 3.12+
python3 -m sqlite3 app.db                   # 3.12+, SQLite shell
python3 -m site --user-site                 # user package dir

# one-liners
python3 -c 'import secrets; print(secrets.token_urlsafe(24))'      # random token
python3 -c 'import sys; print(sum(map(float, sys.stdin)))' < nums.txt
curl -s https://api.github.com | python3 -c 'import json,sys; print(json.load(sys.stdin)["user_url"])'
python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' file.iso
```

```python
breakpoint()                                # drop into pdb here

from pprint import pprint
pprint(nested_dict, width=100)

import hashlib                              # hash a big file, 3.11+
with open("file.iso", "rb") as f:
    print(hashlib.file_digest(f, "sha256").hexdigest())

import secrets, uuid, random
secrets.token_hex(16), uuid.uuid4(), random.choice(["a", "b"]), random.randint(1, 6)

import sqlite3
with sqlite3.connect("app.db") as db:      # commits on success
    db.execute("CREATE TABLE IF NOT EXISTS t (k TEXT PRIMARY KEY, v TEXT)")
    db.execute("INSERT OR REPLACE INTO t VALUES (?, ?)", ("a", "1"))   # always use ? params
    rows = db.execute("SELECT k, v FROM t").fetchall()
```

## 17. Starter template

Argparse + logging + exit codes + Ctrl-C handling. Tested on Python 3.13; works on 3.9+.

```python
#!/usr/bin/env python3
"""Count lines matching a regex in files or folders."""
from __future__ import annotations

import argparse
import logging
import re
import sys
from pathlib import Path

log = logging.getLogger(Path(__file__).stem)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("pattern", help="regex to search for")
    p.add_argument("paths", nargs="+", type=Path, help="files or folders")
    p.add_argument("-g", "--glob", default="*.txt", help="file pattern inside folders (default: *.txt)")
    p.add_argument("-i", "--ignore-case", action="store_true")
    p.add_argument("-v", "--verbose", action="store_true")
    return p.parse_args(argv)


def iter_files(paths: list[Path], pattern: str):
    for path in paths:
        if path.is_dir():
            yield from sorted(path.rglob(pattern))
        elif path.is_file():
            yield path
        else:
            log.warning("skipping missing path: %s", path)


def count_matches(path: Path, regex: re.Pattern[str]) -> int:
    with path.open(encoding="utf-8", errors="replace") as f:
        return sum(1 for line in f if regex.search(line))


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    logging.basicConfig(
        level=logging.DEBUG if args.verbose else logging.INFO,
        format="%(levelname)s: %(message)s",
    )
    try:
        regex = re.compile(args.pattern, re.IGNORECASE if args.ignore_case else 0)
    except re.error as e:
        log.error("invalid pattern: %s", e)
        return 2

    total = 0
    for path in iter_files(args.paths, args.glob):
        n = count_matches(path, regex)
        log.debug("%s: %d", path, n)
        if n:
            print(f"{n:6d}  {path}")
        total += n
    print(f"{total:6d}  total")
    return 0 if total else 1  # exit 1 = nothing found, like grep


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
```

```bash
chmod +x countmatch.py
./countmatch.py ERROR logs/ -g "*.log" -v      # exit 0 = found, 1 = none, 2 = bad regex
./countmatch.py -h
```
