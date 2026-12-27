# Bash 5 Practical Guide

Oct 4, 2026

## 1. Script skeleton & strict mode

All snippets tested on GNU Bash 5.2.21.

```bash
#!/usr/bin/env bash
set -Eeuo pipefail          # -E ERR trap in funcs, -e exit on error, -u unset=error, pipefail
IFS=$'\n\t'                 # safer word splitting (note: "$*" now joins with newline)
shopt -s nullglob globstar  # empty globs vanish; ** recurses

(( BASH_VERSINFO[0] >= 5 )) || { echo "need bash 5+" >&2; exit 1; }

readonly SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_NAME="${0##*/}"
```

```bash
chmod +x script.sh
./script.sh            # run
bash -n script.sh      # syntax check only
bash -x script.sh      # trace
bash --version
echo "$BASH_VERSION"   # 5.2.21(1)-release
```

## 2. Variables & parameter expansion

Always quote: `"$var"`. No spaces around `=`.

```bash
name="Hello World"
f="/var/log/app/server.log.gz"

# Defaults
echo "${x:-def}"        # def if x unset or empty
echo "${x-def}"         # def only if x unset
: "${y:=assigned}"      # assign default
: "${REQ:?REQ is required}"   # abort with message if unset/empty
echo "${name:+set}"     # 'set' if name non-empty

# Length / substring
echo "${#name}"         # 11
echo "${name:6}"        # World
echo "${name:0:5}"      # Hello
echo "${name: -5}"      # World (space before -)

# Strip prefix/suffix (# shortest, ## longest; % shortest, %% longest)
echo "${f##*/}"         # server.log.gz   (basename)
echo "${f%/*}"          # /var/log/app    (dirname)
echo "${f%%.*}"         # /var/log/app/server
echo "${f##*.}"         # gz              (extension)

# Replace
echo "${name/o/0}"      # Hell0 World     (first)
echo "${name//o/0}"     # Hell0 W0rld     (all)
echo "${name/#Hello/Bye}"   # anchored start
echo "${name/%World/Earth}" # anchored end

# Case
echo "${name^^} ${name,,} ${name^}"
echo "${name@U} ${name@L} ${name@u}"   # Bash 5.1+

# Transformations
v="it's"; echo "${v@Q}"        # 'it'\''s'  (shell-quoted)
arr=(a b); echo "${arr[@]@A}"  # declare -a arr=([0]="a" [1]="b")
echo "${PS1@P}"                # expand prompt string

# Indirection
ref=name; echo "${!ref}"       # Hello World
echo "${!BASH_V*}"             # var names starting with BASH_V

# Trim whitespace (pure bash)
s="   trim me   "
s="${s#"${s%%[![:space:]]*}"}"
s="${s%"${s##*[![:space:]]}"}"   # -> "trim me"

# Declare
declare -r CONST=1      # readonly
declare -i n=5          # integer
declare -l lower="ABC"  # auto-lowercase -> abc
declare -u upper="abc"  # auto-uppercase -> ABC
declare -x EXPORTED=1   # export
declare -p name         # print definition
```

## 3. Arrays

### Indexed

```bash
a=(one two "three four")
a+=(five)                    # append
echo "${#a[@]}"              # 4  (count)
echo "${a[0]} ${a[-1]}"      # one five
echo "${!a[@]}"              # 0 1 2 3  (indices)
echo "${a[@]:1:2}"           # two three four  (slice)

for item in "${a[@]}"; do echo "$item"; done
for i in "${!a[@]}"; do printf '%s=%s\n' "$i" "${a[i]}"; done

unset 'a[1]'                 # leaves a gap: 0 2 3
a=("${a[@]}")                # reindex: 0 1 2

joined=$(IFS=,; echo "${a[*]}")      # join -> one,three four,five
IFS=, read -ra parts <<< "a,b,c"     # split
echo "${a[@]/#/pre-}"                # prefix every element
mapfile -t sorted < <(printf '%s\n' "${a[@]}" | sort)
```

