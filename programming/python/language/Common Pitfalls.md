# Python 3 Common Pitfalls

Oct 4, 2026

Each pitfall: `# BAD` then `# GOOD`.

## Contents

- [1. Functions & scope](#1-functions--scope)
- [2. Identity & equality](#2-identity--equality)
- [3. Numbers](#3-numbers)
- [4. Lists & copying](#4-lists--copying)
- [5. Dicts & sets](#5-dicts--sets)
- [6. Iterators & generators](#6-iterators--generators)
- [7. Strings & bytes](#7-strings--bytes)
- [8. Truthiness & operators](#8-truthiness--operators)
- [9. Exceptions](#9-exceptions)
- [10. Classes](#10-classes)
- [11. Files & paths](#11-files--paths)
- [12. Imports & names](#12-imports--names)
- [13. Dates & time](#13-dates--time)
- [14. Shell & concurrency](#14-shell--concurrency)
- [15. Environment & packaging](#15-environment--packaging)

## 1. Functions & scope

Defaults are evaluated once, at `def` time.

```python
# BAD: list shared across calls
def add(item, items=[]):
    items.append(item)
    return items
add(1); add(2)                # [1, 2]  <- surprise

# GOOD
def add(item, items=None):
    if items is None:
        items = []
    items.append(item)
    return items

# same trap: def log(msg, when=datetime.now())  -> always the same time
```

Closures capture variables, not values.

```python
# BAD
funcs = [lambda: i for i in range(3)]
[f() for f in funcs]          # [2, 2, 2]

# GOOD: bind the value as a default
funcs = [lambda i=i: i for i in range(3)]
[f() for f in funcs]          # [0, 1, 2]
```

Assigning to a name anywhere in a function makes it local everywhere in it.

```python
count = 0

# BAD
def inc():
    count += 1                # UnboundLocalError

# GOOD: return values instead of mutating globals
def inc(count):
    return count + 1
count = inc(count)

# or, if you must: global count  (nonlocal x inside nested functions)
```

## 2. Identity & equality

`is` = same object. `==` = equal value. Use `is` only for `None`, `True`, `False`, sentinels.

```python
# BAD: works by accident for small ints (-5..256) and some strings
a = 1000
b = int("1000")
a is b                        # False
name is "admin"               # SyntaxWarning, unreliable

# GOOD
a == b                        # True
name == "admin"

# None: identity, not equality
if value is None: ...         # GOOD
if value == None: ...         # BAD (custom __eq__ can lie)
```

`bool` is a subclass of `int`.

```python
True == 1, True + True        # True, 2
isinstance(True, int)         # True  <- breaks naive type checks
{1: "one", True: "true"}      # {1: 'true'}  same key!

# GOOD: check bool first
if isinstance(x, bool): ...
elif isinstance(x, int): ...
```

## 3. Numbers

```python
# float is binary: never compare with ==
0.1 + 0.2 == 0.3              # False  (0.30000000000000004)
import math
math.isclose(0.1 + 0.2, 0.3)  # True

# money: Decimal from STRINGS
from decimal import Decimal
Decimal(0.1)                  # Decimal('0.1000000000000000055511151231257827...')  BAD
Decimal("0.1") + Decimal("0.2")   # Decimal('0.3')  GOOD

# round() uses banker's rounding (half to even)
round(0.5), round(1.5), round(2.5)   # 0, 2, 2
round(2.675, 2)               # 2.67  (2.675 is really 2.67499999...)

# // and % floor toward -infinity
-7 // 2, -7 % 2               # -4, 1
int(-7 / 2)                   # -3  (truncates toward zero)

# input() and file data are strings
"10" + 5                      # TypeError
int("3.5")                    # ValueError
int(float("3.5"))             # 3

# / always returns float
10 / 2                        # 5.0
10 // 2                       # 5
```

## 4. Lists & copying

Assignment never copies.

```python
# BAD
a = [1, 2]
b = a
b.append(3)                   # a is now [1, 2, 3] too

# GOOD
b = a.copy()                  # or list(a), a[:]

# shallow copy shares nested objects
import copy
grid = [[0, 0], [0, 0]]
shallow = grid.copy()
shallow[0][0] = 9             # grid[0][0] is 9 too
deep = copy.deepcopy(grid)    # GOOD for nested data
```

```python
# BAD: 3 references to ONE list
grid = [[]] * 3
grid[0].append("x")           # [['x'], ['x'], ['x']]

# GOOD
grid = [[] for _ in range(3)]
```

```python
# BAD: removing while iterating skips items
nums = [1, 2, 2, 3]
for n in nums:
    if n == 2:
        nums.remove(n)
nums                          # [1, 2, 3]

# GOOD: build a new list
nums = [n for n in nums if n != 2]
```

```python
# in-place methods return None
nums = nums.sort()            # BAD: nums is None
nums.sort()                   # GOOD (in place)
nums = sorted(nums)           # GOOD (new list)
# same for append, extend, insert, reverse, random.shuffle

# += mutates the caller's list, = + does not
def f(lst):
    lst += [1]                # caller sees the change
def g(lst):
    lst = lst + [1]           # local only
```

## 5. Dicts & sets

```python
d = {"a": 1}

# BAD
d["missing"]                  # KeyError
# GOOD
d.get("missing")              # None
d.get("missing", 0)           # 0

# BAD: changing size while iterating
for k in d:
    if d[k] == 1:
        del d[k]              # RuntimeError: dictionary changed size during iteration
# GOOD: iterate over a snapshot, or rebuild
for k in list(d):
    if d[k] == 1:
        del d[k]
d = {k: v for k, v in d.items() if v != 1}

# BAD: fromkeys shares ONE value object
d = dict.fromkeys(["a", "b"], [])
d["a"].append(1)              # {'a': [1], 'b': [1]}
# GOOD
d = {k: [] for k in ["a", "b"]}
```

```python
{}                            # empty DICT, not set
set()                         # empty set

{[1, 2]: "x"}                 # TypeError: unhashable type: 'list'
{(1, 2): "x"}                 # GOOD: tuples are hashable

# sets are unordered: never rely on iteration order
sorted({3, 1, 2})             # [1, 2, 3]
```

## 6. Iterators & generators

Generators, `map`, `filter`, `zip`, file objects: consumed once.

```python
# BAD
squares = (x * x for x in range(4))
sum(squares)                  # 14
sum(squares)                  # 0  <- already exhausted

# GOOD: make a list if you need it twice
squares = [x * x for x in range(4)]

# map/filter are lazy in Python 3
result = map(str.upper, ["a", "b"])
print(result)                 # <map object at 0x...>
list(result)                  # ['A', 'B']

# zip silently stops at the shortest input
list(zip([1, 2, 3], ["a", "b"]))           # [(1, 'a'), (2, 'b')]
list(zip([1, 2, 3], ["a", "b"], strict=True))   # ValueError (3.10+)  GOOD
from itertools import zip_longest
list(zip_longest([1, 2, 3], ["a"], fillvalue=None))

# "x in iterator" consumes it up to the match
it = iter([1, 2, 3])
2 in it                       # True
list(it)                      # [3]
```

## 7. Strings & bytes

```python
# strip/lstrip/rstrip remove a SET OF CHARACTERS, not a substring
"test.txt".rstrip(".txt")     # 'tes'  BAD
"test.txt".removesuffix(".txt")   # 'test'  GOOD (3.9+)

# split(" ") keeps empty strings, split() does not
"a  b ".split(" ")            # ['a', '', 'b', '']
"a  b ".split()               # ['a', 'b']

# strings are immutable: methods return NEW strings
s = "hi"
s.upper()                     # BAD: result discarded
s = s.upper()                 # GOOD
s[0] = "H"                    # TypeError

# BAD: += in a loop gets slow on large inputs
out = ""
for line in lines:
    out += line + "\n"
# GOOD
out = "\n".join(lines)
```

```python
# str (text) and bytes (raw) never mix
b"abc" + "def"                # TypeError
data = b"caf\xc3\xa9"
text = data.decode("utf-8")   # 'café'
raw = text.encode("utf-8")    # b'caf\xc3\xa9'
len("café"), len(raw)         # 4, 5  (characters vs bytes)
subprocess.run(cmd, capture_output=True).stdout   # bytes unless text=True
```

## 8. Truthiness & operators

Falsy: `None`, `False`, `0`, `0.0`, `""`, `[]`, `{}`, `set()`, `()`.

```python
# BAD: 0 and "" are valid values but falsy
def connect(timeout=None):
    if not timeout:           # also true for timeout=0
        timeout = 30
# GOOD
    if timeout is None:
        timeout = 30

# BAD: same trap with or-defaults
retries = user_retries or 3   # user_retries=0 -> 3
# GOOD
retries = 3 if user_retries is None else user_retries
```

```python
# BAD: always True; parsed as (x == 1) or (2)
if x == 1 or 2: ...
# GOOD
if x == 1 or x == 2: ...
if x in (1, 2): ...

# one-element tuple needs a comma
t = (1)                       # int 1  BAD
t = (1,)                      # tuple  GOOD
for s in ("only"): ...        # iterates characters 'o','n','l','y'

# a trailing comma creates a tuple by accident
total = 10,                   # (10,)

# and/or return an operand, not a bool
"" or "default"               # 'default'
[] and 5                      # []
```

## 9. Exceptions

```python
# BAD: bare except also catches Ctrl-C (KeyboardInterrupt) and sys.exit()
try:
    run()
except:
    pass

# BAD: silently swallowed, no trace of what failed
try:
    run()
except Exception:
    pass

# GOOD: catch what you expect, keep the rest loud
try:
    cfg = load_config(path)
except FileNotFoundError:
    cfg = DEFAULTS
except Exception:
    log.exception("unexpected error loading %s", path)
    raise                     # bare raise keeps the original traceback

# BAD: try block too wide hides which line failed
try:
    data = fetch(); rows = parse(data); save(rows)
except ValueError: ...
```

```python
# the 'as' name is deleted after the except block
try:
    1 / 0
except ZeroDivisionError as e:
    pass
print(e)                      # NameError
# GOOD: save it: err = e

# BAD: return in finally discards any exception
def f():
    try:
        raise ValueError("lost")
    finally:
        return "ok"           # f() returns 'ok', error vanishes

# BAD: assert for validation; removed when run with python -O
assert user.is_admin
# GOOD
if not user.is_admin:
    raise PermissionError("admin only")

# BAD: tuple is always truthy, never fails
assert (x > 0, "x must be positive")
# GOOD
assert x > 0, "x must be positive"
```

## 10. Classes

```python
# BAD: mutable CLASS attribute shared by all instances
class Cart:
    items = []
    def add(self, x):
        self.items.append(x)
a, b = Cart(), Cart()
a.add("apple")
b.items                       # ['apple']

# GOOD: per-instance state in __init__
class Cart:
    def __init__(self):
        self.items = []

# BAD: forgetting self
class C:
    def hello():              # C().hello() -> TypeError: takes 0 positional arguments
        ...
```

```python
# defining __eq__ sets __hash__ to None
class Point:
    def __init__(self, x, y): self.x, self.y = x, y
    def __eq__(self, o): return (self.x, self.y) == (o.x, o.y)
{Point(1, 2)}                 # TypeError: unhashable type: 'Point'

# GOOD: frozen dataclass gives __eq__ + __hash__
from dataclasses import dataclass, field

@dataclass(frozen=True)
class Point:
    x: int
    y: int

# dataclass mutable default
@dataclass
class Cart:
    items: list = []                          # ValueError at class creation  BAD
    items: list = field(default_factory=list) # GOOD
```

## 11. Files & paths

```python
# BAD: default encoding depends on the OS locale (e.g. cp1252 on Windows)
open("data.txt").read()
# GOOD
open("data.txt", encoding="utf-8").read()
Path("data.txt").read_text(encoding="utf-8")

# BAD: file left open if an exception happens
f = open("log.txt", "w", encoding="utf-8")
f.write("x")
# GOOD
with open("log.txt", "w", encoding="utf-8") as f:
    f.write("x")

# BAD: "w" truncates immediately, even if you meant to append
open("log.txt", "w")          # use "a" to append, "x" to refuse overwriting

# BAD: blank lines between rows on Windows
open("out.csv", "w")
# GOOD: csv module needs newline=""
open("out.csv", "w", newline="", encoding="utf-8")

# BAD: loads a 10 GB file into RAM
for line in open("big.log").readlines(): ...
# GOOD: iterate the file object
with open("big.log", encoding="utf-8") as f:
    for line in f: ...
```

```python
# relative paths resolve against the CURRENT DIRECTORY, not the script
open("config.json")           # fails when run from another folder
# GOOD
from pathlib import Path
HERE = Path(__file__).resolve().parent
open(HERE / "config.json", encoding="utf-8")

# joining with an absolute part discards everything before it
os.path.join("base", "/etc/passwd")   # '/etc/passwd'
Path("base") / "/etc/passwd"          # PosixPath('/etc/passwd')
# validate user-supplied names:
target = (base / name).resolve()
if not target.is_relative_to(base.resolve()):   # 3.9+
    raise ValueError("path escapes base dir")

# BAD: Windows path in a normal string (\n, \t are escapes)
"C:\new\table.txt"
# GOOD
r"C:\new\table.txt"
Path("C:/new/table.txt")
```

## 12. Imports & names

```bash
# BAD: your file shadows a stdlib/package module
random.py  json.py  email.py  test.py  requests.py
# -> import random  loads YOUR file -> AttributeError / circular import
# GOOD: rename it, and delete the stale __pycache__/
```

```python
# BAD: shadowing builtins breaks them later in the scope
list = [1, 2]
list("abc")                   # TypeError: 'list' object is not callable
# also: id, type, input, str, dict, sum, max, min, filter, format, hash
# GOOD
items = [1, 2]

# BAD: star imports hide where names come from and overwrite yours
from os import *              # replaces builtin open() with os.open()
# GOOD
import os
from pathlib import Path
```

```python
# BAD: top-level code runs on import
# utils.py
def helper(): ...
main()                        # runs when another file does: import utils

# GOOD
if __name__ == "__main__":
    main()

# circular import: a.py imports b, b.py imports a -> partially initialized module
# GOOD: move shared code to a third module, or import inside the function
```

```bash
# relative imports fail when a package file is run directly
python3 pkg/cli.py            # ImportError: attempted relative import with no known parent package
python3 -m pkg.cli            # GOOD: run from the project root
```

## 13. Dates & time

```python
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

# BAD: naive datetimes have no time zone
now = datetime.now()
# BAD: deprecated since 3.12, returns naive UTC that .timestamp() treats as local
datetime.utcnow()
# GOOD: aware datetimes
now = datetime.now(timezone.utc)
local = now.astimezone(ZoneInfo("Europe/Warsaw"))

# mixing naive and aware
datetime.now() < datetime.now(timezone.utc)   # TypeError: can't compare offset-naive and offset-aware

# BAD (pytz): datetime(2026, 1, 1, tzinfo=pytz.timezone("Europe/Warsaw"))  -> offset +01:24
# GOOD: datetime(2026, 1, 1, tzinfo=ZoneInfo("Europe/Warsaw"))           -> +01:00

# format codes: %m = month, %M = minute, %H = 24h, %I = 12h
datetime(2026, 10, 4, 9, 5).strftime("%Y-%M-%d")   # '2026-05-04'  BAD
datetime(2026, 10, 4, 9, 5).strftime("%Y-%m-%d")   # '2026-10-04'  GOOD
```

```python
import time

# BAD: wall clock can jump (NTP, DST, manual change)
start = time.time()
work()
elapsed = time.time() - start
# GOOD: monotonic, high resolution
start = time.perf_counter()
work()
elapsed = time.perf_counter() - start
```

## 14. Shell & concurrency

```python
import subprocess

# BAD: shell injection; filename = "x; rm -rf ~" runs the rm
subprocess.run(f"cat {filename}", shell=True)
os.system(f"cat {filename}")
# GOOD: argument list, no shell
subprocess.run(["cat", filename], check=True)

# BAD: failure ignored, script continues
subprocess.run(["cp", src, dst])
# GOOD
subprocess.run(["cp", src, dst], check=True)   # raises CalledProcessError

# BAD: no timeout, a hung command hangs your script forever
subprocess.run(["curl", url])
# GOOD
subprocess.run(["curl", url], timeout=60, check=True)
```

```python
import threading
from concurrent.futures import ThreadPoolExecutor, ProcessPoolExecutor

# BAD: threads don't speed up CPU-bound code (GIL, standard CPython build)
with ThreadPoolExecutor() as pool:
    pool.map(crunch_numbers, chunks)
# GOOD: processes for CPU, threads for I/O
with ProcessPoolExecutor() as pool:
    pool.map(crunch_numbers, chunks)

# BAD: no main guard -> child processes re-run the script (spawn on Windows/macOS)
with ProcessPoolExecutor() as pool: ...
# GOOD
if __name__ == "__main__":
    main()

# BAD: += on shared state is not atomic
counter = 0
def work():
    global counter
    counter += 1
# GOOD
lock = threading.Lock()
def work():
    global counter
    with lock:
        counter += 1

# BAD: exceptions in pool tasks are hidden until you read .result()
pool.submit(task)             # error lost if result never checked
```

## 15. Environment & packaging

```bash
# BAD: pip may belong to a different Python than python3
pip install requests
# GOOD: install into exactly the interpreter you run
python3 -m pip install requests

# BAD: global / sudo installs break system tools
# (modern Debian/Ubuntu refuse: "externally-managed-environment")
sudo pip install requests
pip install --break-system-packages requests
# GOOD: one venv per project
python3 -m venv .venv && source .venv/bin/activate
python -m pip install requests

# BAD: unpinned deps -> works today, breaks next month
requests
# GOOD: pin in requirements.txt
python -m pip freeze > requirements.txt   # requests==2.x.y

# BAD: committing the venv
git add .venv
# GOOD
echo ".venv/" >> .gitignore

# BAD: "python" may be Python 2 or missing on some systems
python script.py
# GOOD: explicit interpreter (or a shebang + venv)
python3 script.py
```

```python
# BAD: secrets hardcoded in scripts
API_KEY = "sk-123..."
# GOOD: environment variables (fail fast if missing)
import os
API_KEY = os.environ["API_KEY"]
```
