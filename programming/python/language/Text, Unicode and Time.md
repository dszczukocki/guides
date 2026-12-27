# Python 3 Text, Unicode and Time

Dec 24, 2026

The two areas where "it worked on my machine" bugs live: text (bytes, encodings, normalization, case, security) and time (naive vs aware, time zones, DST, parsing, clocks). Goes deeper than Scripting Guide §2, §10, §11. Testing with a fake clock: Testing Guide §6.

Outputs were observed on CPython 3.15.3, macOS arm64, local zone CET/CEST (matters for anything naive).

## Contents

- [Part I: Text and Unicode](#part-i-text-and-unicode)
  - [1. Three levels: code points, code units, grapheme clusters](#1-three-levels-code-points-code-units-grapheme-clusters)
  - [2. str vs bytes, encode/decode](#2-str-vs-bytes-encodedecode)
  - [3. Error handlers](#3-error-handlers)
  - [4. Default encodings, UTF-8 mode, BOM](#4-default-encodings-utf-8-mode-bom)
  - [5. Normalization](#5-normalization)
  - [6. Case-insensitive comparison](#6-case-insensitive-comparison)
  - [7. Accents, slugs, categories, terminal width](#7-accents-slugs-categories-terminal-width)
  - [8. Sorting text](#8-sorting-text)
  - [9. Security: homoglyphs, bidi, invisible characters](#9-security-homoglyphs-bidi-invisible-characters)
  - [10. Unicode-aware regex and number predicates](#10-unicode-aware-regex-and-number-predicates)
- [Part II: Time](#part-ii-time)
  - [11. Naive vs aware, always UTC inside](#11-naive-vs-aware-always-utc-inside)
  - [12. `zoneinfo`: IANA zones and conversion](#12-zoneinfo-iana-zones-and-conversion)
  - [13. DST traps](#13-dst-traps)
    - [Arithmetic: wall clock vs absolute time](#arithmetic-wall-clock-vs-absolute-time)
  - [14. `timedelta` vs calendar arithmetic](#14-timedelta-vs-calendar-arithmetic)
  - [15. Parsing and formatting](#15-parsing-and-formatting)
  - [16. Timestamps and clocks](#16-timestamps-and-clocks)
  - [17. `date` vs `datetime`, JSON, storage](#17-date-vs-datetime-json-storage)
  - [18. Scheduling in local time: store zone + local time](#18-scheduling-in-local-time-store-zone--local-time)
  - [19. Testing time: inject a clock](#19-testing-time-inject-a-clock)
  - [20. Cheat sheet](#20-cheat-sheet)

# Part I: Text and Unicode

## 1. Three levels: code points, code units, grapheme clusters

| Level | What | Python sees |
|---|---|---|
| Code point | One Unicode number, `U+0041` | `len(str)`, indexing, slicing |
| Code unit | Bytes of a given encoding (UTF-8: 1-4, UTF-16: 2 or 4) | `len(s.encode(...))` |
| Grapheme cluster | What a human calls "one character" | **not in the stdlib** (`regex` package: `\X`) |

```python
def sizes(t: str) -> tuple[int, int, int]:
    return len(t), len(t.encode("utf-8")), len(t.encode("utf-16-le")) // 2

for label, t in {
    "precomposed e-acute": "\u00e9",
    "e + combining acute": "e\u0301",
    "thumbs up":           "👍",
    "thumbs up + skin":    "👍🏽",
    "family (ZWJ)":        "👨‍👩‍👧",
    "flag PL":             "🇵🇱",
}.items():
    cp, u8, u16 = sizes(t)
    print(f"{label:22} code points={cp} utf8 bytes={u8:2} utf16 units={u16}")
# precomposed e-acute    code points=1 utf8 bytes= 2 utf16 units=1
# e + combining acute    code points=2 utf8 bytes= 3 utf16 units=2
# thumbs up              code points=1 utf8 bytes= 4 utf16 units=2
# thumbs up + skin       code points=2 utf8 bytes= 8 utf16 units=4
# family (ZWJ)           code points=5 utf8 bytes=18 utf16 units=8
# flag PL                code points=2 utf8 bytes= 8 utf16 units=4
```

All of those render as one glyph. `len()` counts code points, JavaScript's `.length` counts UTF-16 units: the same string gives different lengths across a Python backend and a JS frontend.

Consequences: `"👨‍👩‍👧"[:1]` is just `👨` (MAN + ZWJ + WOMAN + ZWJ + GIRL); truncating a bio to 50 "characters" can cut an emoji in half, and reversing, `ljust` and column widths (§7) are all code point based. For real grapheme segmentation use `regex.findall(r"\X", s)` (third-party `regex`) or ICU.

## 2. str vs bytes, encode/decode

`str` is a sequence of code points; `bytes` is what crosses a boundary (file, socket, DB, env var). Encode on the way out, decode on the way in, once, at the edge.

```python
s = "héllo"
print(len(s), len(s.encode("utf-8")), len(s.encode("utf-16-le")), len(s.encode("latin-1")))
# 5 6 10 5

# Mojibake: bytes decoded with the wrong codec
print("é".encode("utf-8").decode("latin-1"))     # Ã©
print("€".encode("cp1252"), "€".encode("utf-8").decode("cp1252"))
# b'\x80' â‚¬
```

| Encoding | Bytes per code point | Notes |
|---|---|---|
| `utf-8` | 1-4 | Default everywhere that matters; ASCII-compatible |
| `utf-16` | 2 or 4 | Adds BOM; Windows APIs, JS strings, some Excel exports |
| `latin-1` | 1 | Maps bytes 0-255 to U+0000-U+00FF: **never fails**, often wrong |
| `cp1252` | 1 | Windows "Latin-1"; `0x80` is `€` |

Typical `cp1250` legacy file (Polish Windows) read as UTF-8:

```python
raw = "zażółć".encode("cp1250")
print(raw)                                    # b'za\xbf\xf3\xb3\xe6'
try:
    raw.decode("utf-8")
except UnicodeDecodeError as e:
    print(e)                                  # 'utf-8' codec can't decode byte 0xbf in position 2: invalid start byte
```

## 3. Error handlers

| Handler | Decode | Encode | Use for |
|---|---|---|---|
| `strict` (default) | raises | raises | Everything you control |
| `replace` | `\ufffd` | `?` | Display only, lossy |
| `ignore` | drops bytes | drops chars | Almost never: silent data loss |
| `backslashreplace` | `\xbf` text | `\u017c` | Logs, debugging |
| `surrogateescape` | bytes to `U+DC80..U+DCFF`, lossless round trip | reverses it | Unknown-encoding filenames, argv, env |
| `xmlcharrefreplace` | - | `&#380;` | HTML/XML output |
| `namereplace` | - | `\N{LATIN SMALL LETTER ...}` | Readable diagnostics |

```python
raw = "zażółć".encode("cp1250")
print(raw.decode("utf-8", errors="replace"))           # za���
print(raw.decode("utf-8", errors="ignore"))            # za
print(raw.decode("utf-8", errors="backslashreplace"))  # za\xbf\xf3\xb3\xe6

text = raw.decode("utf-8", errors="surrogateescape")
print(ascii(text), text.encode("utf-8", errors="surrogateescape") == raw)
# 'za\udcbf\udcf3\udcb3\udce6' True   lossless
try:
    text.encode("utf-8")                               # surrogates leak into JSON, DB, network...
except UnicodeEncodeError as e:
    print(e)                                           # 'utf-8' codec can't encode characters in position 2-5: surrogates not allowed

word = "zażółć"
print(word.encode("ascii", errors="replace"))             # b'za????'
print(word.encode("ascii", errors="xmlcharrefreplace"))   # b'za&#380;&#243;&#322;&#263;'
```

`surrogateescape` is what `os.listdir()` / `sys.argv` use internally, so a filename that isn't valid UTF-8 still round-trips. Never let such strings escape to storage: re-encode them with `surrogateescape` or reject them.

On files, pass `errors=` to `open`:

```python
from pathlib import Path
import tempfile

with tempfile.TemporaryDirectory() as d:
    p = Path(d) / "legacy.log"
    p.write_bytes("ERROR zażółć\n".encode("cp1250"))
    print(p.read_text(encoding="utf-8", errors="replace"), end="")   # ERROR za���
    with p.open(encoding="utf-8", errors="surrogateescape") as f:
        print(ascii(f.readline()))     # 'ERROR za\udcbf\udcf3\udcb3\udce6\n'
```

## 4. Default encodings, UTF-8 mode, BOM

Since 3.15 (PEP 686) UTF-8 mode is on by default: `open()` without `encoding=` uses UTF-8 on every OS, no longer the locale/ANSI code page.

```python
import locale
import sys

print(sys.flags.utf8_mode)              # 1  (3.15 default; PYTHONUTF8=0 or -X utf8=0 gives 0)
print(locale.getencoding())             # UTF-8     what the OS locale says
print(locale.getpreferredencoding())    # utf-8     what open() will use
print(sys.getfilesystemencoding())      # utf-8
# Observed with LC_ALL=C: utf8_mode=1, getencoding()='US-ASCII', getpreferredencoding()='utf-8'
# Observed with LC_ALL=C PYTHONUTF8=0: utf8_mode=0, both report 'US-ASCII'
```

Still write `encoding="utf-8"` explicitly: the code may run under an older interpreter or with UTF-8 mode off, and `-X warn_default_encoding` (`EncodingWarning`) flags omissions. Use `locale.getencoding()` (not `getpreferredencoding()`) when you truly want the OS locale, e.g. to read output of a legacy Windows tool.

BOM: Excel's "CSV UTF-8" and Notepad write `EF BB BF`. Plain `utf-8` keeps it as `\ufeff` glued to the first header.

```python
import csv
import io

data = b"\xef\xbb\xbfid,name\n1,Zo\xc3\xab\n"
print(ascii(data.decode("utf-8")[:3]))      # '\ufeffid'
print(data.decode("utf-8-sig")[:2])         # id

print(list(csv.DictReader(io.StringIO(data.decode("utf-8-sig"), newline=""))))
# [{'id': '1', 'name': 'Zoë'}]

print("name\nZoë\n".encode("utf-8-sig")[:3])      # b'\xef\xbb\xbf'  write this only for Excel
print("hi".encode("utf-16"), "hi".encode("utf-16-le"))
# b'\xff\xfeh\x00i\x00' b'h\x00i\x00'    utf-16 adds a BOM; -le/-be don't
```

Detecting an unknown encoding is guessing. Prefer: a contract (HTTP `Content-Type; charset=`, XML declaration, spec), then try strict `utf-8` (random legacy bytes almost never form valid UTF-8), then fall back explicitly. For genuinely unknown files use `charset-normalizer` (third-party) and treat the result as a hint with a confidence, logged.

```python
def decode_known(raw: bytes, fallback: str = "cp1250") -> tuple[str, str]:
    for enc in ("utf-8-sig", fallback):
        try:
            return raw.decode(enc), enc          # report which one won
        except UnicodeDecodeError:
            continue
    raise ValueError(f"not valid utf-8 or {fallback}")

print(decode_known("zażółć".encode("cp1250")))   # ('zażółć', 'cp1250')
```

`latin-1` as a "fallback" is a trap: it accepts every byte, so mojibake passes silently.

## 5. Normalization

The same visible text can be different code point sequences:

```python
import unicodedata as ud

a, b = "é", "e\u0301"
print(a, b, a == b, len(a), len(b))                     # é é False 1 2
print(ud.normalize("NFC", b) == a)                      # True
```

| Form | Does | Use |
|---|---|---|
| NFC | compose (`e` + `´` to `é`) | Storage, comparison, the default for the web |
| NFD | decompose (`é` to `e` + `´`) | Stripping accents, macOS filenames (HFS+) |
| NFKC | NFC + compatibility mapping (`ﬁ` to `fi`, `①` to `1`, fullwidth to ASCII) | Identifiers, search keys, usernames |
| NFKD | NFD + compatibility mapping | Slugs, ASCII folding |

```python
import unicodedata as ud

print(ud.normalize("NFKC", "ﬁ ① Ⅳ ＡＢＣ ²"))           # fi 1 IV ABC 2
print(ud.normalize("NFKC", "ａdmin") == "admin")          # True: fullwidth "a" collapses
```

Usernames/identifiers: normalize (NFKC) + casefold **before** the uniqueness check and store the canonical form, otherwise `admin` and `ａdmin` are two accounts. Consider PRECIS (RFC 8265) or ICU's spoof checker for serious systems.

```python
import re
import unicodedata as ud
from dataclasses import dataclass

_USERNAME = re.compile(r"[a-z0-9_]{3,32}")

def canonical_username(raw: str) -> str:
    name = ud.normalize("NFKC", raw).casefold().strip()
    if not _USERNAME.fullmatch(name):                # ASCII-only policy: simplest, safest
        raise ValueError(f"invalid username: {raw!r}")
    return name

print(canonical_username("ＡDMIN_01"))                # admin_01
try:
    canonical_username("ad\u200bmin")                # zero-width space
except ValueError as e:
    print(e)                                         # invalid username: 'ad\u200bmin'
```

Normalize file names before comparing across platforms: macOS file APIs commonly return NFD names, Linux keeps the bytes as given.

## 6. Case-insensitive comparison

`casefold()` is for comparison, `lower()`/`upper()` for display. They differ for ß, and Turkish `İ`/`ı` expose that Python's case mapping is locale-independent.

```python
print("ß".lower(), "ß".casefold())                                    # ß ss
print("STRASSE".lower() == "straße", "STRASSE".casefold() == "straße".casefold())
# False True

print("İ".lower().encode("unicode_escape"), len("İ".lower()))        # b'i\\u0307' 2
print("İstanbul".casefold() == "istanbul")                           # False
```

Python never applies Turkish rules (`"I".lower()` is `i`, not `ı`). For Turkish UI text use ICU; for protocol identifiers (headers, enums, keys) stay ASCII. Robust equality: `normalize("NFD", normalize("NFD", s).casefold())` on both sides (casefold can produce new decomposable sequences).

## 7. Accents, slugs, categories, terminal width

Stripping accents: NFD, then drop combining marks (category `Mn`). Letters that are not decomposable (`ł`, `đ`, `ø`) survive and need an explicit map:

```python
import re
import unicodedata as ud

def strip_accents(s: str) -> str:
    return "".join(c for c in ud.normalize("NFD", s) if ud.category(c) != "Mn")

print(strip_accents("Zażółć gęślą jaźń café Ångström"))   # Zazołc gesla jazn cafe Angstrom

_EXTRA = str.maketrans({"ł": "l", "Ł": "L", "đ": "d", "Đ": "D", "ø": "o", "Ø": "O", "ß": "ss"})

def slugify(title: str, max_len: int = 80) -> str:
    s = ud.normalize("NFKD", title.translate(_EXTRA))
    s = s.encode("ascii", "ignore").decode("ascii").lower()
    return re.sub(r"[^a-z0-9]+", "-", s).strip("-")[:max_len].strip("-")

print(slugify("Zażółć gęślą jaźń — Café №5!"))   # zazolc-gesla-jazn-cafe-no5
print(slugify("Łódź"))                           # lodz   (without _EXTRA: "odz")
```

`ud.category()` classifies: `L*` letters, `Nd` decimal digit, `Mn` combining mark, `Cf` invisible format (ZWSP, ZWJ, BOM, bidi controls), `Cc` control, `So` symbol (`😀`).

Terminal column width: `len()` is wrong for CJK (2 columns), combining marks (0) and emoji. `east_asian_width` gives a first approximation; production code should use `wcwidth` (third-party) which also handles emoji sequences.

```python
import unicodedata as ud

def display_width(s: str) -> int:
    w = 0
    for c in s:
        if ud.category(c) in ("Mn", "Me", "Cf"):
            continue                                   # zero width
        w += 2 if ud.east_asian_width(c) in ("W", "F") else 1
    return w

for t in ["abc", "東京", "Ａ", "e\u0301", "👍"]:
    print(ascii(t), len(t), display_width(t))
# 'abc' 3 3
# '\u6771\u4eac' 2 4
# '\uff21' 1 2
# 'e\u0301' 2 1
# '\U0001f44d' 1 2
```

Pad with `s + " " * (width - display_width(s))`, not `str.ljust`. Rich/Textual (CLI and TUI Apps guide) do this correctly.

## 8. Sorting text

`sorted(words)` orders by code point: uppercase before lowercase, accented letters after `z`. `casefold` helps with case but not with accents.

```python
import locale

words = ["zebra", "Ącki", "Ćma", "Adam", "Zoë", "apple", "Czech", "Cząb", "Ceny"]
print(sorted(words))
# ['Adam', 'Ceny', 'Czech', 'Cząb', 'Zoë', 'apple', 'zebra', 'Ącki', 'Ćma']   code point order
print(sorted(words, key=str.casefold))
# ['Adam', 'apple', 'Ceny', 'Czech', 'Cząb', 'zebra', 'Zoë', 'Ącki', 'Ćma']   Ą, Ć still after z

locale.setlocale(locale.LC_COLLATE, "pl_PL.UTF-8")     # process-global; requires the locale installed
print(sorted(words, key=locale.strxfrm))
# ['Adam', 'apple', 'Ącki', 'Ceny', 'Cząb', 'Czech', 'Ćma', 'zebra', 'Zoë']
```

`strxfrm` depends on the OS's locale data (macOS and glibc differ, Alpine/musl barely collates). `setlocale` is global and not thread-safe: set it once at startup, or avoid it. For reproducible, per-call collation use PyICU (`icu.Collator.createInstance(icu.Locale("pl_PL"))`) or sort in the database with an explicit collation (Databases and SQL Guide).

## 9. Security: homoglyphs, bidi, invisible characters

```python
import unicodedata as ud

real, fake = "paypal", "p\u0430ypal"           # U+0430 is CYRILLIC SMALL LETTER A
print(real == fake, ud.name(fake[1]), fake.isascii())   # False CYRILLIC SMALL LETTER A False
```

NFKC does not fold Cyrillic `а` to Latin `a`: confusables need a policy, not a normalization form. Options in order of strength: restrict to ASCII, allow one script per identifier, use a confusables table (UTS #39, ICU `SpoofChecker`), and show domains as punycode (`"p\u0430ypal.com".encode("idna")` gives `b'xn--pypal-4ve.com'`).

Trojan Source (CVE-2021-42574): bidi controls (U+202A-202E, U+2066-2069) make source or log text display differently from how it executes/parses. Zero-width characters (U+200B, U+200D, U+FEFF) make visually identical keys unequal.

```python
import unicodedata as ud

_SUSPECT = {"Cf", "Cc", "Co", "Cs"}              # format, control, private use, surrogate

def suspicious(s: str, allow: str = "\t\n") -> list[tuple[int, str, str]]:
    return [
        (i, f"U+{ord(c):04X}", ud.name(c, "?"))
        for i, c in enumerate(s)
        if ud.category(c) in _SUSPECT and c not in allow
    ]

src = "access = 'user'\u202e \u2066# admin only\u2069 \u2066"
print(suspicious(src))
# [(15, 'U+202E', 'RIGHT-TO-LEFT OVERRIDE'), (17, 'U+2066', 'LEFT-TO-RIGHT ISOLATE'),
#  (30, 'U+2069', 'POP DIRECTIONAL ISOLATE'), (32, 'U+2066', 'LEFT-TO-RIGHT ISOLATE')]
print(suspicious("ad\u200bmin"))                 # [(2, 'U+200B', 'ZERO WIDTH SPACE')]
```

Caveat: ZWJ (`Cf`) is legitimate in emoji and Indic/Persian text: apply this to identifiers, code and config, not free text. Escape untrusted text before logging (`ascii(s)`): Secure Coding Guide.

## 10. Unicode-aware regex and number predicates

`str` patterns are Unicode-aware by default: `\w` matches any letter/digit/underscore in any script, and `\d` matches **any** `Nd` digit.

```python
import re

print(re.findall(r"\w+", "naïve café 東京 x_1"))            # ['naïve', 'café', '東京', 'x_1']
print(re.findall(r"\w+", "naïve café", re.ASCII))           # ['na', 've', 'caf']
print(re.findall(r"\d+", "123 ١٢٣ ４５"))                   # ['123', '١٢٣', '４５']
print(re.findall(r"[0-9]+", "123 ١٢٣"))                     # ['123']
print(int("١٢٣"), float("１.５"))                            # 123 1.5   int() accepts any Nd digit

print(bool(re.match(r"^[a-z]+$", "abc\n")))                 # True: $ matches before a trailing newline
print(re.fullmatch(r"[a-z]+", "abc\n"))                     # None
```

Validating an ID, port or phone number with `\d` accepts Arabic-Indic and fullwidth digits; use `[0-9]` or `re.ASCII`. Use `fullmatch` instead of `^...$`.

| `str` method | `"12"` | `"²"` | `"½"` | `"١٢"` | `"Ⅳ"` | `"一"` |
|---|---|---|---|---|---|---|
| `isdecimal()` | True | False | False | True | False | False |
| `isdigit()` | True | True | False | True | False | False |
| `isnumeric()` | True | True | True | True | True | True |

`int()` accepts exactly `isdecimal()` characters; `int("²")` raises `ValueError`, although `"²".isdigit()` is True. To validate input as an ASCII number: `s.isascii() and s.isdecimal()`.

Locale-aware number formatting: f-strings are locale-independent. `:n` and `locale.format_string` use the process locale (global state, same caveats as §8).

```python
import locale

print(f"{12345.678:,.2f}")                                          # 12,345.68  always
locale.setlocale(locale.LC_ALL, "pl_PL.UTF-8")
print(locale.format_string("%.2f", 12345.678, grouping=True))       # 12 345,68  (space is U+00A0)
print(f"{12345.678:n}")                                             # 12 345,7   (:n uses 6 sig. digits)
```

Never format numbers for machines (JSON, CSV for import, SQL) with locale functions. For user-facing formatting in web apps use Babel (`babel.numbers.format_decimal(x, locale="pl_PL")`) with an explicit locale per request.

# Part II: Time

## 11. Naive vs aware, always UTC inside

A naive `datetime` has no `tzinfo`: its meaning depends on who reads it. `.astimezone()` and `.timestamp()` silently assume the **machine's** local zone.

```python
from datetime import datetime, UTC

n = datetime(2026, 3, 29, 12, 0)                  # naive
print(n.tzinfo, n.astimezone(UTC), n.timestamp())
# None 2026-03-29 10:00:00+00:00 1774778400.0     (on a CEST machine; differs elsewhere)

try:
    n < datetime.now(UTC)
except TypeError as e:
    print(e)                                      # can't compare offset-naive and offset-aware datetimes
```

Rules: store and compute in UTC (aware), convert to a zone only at the display edge, reject naive input at API boundaries.

`datetime.utcnow()` and `utcfromtimestamp()` are deprecated since 3.12 because they return **naive** values that look local:

```python
import warnings
from datetime import datetime

warnings.simplefilter("always")
datetime.utcnow()
# DeprecationWarning: datetime.datetime.utcnow() is deprecated and scheduled for removal in a future version.
#   Use timezone-aware objects to represent datetimes in UTC: datetime.datetime.now(datetime.UTC).
datetime.utcfromtimestamp(0)
# DeprecationWarning: datetime.datetime.utcfromtimestamp() is deprecated ... Use ... datetime.datetime.fromtimestamp(timestamp, datetime.UTC).
```

A guard type that makes naive datetimes unrepresentable (Pydantic does the same with `AwareDatetime`, Web APIs with FastAPI Guide):

```python
from dataclasses import dataclass
from datetime import datetime, UTC

@dataclass(frozen=True, slots=True)
class Invoice:
    number: str
    issued_at: datetime

    def __post_init__(self) -> None:
        if self.issued_at.tzinfo is None or self.issued_at.utcoffset() is None:
            raise ValueError("issued_at must be timezone-aware")

try:
    Invoice("INV-2", datetime(2026, 12, 24, 9, 0))
except ValueError as e:
    print(e)                                                                    # issued_at must be timezone-aware
```

## 12. `zoneinfo`: IANA zones and conversion

`ZoneInfo` reads the system tz database (`zoneinfo.TZPATH`), falling back to the `tzdata` PyPI package. Windows has no system database: add `tzdata` to dependencies (Packaging and Project Setup Guide), as do slim Docker images.

```python
from datetime import datetime, UTC
from zoneinfo import ZoneInfo

WAW, NYC = ZoneInfo("Europe/Warsaw"), ZoneInfo("America/New_York")
meeting = datetime(2026, 12, 24, 18, 30, tzinfo=UTC)

print(meeting.astimezone(WAW))                         # 2026-12-24 19:30:00+01:00
print(meeting.astimezone(NYC))                         # 2026-12-24 13:30:00-05:00

print(meeting.replace(tzinfo=WAW))                     # 2026-12-24 18:30:00+01:00  (relabels: a different instant)
```

An unknown key raises `ZoneInfoNotFoundError` (`'No time zone found with key Mars/Olympus'`).

`astimezone(tz)` **converts** (same instant); `replace(tzinfo=tz)` **relabels** (different instant). No `pytz`-style `localize`/`normalize` with `zoneinfo`. Use IANA names, never abbreviations (`CET`, `IST` are ambiguous) or fixed offsets for user zones: offsets change with DST and law.

## 13. DST traps

Europe/Warsaw in 2026: clocks go 02:00 to 03:00 on **Mar 29** (a gap: 02:xx doesn't exist) and 03:00 to 02:00 on **Oct 25** (an overlap: 02:xx happens twice). `fold=0` means first occurrence, `fold=1` the second.

```python
from datetime import datetime, UTC
from zoneinfo import ZoneInfo

WAW = ZoneInfo("Europe/Warsaw")

gap = datetime(2026, 3, 29, 2, 30, tzinfo=WAW)           # does not exist
print(gap, gap.utcoffset())                               # 2026-03-29 02:30:00+01:00 1:00:00   (accepted silently!)
print(gap.astimezone(UTC))                                # 2026-03-29 01:30:00+00:00
print(gap.astimezone(UTC).astimezone(WAW))                # 2026-03-29 03:30:00+02:00   (round trip moved)

first = datetime(2026, 10, 25, 2, 30, tzinfo=WAW)         # ambiguous
second = first.replace(fold=1)
print(first, first.astimezone(UTC))                       # 2026-10-25 02:30:00+02:00 2026-10-25 00:30:00+00:00
print(second, second.astimezone(UTC))                     # 2026-10-25 02:30:00+01:00 2026-10-25 01:30:00+00:00
print(first == second, first.astimezone(UTC) == second.astimezone(UTC))   # True False
```

Same-zone comparison ignores `fold` and offset (`first == second` is True although they are an hour apart). Convert to UTC before comparing, sorting or subtracting. `datetime` never raises for non-existent times, so detect them yourself and decide a policy when user input is a local time:

```python
from datetime import datetime, UTC
from zoneinfo import ZoneInfo

def is_gap(d: datetime) -> bool:
    d0 = d.replace(fold=0)
    round_trip = d0.astimezone(UTC).astimezone(d.tzinfo)
    return round_trip.replace(tzinfo=None) != d.replace(tzinfo=None)

def is_ambiguous(d: datetime) -> bool:
    return not is_gap(d) and d.replace(fold=0).utcoffset() != d.replace(fold=1).utcoffset()

def local_to_utc(naive: datetime, tz: ZoneInfo, *, fold: int = 0) -> datetime:
    """Strict: reject non-existent local times, choose `fold` for ambiguous ones."""
    local = naive.replace(tzinfo=tz, fold=fold)
    if is_gap(local):
        raise ValueError(f"{naive} does not exist in {tz.key}")
    return local.astimezone(UTC)

WAW = ZoneInfo("Europe/Warsaw")
print(is_gap(datetime(2026, 3, 29, 2, 30, tzinfo=WAW)), is_ambiguous(datetime(2026, 10, 25, 2, 30, tzinfo=WAW)))   # True True
print(local_to_utc(datetime(2026, 10, 25, 2, 30), WAW, fold=1))    # 2026-10-25 01:30:00+00:00
try:
    local_to_utc(datetime(2026, 3, 29, 2, 30), WAW)
except ValueError as e:
    print(e)                                                        # 2026-03-29 02:30:00 does not exist in Europe/Warsaw
```

### Arithmetic: wall clock vs absolute time

Arithmetic on an aware datetime **in the same zone** is wall-clock arithmetic (`+ timedelta(days=1)` keeps 12:00 local, ignoring the 23-hour day). Arithmetic through UTC is absolute elapsed time.

```python
from datetime import datetime, timedelta, UTC
from zoneinfo import ZoneInfo

WAW, NYC = ZoneInfo("Europe/Warsaw"), ZoneInfo("America/New_York")
start = datetime(2026, 3, 28, 12, 0, tzinfo=WAW)                  # day before spring-forward

wall = start + timedelta(days=1)
print(wall, wall.utcoffset())                                      # 2026-03-29 12:00:00+02:00 2:00:00
absolute = (start.astimezone(UTC) + timedelta(days=1)).astimezone(WAW)
print(absolute)                                                    # 2026-03-29 13:00:00+02:00

end = datetime(2026, 3, 29, 12, 0, tzinfo=WAW)
print(end - start)                                                 # 1 day, 0:00:00  (same tzinfo: wall clock)
print(end.astimezone(UTC) - start.astimezone(UTC))                 # 23:00:00        (real elapsed time)
print(end - datetime(2026, 3, 28, 12, 0, tzinfo=NYC))              # 18:00:00        (different tzinfo objects: converts to UTC)
```

"Same time tomorrow" (a meeting, an alarm) is wall clock; "in 24 hours" (a token expiry, a retry) is absolute: compute it in UTC. Same-zone subtraction is the surprise: the same two instants give `1 day` or `23:00:00` depending on the tzinfo objects.

## 14. `timedelta` vs calendar arithmetic

`timedelta` is days + seconds + microseconds: no months or years. "One month later" is a calendar operation with clamping rules you must choose.

```python
import calendar
from datetime import date, timedelta

def add_months(d: date, n: int) -> date:
    y, m0 = divmod(d.month - 1 + n, 12)
    y, m = d.year + y, m0 + 1
    return d.replace(year=y, month=m, day=min(d.day, calendar.monthrange(y, m)[1]))

print(add_months(date(2026, 1, 31), 1))      # 2026-02-28   (clamped to month end)
print(add_months(date(2026, 12, 31), 2))     # 2027-02-28
print(date(2026, 1, 31) + timedelta(days=30))   # 2026-03-02   (not "next month")

try:
    date(2028, 2, 29).replace(year=2029)     # leap day anniversary
except ValueError as e:
    print(e)                                 # day 29 must be in range 1..28 for month 2 in year 2029
```

For rules beyond that (last Friday of the month, `rrule` recurrences, business days) use `python-dateutil` (`relativedelta(months=+1)` clamps like above) or `pandas`/`Polars` offsets for data. Subscriptions: store `anchor_day` (31) and compute the n-th renewal from the anchor, not from the previous (already clamped) date; otherwise Jan 31 drifts to the 28th forever.

`timedelta(seconds=-90)` is stored as `days=-1, seconds=86310`, so format via `total_seconds()`, never `.seconds`:

```python
from datetime import timedelta

def fmt_duration(td: timedelta) -> str:
    total = int(td.total_seconds())
    sign, total = ("-" if total < 0 else ""), abs(total)
    days, rest = divmod(total, 86_400)
    h, rest = divmod(rest, 3_600)
    m, s = divmod(rest, 60)
    return f"{sign}{f'{days}d ' if days else ''}{h:02}:{m:02}:{s:02}"

print(fmt_duration(timedelta(days=2, seconds=3725)))   # 2d 01:02:05
print(fmt_duration(timedelta(seconds=-90)))            # -00:01:30
```

## 15. Parsing and formatting

`fromisoformat` is much more capable since 3.11: accepts `Z`, basic format, week dates, fractional seconds (extra digits truncated), but not arbitrary formats.

```python
from datetime import datetime, UTC

for s in [
    "2026-12-24T10:00:00Z",
    "2026-12-24T10:00:00+01:00",
    "2026-12-24 10:00",
    "20261224T100000Z",
    "2026-12-24T10:00:00.123456789Z",
    "2026-W52-4",
    "24/12/2026",
]:
    try:
        print(f"{s:32} -> {datetime.fromisoformat(s).isoformat(timespec='microseconds')}")
    except ValueError as e:
        print(f"{s:32} -> ValueError: {e}")
# 2026-12-24T10:00:00Z             -> 2026-12-24T10:00:00.000000+00:00
# 2026-12-24T10:00:00+01:00        -> 2026-12-24T10:00:00.000000+01:00
# 2026-12-24 10:00                 -> 2026-12-24T10:00:00.000000        (naive!)
# 20261224T100000Z                 -> 2026-12-24T10:00:00.000000+00:00
# 2026-12-24T10:00:00.123456789Z   -> 2026-12-24T10:00:00.123456+00:00  (extra digits truncated)
# 2026-W52-4                       -> 2026-12-24T00:00:00.000000
# 24/12/2026                       -> ValueError: Invalid isoformat string: '24/12/2026'

dt = datetime(2026, 12, 24, 10, 0, tzinfo=UTC)
print(dt.isoformat(timespec="seconds").replace("+00:00", "Z"))  # 2026-12-24T10:00:00Z  (RFC 3339 style)
```

Naive input parses fine: validate `tzinfo` after parsing external data. RFC 3339 is the strict profile of ISO 8601 for timestamps (offset required); use it in APIs.

`strptime`/`strftime` pitfalls:

```python
from datetime import datetime, UTC
from zoneinfo import ZoneInfo

WAW = ZoneInfo("Europe/Warsaw")

# %z accepts +0100, +01:00 and Z; %Z parses a name but does NOT make the result aware
print(datetime.strptime("2026-12-24T10:00:00+0100", "%Y-%m-%dT%H:%M:%S%z"))   # 2026-12-24 10:00:00+01:00
print(datetime.strptime("2026-12-24T10:00:00Z", "%Y-%m-%dT%H:%M:%S%z"))       # 2026-12-24 10:00:00+00:00
print(datetime.strptime("2026-12-24 10:00 CET", "%Y-%m-%d %H:%M %Z").tzinfo)  # None  (CET silently dropped)

# strftime: %z/%Z are empty for naive values; %Z of a ZoneInfo is the abbreviation
print(datetime(2026, 12, 24, 10, tzinfo=WAW).strftime("%z|%Z"))               # +0100|CET
print(repr(datetime(2026, 12, 24, 10).strftime("%z|%Z")))                     # '|'
```

`%b`, `%a`, `%A`, `%B`, `%c`, `%x` depend on `LC_TIME`: under `de_DE` the `%b` of March is `März`, so an English `Mar` no longer parses. For wire formats (logs, APIs) keep `LC_TIME` at `C` and use numeric formats or `fromisoformat`.

```python
import locale
from datetime import datetime

locale.setlocale(locale.LC_ALL, "de_DE.UTF-8")
print(datetime(2026, 3, 1).strftime("%b %A"))                      # März Sonntag
try:
    datetime.strptime("Mar 1 2026", "%b %d %Y")
except ValueError as e:
    print(e)                                                       # time data 'Mar 1 2026' does not match format '%b %d %Y'
```

Dates without a year defaulted to 1900 (not a leap year, so `"29.02"` failed). **On 3.15 any `%d` format without a year raises `ValueError`** (observed; it was only a warning in earlier releases):

```python
from datetime import datetime

for fmt, s in [("%d.%m", "24.12"), ("%b %d", "Dec 24"), ("%m-%d", "12-24")]:
    try:
        datetime.strptime(s, fmt)
    except ValueError as e:
        print(fmt, "->", str(e)[:62])                     # Day of month directive '%d' may not be used without a year ...

# Supply a leap year explicitly so 02-29 parses, then pick the real year yourself
d = datetime.strptime("2000 02-29", "%Y %m-%d").date()
print(d)                                                   # 2000-02-29
```

For free-form human input ("tomorrow 5pm", "24 Dec") use `dateparser` / `dateutil.parser` (third-party) with explicit `PREFER_DATES_FROM` / default zone settings, or parse into a form-filled UI instead of text.

## 16. Timestamps and clocks

Unix timestamp = seconds since 1970-01-01T00:00:00Z, no zone, no leap seconds (Unix time ignores them; `datetime` cannot represent `23:59:60`).

```python
from datetime import datetime, UTC
from zoneinfo import ZoneInfo

ts = 1_800_000_000
print(datetime.fromtimestamp(ts, UTC))                            # 2027-01-15 08:00:00+00:00
print(datetime.fromtimestamp(ts, ZoneInfo("Europe/Warsaw")))      # 2027-01-15 09:00:00+01:00
print(datetime(2026, 12, 24, 10, tzinfo=UTC).timestamp())         # 1798106400.0

try:
    datetime.fromtimestamp(1_800_000_000_000, UTC)                # JS gives milliseconds: divide by 1000
except ValueError as e:
    print(e)                                                      # year must be in 1..9999, not 59009
```

`datetime(2026, 6, 30, 23, 59, 60)` raises `ValueError: second must be in 0..59, not 60`: leap seconds can't be represented, the OS smears or repeats a second. Never call `.timestamp()` on a naive datetime in a service: it silently uses the server's zone. Use `time.time_ns()` for integer nanoseconds.

Durations and timeouts: wall clock (`time.time()`, `datetime.now()`) jumps on NTP sync, manual change, VM resume and DST for naive times. `monotonic` never goes back; `perf_counter` has the best resolution.

`time.get_clock_info("time").adjustable` is `True`; for `monotonic` and `perf_counter` it is `False` (observed).

| Need | Use |
|---|---|
| Timestamp to store or send | `datetime.now(UTC)` / `time.time_ns()` |
| Benchmark, elapsed time | `time.perf_counter()` |
| Timeout, deadline, rate limit, cache TTL (in-process) | `time.monotonic()` |
| Duration across processes or restarts | stored UTC timestamps (monotonic origin is arbitrary) |

```python
import time
from collections.abc import Callable

def wait_until(predicate: Callable[[], bool], timeout: float, interval: float = 0.1) -> bool:
    deadline = time.monotonic() + timeout           # one deadline, not a decrementing counter
    while time.monotonic() < deadline:
        if predicate():
            return True
        time.sleep(min(interval, max(0.0, deadline - time.monotonic())))
    return predicate()

print(wait_until(lambda: False, timeout=0.2))   # False after ~0.2 s
```

## 17. `date` vs `datetime`, JSON, storage

`datetime` is a subclass of `date`, which causes subtle bugs:

```python
from datetime import date, datetime

print(isinstance(datetime.now(), date))                     # True
print(datetime(2026, 12, 24) == date(2026, 12, 24))         # False  (never equal, silently)
try:
    datetime(2026, 12, 24) < date(2026, 12, 25)
except TypeError as e:
    print(e)                                                # '<' not supported between instances of 'datetime.datetime' and 'datetime.date'
```

So `if when == deadline_date` quietly never matches; use `when.date()` explicitly (after converting to the right zone). Type-hint `date` and `datetime` precisely (Type Hints Guide).

JSON has no datetime type. Pick ISO 8601 with offset as the convention, convert explicitly at the boundary:

```python
import json
from datetime import datetime, UTC
from typing import Any

def encode(o: Any) -> str:
    if isinstance(o, datetime):
        if o.tzinfo is None:
            raise TypeError("naive datetime in payload")
        return o.astimezone(UTC).isoformat(timespec="seconds").replace("+00:00", "Z")
    raise TypeError(f"{type(o).__name__} is not JSON serializable")

payload = {"id": 7, "at": datetime(2026, 12, 24, 10, 0, tzinfo=UTC)}
text = json.dumps(payload, default=encode)
print(text)                                                              # {"id": 7, "at": "2026-12-24T10:00:00Z"}
print(datetime.fromisoformat(json.loads(text)["at"]))                    # 2026-12-24 10:00:00+00:00
```

Databases: use `timestamptz` (PostgreSQL) which stores UTC and converts on output; `timestamp` without zone is the naive trap. SQLite has no datetime type and its default adapters are deprecated since 3.12: store ISO 8601 text or integer epoch seconds (Databases and SQL Guide). Pydantic/FastAPI: `AwareDatetime` rejects naive input (FastAPI Guide).

## 18. Scheduling in local time: store zone + local time

Future events defined by humans ("every Monday 09:00 in Warsaw") must not be stored as a UTC instant or a fixed offset: DST shifts the UTC hour, and governments change rules (tzdata updates). Store the IANA zone name, the local wall time, and compute the UTC instant per occurrence.

```python
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta, UTC
from zoneinfo import ZoneInfo

@dataclass(frozen=True, slots=True)
class WeeklyMeeting:
    title: str
    weekday: int            # Monday = 0
    local_time: time        # naive wall time
    tz_name: str            # IANA key, not an offset

    def occurrences(self, start: date, count: int) -> list[datetime]:
        tz = ZoneInfo(self.tz_name)
        first = start + timedelta(days=(self.weekday - start.weekday()) % 7)
        out = []
        for i in range(count):
            day = first + timedelta(weeks=i)
            local = datetime.combine(day, self.local_time, tzinfo=tz)   # fold=0
            out.append(local.astimezone(UTC))
        return out

standup = WeeklyMeeting("Standup", weekday=0, local_time=time(9, 0), tz_name="Europe/Warsaw")
for utc in standup.occurrences(date(2026, 10, 19), 3):
    print(utc.isoformat(), "->", utc.astimezone(ZoneInfo("Europe/Warsaw")).strftime("%a %H:%M %z"))
# 2026-10-19T07:00:00+00:00 -> Mon 09:00 +0200
# 2026-10-26T08:00:00+00:00 -> Mon 09:00 +0100
# 2026-11-02T08:00:00+00:00 -> Mon 09:00 +0100
```

The UTC hour moved from 07:00 to 08:00 across the Oct 25 transition while the local time stayed 09:00. Daily 02:30 jobs hit gap/overlap days (§13): choose a policy (skip, run once at the first valid time, or run at 03:00) and test those dates. For cron-like infrastructure jobs, prefer UTC schedules so they run exactly once per interval. Sample dates for tests: 2026-03-29 and 2026-10-25 (Europe/Warsaw), 2026-03-08 and 2026-11-01 (America/New_York).

## 19. Testing time: inject a clock

Calling `datetime.now(UTC)` deep inside logic makes tests slow or flaky. Pass a clock in; production uses the real one, tests a fixed one. Libraries that patch the world (`time-machine`, `freezegun`) are covered in Testing Guide §6; injection needs none.

```python
from collections.abc import Callable
from dataclasses import dataclass
from datetime import datetime, timedelta, UTC

type Clock = Callable[[], datetime]

def system_clock() -> datetime:
    return datetime.now(UTC)

@dataclass(slots=True)
class Trial:
    started_at: datetime
    days: int = 14

    def expired(self, clock: Clock = system_clock) -> bool:
        return clock() >= self.started_at + timedelta(days=self.days)

@dataclass(slots=True)
class FakeClock:
    current: datetime

    def __call__(self) -> datetime:
        return self.current

    def advance(self, **kwargs: float) -> None:
        self.current += timedelta(**kwargs)

clock = FakeClock(datetime(2026, 12, 24, 9, 0, tzinfo=UTC))
trial = Trial(started_at=clock())
print(trial.expired(clock))        # False
clock.advance(days=13, hours=23)
print(trial.expired(clock))        # False
clock.advance(hours=1)
print(trial.expired(clock))        # True
```

Inject `time.monotonic` the same way (`Callable[[], float]`) to make timeout and retry tests instant. Test DST with explicit aware datetimes (§13, §18), not by changing the machine zone.

## 20. Cheat sheet

| Situation | Do | Don't |
|---|---|---|
| Text files | `encoding="utf-8"` always; Excel CSV via `utf-8-sig` | rely on defaults; `latin-1` as fallback |
| Unknown legacy bytes | strict UTF-8, then an explicit codec; `surrogateescape` to round trip | `errors="ignore"` |
| "Length" for users | grapheme clusters (`regex` `\X`), columns via `wcwidth` | `len()` for truncation or padding |
| Equality of user text | NFC (NFKC for identifiers) + `casefold()` | `==` / `lower()` on raw input |
| Usernames, slugs | NFKC, casefold, ASCII policy, reject `Cf`/`Cc`; NFD + drop `Mn` + map `ł đ ø ß` | mixed scripts, NFD alone |
| Regex digits/ids | `[0-9]`, `re.ASCII`, `fullmatch` | `\d`, `^...$` |
| Sort for humans | `locale.strxfrm` / PyICU / DB collation | `sorted()` on accented text |
| Now / store / send | `datetime.now(UTC)`, ISO 8601 with offset, `timestamptz` | `utcnow()`, naive values, local time |
| Display | `astimezone(ZoneInfo(user_zone))` | `replace(tzinfo=...)` to convert |
| Zones | IANA names + `tzdata` on Windows | `CET`, `+01:00` as user zone |
| Local time input | detect gap/ambiguity, set `fold` | assume every wall time exists |
| "Tomorrow same time" / "in 24 h" | same-zone `+ timedelta(days=1)` / UTC arithmetic | the other way round |
| Add months | clamp to month end or `relativedelta` | `timedelta(days=30)` |
| Parse timestamps | `fromisoformat`, then check `tzinfo` | `%Z`, year-less formats |
| Unix timestamps | `fromtimestamp(ts, UTC)`; seconds vs ms | `fromtimestamp(ts)`, naive `.timestamp()` |
| Timeouts, benchmarks | `monotonic()`, `perf_counter()` | `time.time()` differences |
| Recurring local events | zone name + local time, UTC per occurrence | one stored UTC instant |
| Tests | inject a clock; aware datetimes around 2026-03-29, 2026-10-25 | sleep, depend on `now()` |