### Associative

```bash
declare -A m=([k1]=v1 [k2]=v2)
m[k3]=v3
echo "${#m[@]}"                      # 3
for k in "${!m[@]}"; do echo "$k=${m[$k]}"; done   # order not guaranteed
[[ -v m[k1] ]] && echo "has k1"
unset 'm[k2]'

declare -A n=(k1 v1 k2 v2)           # Bash 5.1+ key/value list
echo "${m[@]@K}"                     # k1 "v1" k3 "v3"   (5.1+)
echo "${m[@]@k}"                     # k1 v1 k3 v3       (5.2+)
```

### Read lines into array

```bash
mapfile -t lines < file.txt          # = readarray
mapfile -t lines < <(cmd)            # from command
echo "${lines[2]}"
```

## 4. Arithmetic

Integer only. Floats: `bc` or `awk`.

```bash
x=7; y=2
echo $(( x + y )) $(( x / y )) $(( x % y )) $(( x ** y ))   # 9 3 1 49
(( x++ )); (( x += 5 ))
(( x > 5 )) && echo big              # (( )) returns exit status
echo $(( x > y ? x : y ))            # ternary
let "z = x * 2"

# Bases
echo $(( 16#ff )) $(( 2#1010 )) $(( 8#17 ))   # 255 10 15
printf '%x %o %d\n' 255 8 0x1f                 # ff 10 31

# Bitwise
echo $(( 1 << 4 )) $(( 6 & 3 )) $(( 6 | 3 )) $(( 6 ^ 3 ))  # 16 2 7 5

# Floats
echo "scale=3; 10/3" | bc            # 3.333
awk 'BEGIN{printf "%.2f\n", 10/3}'   # 3.33
printf '%.2f\n' 3.14159              # 3.14

# Random
echo $(( RANDOM % 100 ))             # 0-32767 source
echo $(( SRANDOM % 100 ))            # 32-bit, Bash 5.1+
```

## 5. Tests & conditionals

Use `[[ ]]` for strings/files, `(( ))` for numbers.

```bash
if [[ -f $f ]]; then ...; elif [[ -d $f ]]; then ...; else ...; fi

# Strings
[[ -z $s ]]          # empty
[[ -n $s ]]          # non-empty
[[ $a == "$b" ]]     # equal (quoted RHS = literal)
[[ $s == v1.* ]]     # glob match (unquoted RHS)
[[ $a < $b ]]        # lexical

# Numbers
(( a > b ))
[[ $a -gt $b ]]      # -eq -ne -lt -le -gt -ge

# Files
[[ -e $p ]]  # exists      [[ -f $p ]]  # regular file
[[ -d $p ]]  # directory   [[ -L $p ]]  # symlink
[[ -r $p ]]  # readable    [[ -w $p ]]  # writable
[[ -x $p ]]  # executable  [[ -s $p ]]  # non-empty
[[ $a -nt $b ]]          # a newer than b

# Variables
[[ -v VAR ]]             # is set

# Logic
[[ -f $f && -r $f ]]; [[ ! -s $f ]]; [[ $x == a || $x == b ]]

# Regex + captures
s="v1.22.3"
if [[ $s =~ ^v([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  echo "${BASH_REMATCH[1]}"   # 1
fi
re='^[a-z]+@[a-z]+\.[a-z]{2,}$'; [[ $email =~ $re ]]   # keep regex in var, unquoted

# case
case "$1" in
  start|run) echo start ;;
  stop)      echo stop ;;
  *.txt)     echo text file ;;
  [0-9]*)    echo starts with digit ;;
  *)         echo "unknown" >&2; exit 1 ;;
esac

# Short-circuit
mkdir -p out && cd out || exit 1
command -v jq >/dev/null || { echo "jq missing" >&2; exit 1; }
```

## 6. Loops

```bash
for i in {1..3}; do echo "$i"; done          # 1 2 3
for i in {0..10..5}; do echo "$i"; done      # 0 5 10
for ((i=0; i<3; i++)); do echo "$i"; done
for f in ./*.log; do echo "$f"; done         # glob, never $(ls)
for f in **/*.sh; do ...; done                # needs shopt -s globstar

n=0; until (( n >= 3 )); do (( n++ )); done
while true; do ...; sleep 1; done

# break / continue
for i in {1..10}; do (( i % 2 )) && continue; (( i > 6 )) && break; echo "$i"; done

# Read file line by line (safe)
while IFS= read -r line; do echo "$line"; done < file.txt

# Include last line without trailing newline
while IFS= read -r line || [[ -n $line ]]; do ...; done < file.txt

# Split fields
while IFS=: read -r user _ uid _; do echo "$user $uid"; done < /etc/passwd

# Null-delimited (filenames with spaces/newlines)
while IFS= read -r -d '' f; do echo "$f"; done < <(find . -type f -print0)
```

### Pipe subshell trap

```bash
count=0; printf '1\n2\n' | while read -r _; do ((count++)); done
echo $count      # 0  (loop ran in subshell)

count=0; while read -r _; do ((count++)); done < <(printf '1\n2\n')
echo $count      # 2  (process substitution)

shopt -s lastpipe   # scripts only (job control off): last pipe stage in current shell
```

### Empty glob

```bash
for f in *.nomatch; do echo "$f"; done   # prints literal '*.nomatch'
shopt -s nullglob                        # now loop doesn't run
```

## 7. Functions

`return` = exit status (0–255). Output data via stdout or a nameref.

```bash
greet() {
  local name=${1:?name required} greeting=${2:-Hello}
  printf '%s, %s!\n' "$greeting" "$name"
}
greet Bob            # Hello, Bob!
r=$(greet Zed)       # capture output

# Boolean function
is_even() { (( $1 % 2 == 0 )); }
is_even 4 && echo even

# Arguments
args() {
  echo "$#"          # count
  echo "$1 ${!#}"    # first, last
  for a in "$@"; do printf '<%s>' "$a"; done   # always "$@"
}

# Return via nameref (no subshell)
upper() { local -n _out=$1; _out=${2^^}; }
upper res hello; echo "$res"        # HELLO

addkv() { local -n _m=$1; _m[$2]=$3; }
declare -A cfg=(); addkv cfg port 8080

# Scope shell options to the function
relaxed() { local -; set +e; false; echo "still running"; }

# Introspection
where() { echo "${FUNCNAME[0]} called from line ${BASH_LINENO[0]}"; }

# Export to child shells
export -f greet; bash -c 'greet Kid'
```

## 8. I/O & redirection

```bash
cmd > out.txt          # stdout, overwrite
cmd >> out.txt         # append
cmd 2> err.txt         # stderr
cmd > out 2>&1         # both (order matters)
cmd &> both.txt        # both, bash shorthand
cmd &>> both.txt       # both, append
cmd 2>&1 >/dev/null    # keep only stderr in pipe
cmd < in.txt           # stdin from file
echo "msg" >&2         # print to stderr
set -o noclobber; cmd >| out.txt   # force overwrite when noclobber on

# Here-doc (expands vars)
cat <<EOF
Home: $HOME
EOF

# Here-doc literal + strip leading TABs
cat <<-'EOF'
	literal $HOME
	EOF

# Here-string
tr a-z A-Z <<< "here string"
read -r first rest <<< "one two three"

# Process substitution
diff <(sort a.txt) <(sort b.txt)
cmd | tee >(gzip > log.gz) > /dev/null

# Custom file descriptors
exec 3> fd3.txt; echo "to fd3" >&3; exec 3>&-     # open, write, close
exec {fd}< input.txt; read -r -u "$fd" line; exec {fd}<&-   # auto-allocated fd

# Redirect whole script output
exec > >(tee -a run.log) 2>&1

# Group redirect
{ echo a; echo b; } > ab.txt

# printf > echo
printf '%-8s|%5d|%.2f\n' name 42 3.14159
printf -v padded '%03d' 7            # 007 into variable
printf '%(%Y-%m-%d %H:%M:%S)T\n' -1  # current time, no date(1)
printf '%q\n' "a b'c"                # shell-escape

# Prompt input
read -rp "Name: " name
read -rsp "Password: " pw; echo      # silent
read -rt 5 -p "Quick (5s): " ans || echo timeout
read -rn1 -p "Continue? [y/N] " yn
```

## 9. Argument parsing

```bash
$0  $1..$9  ${10}   # script name, positional args
$#                  # count
"$@"                # all args, each preserved — use this
"$*"                # all args as one string (joined by IFS[0])
shift; shift 2      # drop first arg(s)
set -- a b c        # reset positional params
```

### Short options: getopts

```bash
verbose=0 out="" num=1
while getopts ":vo:n:h" opt; do        # leading ':' = silent errors; 'o:' takes value
  case $opt in
    v) verbose=1 ;;
    o) out=$OPTARG ;;
    n) num=$OPTARG ;;
    h) usage; exit 0 ;;
    :) echo "-$OPTARG needs a value" >&2; exit 2 ;;
    \?) echo "bad option -$OPTARG" >&2; exit 2 ;;
  esac
done
shift $((OPTIND - 1))                  # "$@" = remaining args
```

### Long + short options: manual loop

```bash
verbose=0 dry=0 out="" files=()
while (( $# )); do
  case $1 in
    -v|--verbose)  verbose=1 ;;
    -n|--dry-run)  dry=1 ;;
    -o|--output)   out=${2:?--output needs a value}; shift ;;
    --output=*)    out=${1#*=} ;;
    --)            shift; files+=("$@"); break ;;
    -*)            echo "unknown: $1" >&2; exit 2 ;;
    *)             files+=("$1") ;;
  esac
  shift
done
```

```bash
./s.sh --verbose --output=x.txt a -n b -- -c
# v=1 dry=1 out=x.txt files=a b -c
```

## 10. Error handling & traps

`0` = success, `1–125` = error, `126` not executable, `127` not found, `128+N` killed by signal N (`130` = Ctrl-C).

```bash
tmpdir=$(mktemp -d)
cleanup() { local rc=$?; rm -rf -- "$tmpdir"; exit "$rc"; }
trap cleanup EXIT                                   # always runs
trap 'echo "ERR line $LINENO: $BASH_COMMAND (rc=$?)" >&2' ERR
trap 'echo "interrupted" >&2; exit 130' INT TERM
trap - INT                                          # reset
trap '' HUP                                         # ignore

die() { echo "${0##*/}: $*" >&2; exit 1; }
[[ -r $cfg ]] || die "cannot read $cfg"

# Capture exit code without tripping set -e
rc=0; some_cmd || rc=$?
if ! grep -q pattern file; then echo "not found"; fi
out=$(cmd) || die "cmd failed"

# Per-stage pipeline status
cmd1 | cmd2 | cmd3 || echo "${PIPESTATUS[*]}"   # e.g. 0 1 0

# Retry helper
retry() {
  local n=$1 d=$2 i; shift 2
  for ((i=1; i<=n; i++)); do "$@" && return 0; sleep "$d"; done
  return 1
}
retry 5 2 curl -fsS https://example.com
```

### set -e gotchas

```bash
local x=$(false)        # NOT caught: 'local' returns 0. Split it:
local x; x=$(false)     # caught
f() { false; echo hi; }; f || true   # -e ignored inside f when called in || / if / &&
(( i++ ))               # exits when i was 0 (expression = 0). Use: (( i++ )) || true  or  (( ++i ))
```

## 11. Processes & jobs

```bash
sleep 10 &             # background
pid=$!                 # last bg PID
wait "$pid"; echo $?   # wait + its exit code
jobs -l; fg %1; bg %1; kill %1
echo "$$ $BASHPID"     # script PID vs current (sub)shell PID

# Run in parallel, collect results as they finish (wait -p: Bash 5.1+)
pids=()
for h in web1 web2 web3; do ping -c1 "$h" &>/dev/null & pids+=($!); done
for _ in "${pids[@]}"; do
  wait -n -p done_pid; rc=$?
  echo "pid $done_pid finished rc=$rc"
done

# Limit concurrency to N
max=4
for f in *.png; do
  convert "$f" "${f%.png}.jpg" &
  (( $(jobs -rp | wc -l) >= max )) && wait -n
done
wait

# Or let xargs do it
printf '%s\0' *.png | xargs -0 -P 4 -I{} convert {} {}.jpg

# Timeout
timeout 5 long_cmd; (( $? == 124 )) && echo "timed out"

# Subshell: isolated cwd/vars
( cd /tmp && do_stuff )

# Coprocess (two-way pipe)
coproc BC { bc -l; }
echo "2^10" >&"${BC[1]}"; read -r ans <&"${BC[0]}"   # 1024
kill "$BC_PID"

# Detach
nohup long_cmd > out.log 2>&1 & disown

# Lock: only one instance
exec 9>/tmp/myscript.lock
flock -n 9 || { echo "already running" >&2; exit 1; }
```

## 12. Bash 5.x features

Latest release: Bash 5.3 (July 5, 2025) per [LWN](https://lwn.net/Articles/1029079). 5.3 rows are from its release notes, not tested here (test shell = 5.2).

| Version | Feature | Example |
| --- | --- | --- |
| 5.3 | Command substitution without fork | `x=${ date; }` |
| 5.3 | Value-substitution into `REPLY` | `x=${\| REPLY=hi; }` |
| 5.3 | `GLOBSORT` glob ordering | `GLOBSORT=-mtime; ls_new=(*)` |
| 5.3 | `BASH_MONOSECONDS` monotonic clock | `echo $BASH_MONOSECONDS` |
| 5.3 | `BASH_TRAPSIG` signal number in trap | `trap 'echo $BASH_TRAPSIG' INT` |
| 5.3 | `source -p PATH` | `source -p ./lib util.sh` |
| 5.3 | `read -E` readline + completion | `read -E -p "> " cmd` |
| 5.2 | `&` in `${var//pat/rep}` = match (`patsub_replacement`) | `${s//o/[&]}` → `f[o][o] bar` |
| 5.2 | `${arr[@]@k}` key value list | `k1 v1 k2 v2` |
| 5.2 | `globskipdots` (`.*` skips `.` and `..`) | `shopt -s globskipdots` |
| 5.1 | `SRANDOM` 32-bit random | `$(( SRANDOM % 1000 ))` |
| 5.1 | `wait -p VAR` PID of finished job | `wait -n -p pid` |
| 5.1 | `@U @u @L @K` transforms | `${v@U}` |
| 5.1 | Assoc array key/value list | `declare -A m=(k1 v1 k2 v2)` |
| 5.0 | `EPOCHSECONDS` | `echo $EPOCHSECONDS` |
| 5.0 | `EPOCHREALTIME` (µs) | `echo $EPOCHREALTIME` |
| 5.0 | `BASH_ARGV0` sets `$0` | `BASH_ARGV0=worker` |

```bash
# Timing without date(1)
start=$EPOCHREALTIME; work; end=$EPOCHREALTIME
awk -v s="$start" -v e="$end" 'BEGIN{printf "%.3fs\n", e-s}'

# Log timestamps
log() { printf '%(%F %T)T [%s] %s\n' "$EPOCHSECONDS" "$1" "${*:2}" >&2; }
log INFO "started"

# Wrap matches
s="foo bar"; echo "${s//o/[&]}"     # f[o][o] bar
shopt -u patsub_replacement          # disable if old scripts use literal &
```

## 13. Text processing toolbox

Sample `access.log` columns: `ip method path status bytes`.

```bash
# grep
grep -c ' 200 ' access.log                 # count lines
grep -E ' [45][0-9]{2} ' access.log        # extended regex
grep -v DEBUG app.log                      # invert
grep -i error app.log                      # case-insensitive
grep -oE '^[0-9.]+' access.log             # only the match
grep -rn --include='*.sh' 'set -e' .       # recursive, with line numbers
grep -q pattern file && echo found         # silent test

# Count / rank
grep -oE '^[0-9.]+' access.log | sort | uniq -c | sort -rn | head   # top IPs
sort -k5,5nr access.log | head -1          # sort by column 5, numeric, desc
sort -u file; sort -t, -k2 file.csv        # unique; CSV by column 2
comm -12 <(sort a) <(sort b)               # lines in both

# awk
awk '{print $1, $3}' access.log
awk '$4 >= 400 {print $1, $3, $4}' access.log        # filter
awk '{sum += $5} END {print sum, sum/NR}' access.log # total, avg
awk '{b[$1] += $5} END {for (ip in b) print ip, b[ip]}' access.log   # group by
awk -F, 'NR > 1 {print $2}' data.csv                 # CSV, skip header
awk -v t="$thr" '$5 > t' access.log                  # pass shell var

# sed
sed -n '2,3p' file               # print lines 2-3
sed 's/old/new/g' file           # replace all
sed -E 's/^([0-9.]+) .*/\1/' f   # capture group
sed -i.bak '/404/d' file         # in-place delete, keep .bak
sed -i '1i # header' file        # insert line 1

# cut / tr / paste / column
cut -d' ' -f1,3 access.log
cut -c1-10 file
tr -s ' ' < file                 # squeeze spaces
tr '[:lower:]' '[:upper:]' < f
tr -d '\r' < win.txt > unix.txt  # strip CRLF
paste -sd+ nums.txt | bc         # sum a column
column -t access.log             # align columns

# find + xargs
find . -type f -name '*.log' -mtime -1 -size +1M
find . -name '*.tmp' -delete
find . -type f -name '*.log' -print0 | xargs -0 wc -c
find . -name '*.txt' -exec sed -i 's/a/b/' {} +

# JSON
jq -r '.items[] | select(.status=="ok") | .name' data.json
curl -fsS https://api.example.com/x | jq '.count'
```

## 14. Debugging & linting

```bash
bash -n script.sh                # syntax check (rc=2 on error)
bash -x script.sh                # trace every command
set -x; ...; set +x              # trace a block
set -v                           # print lines as read

# Rich trace prefix (single quotes = expand at trace time)
export PS4='+ ${BASH_SOURCE##*/}:${LINENO}:${FUNCNAME[0]:-main}: '

# Trace to file, keep stderr clean
exec 5> trace.log; BASH_XTRACEFD=5; set -x

# Toggle with env var
[[ ${DEBUG:-0} == 1 ]] && set -x      # DEBUG=1 ./script.sh

# Inspect
declare -p var; declare -f func; type cmd; caller

# Lint
shellcheck script.sh             # apt/dnf/brew install shellcheck
shellcheck -x -S warning *.sh    # follow sources, warnings+
shfmt -i 2 -w script.sh          # formatter
```

### Common pitfalls

| Wrong | Right |
| --- | --- |
| `for f in $(ls *.txt)` | `for f in *.txt` |
| `cat file \| while read line` | `while IFS= read -r line; do ...; done < file` |
| `rm -rf $dir/*` | `rm -rf -- "${dir:?}"/*` |
| `[ $a == $b ]` | `[[ $a == "$b" ]]` |
| `echo $var` | `printf '%s\n' "$var"` |
| `cd dir; rm *` | `cd dir \|\| exit 1; rm ./*` |
| `local x=$(cmd)` | `local x; x=$(cmd)` |
| `` `cmd` `` | `$(cmd)` |
| `if [ $(grep -c x f) -gt 0 ]` | `if grep -q x f` |
| `cmd > f 2>&1 &` then use `$?` | `wait "$!"; rc=$?` |

## 15. Production script template

Tested: dry-run, verbose, missing args, unknown option, failing command (ERR → cleanup → rc 1).

```bash
#!/usr/bin/env bash
# name: template.sh — short description
# usage: ./template.sh [-v] [-n] [-o DIR] FILE...
set -Eeuo pipefail
shopt -s nullglob
IFS=$'\n\t'

(( BASH_VERSINFO[0] >= 5 )) || { echo "bash 5+ required" >&2; exit 1; }

readonly SCRIPT_NAME=${0##*/}
readonly SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

VERBOSE=0 DRY_RUN=0 OUT_DIR=./out
FILES=()

log()  { local IFS=" "; printf '%(%F %T)T [%s] %s\n' "$EPOCHSECONDS" "$1" "${*:2}" >&2; }
info() { log INFO "$@"; }
warn() { log WARN "$@"; }
dbg()  { (( VERBOSE )) && log DEBUG "$@" || true; }
die()  { log ERROR "$@"; exit 1; }
run()  { local IFS=" "; dbg "run: $*"; (( DRY_RUN )) && { info "[dry-run] $*"; return 0; }; "$@"; }

usage() {
  cat <<USAGE
Usage: $SCRIPT_NAME [options] FILE...
  -o, --output DIR   output dir (default: $OUT_DIR)
  -n, --dry-run      print actions only
  -v, --verbose      debug logs
  -h, --help         this help
USAGE
}

TMP_DIR=""
cleanup() {
  local rc=$?
  [[ -n $TMP_DIR ]] && rm -rf -- "$TMP_DIR"
  (( rc )) && warn "exited with $rc"
  exit "$rc"
}
trap cleanup EXIT
trap 'die "failed at line $LINENO: $BASH_COMMAND"' ERR
trap 'warn "interrupted"; exit 130' INT TERM

parse_args() {
  while (( $# )); do
    case $1 in
      -o|--output)  OUT_DIR=${2:?--output needs a value}; shift ;;
      --output=*)   OUT_DIR=${1#*=} ;;
      -n|--dry-run) DRY_RUN=1 ;;
      -v|--verbose) VERBOSE=1 ;;
      -h|--help)    usage; exit 0 ;;
      --)           shift; FILES+=("$@"); break ;;
      -*)           usage >&2; die "unknown option: $1" ;;
      *)            FILES+=("$1") ;;
    esac
    shift
  done
  (( ${#FILES[@]} )) || { usage >&2; die "no input files"; }
}

process() {
  local f=$1 lines
  [[ -r $f ]] || { warn "skip unreadable: $f"; return 0; }
  lines=$(wc -l < "$f")
  info "$f: $lines lines"
  run cp -- "$f" "$OUT_DIR/"
}

main() {
  parse_args "$@"
  TMP_DIR=$(mktemp -d)
  dbg "tmp=$TMP_DIR out=$OUT_DIR"
  run mkdir -p -- "$OUT_DIR"
  local f
  for f in "${FILES[@]}"; do process "$f"; done
  info "done: ${#FILES[@]} file(s)"
}

main "$@"
```

```bash
./template.sh -v -n -o /tmp/out a.log b.log   # verbose dry run
# 2026-10-04 20:15:50 [DEBUG] run: mkdir -p -- /tmp/out
# 2026-10-04 20:15:50 [INFO] [dry-run] mkdir -p -- /tmp/out
```

## Sources

- [LWN: Bash 5.3 released](https://lwn.net/Articles/1029079) — 5.3 feature list
- `man bash`, `help <builtin>` — local reference
