# Bash Toolbox

Oct 5, 2026 · @Den

`toolbox.sh`: a sourceable library of Bash 5 helpers. Each function shown with usage and real output (GNU Bash 5.2.21).

## 1. Quick start

Full file: `claude/toolbox.sh` in the Bash learning project.

```bash
#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/toolbox.sh"
tb_strict                       # set -Eeuo pipefail + stack trace on error

require_cmd curl jq
fs_tempdir work                 # $work auto-deleted on exit
timer_start

retry 3 1 curl -fsS -o "$work/data.json" https://example.com/api
log_info "fetched $(fmt_bytes "$(fs_size "$work/data.json")") in $(timer_elapsed)"
```

### Conventions

- Bash 5+. Sourcing twice is a no-op.
- Does not change your shell options (`tb_strict` is opt-in).
- Logs go to stderr; data goes to stdout.
- Predicates (`is_*`, `str_contains`, …) return status only.
- Functions that set a variable or array take its NAME (nameref): `str_split , "$csv" parts`.
- Env knobs: `LOG_LEVEL=DEBUG|INFO|WARN|ERROR`, `NO_COLOR=1`, `DRY_RUN=1`, `ASSUME_YES=1`.

## 2. Logging & errors

```bash
: "${LOG_LEVEL:=INFO}"
declare -gA _TB_LEVELS=([DEBUG]=0 [INFO]=1 [WARN]=2 [ERROR]=3)
declare -gA _TB_COLORS=([DEBUG]=$'\e[2m' [INFO]=$'\e[34m' [WARN]=$'\e[33m' [ERROR]=$'\e[31m')

log() {  # log LEVEL message...
  local IFS=' ' level=${1^^} c='' r=''
  shift
  (( ${_TB_LEVELS[$level]:-1} >= ${_TB_LEVELS[${LOG_LEVEL^^}]:-1} )) || return 0
  if [[ -t 2 && -z ${NO_COLOR:-} ]]; then c=${_TB_COLORS[$level]:-}; r=$'\e[0m'; fi
  printf '%s%(%F %T)T %-5s%s %s\n' "$c" -1 "$level" "$r" "$*" >&2
}
log_debug() { log DEBUG "$@"; }
log_info()  { log INFO "$@"; }
log_warn()  { log WARN "$@"; }
log_error() { log ERROR "$@"; }
die()       { log ERROR "$@"; exit "${DIE_CODE:-1}"; }

tb_strict() {  # strict mode + stack trace on first failing command
  set -Eeuo pipefail
  trap '_tb_on_err $? "$BASH_COMMAND"' ERR
}
_tb_on_err() {
  local rc=$1 cmd=$2 i
  trap - ERR
  log_error "failed (rc=$rc): $cmd"
  for (( i = 1; i < ${#FUNCNAME[@]}; i++ )); do
    log_error "  at ${FUNCNAME[i]} (${BASH_SOURCE[i]##*/}:${BASH_LINENO[i-1]})"
  done
}
```

```bash
log_info "server" "started" "on port 8080"
# 2026-10-05 10:41:56 INFO  server started on port 8080
log_debug "hidden at INFO"                  # (nothing)
LOG_LEVEL=DEBUG log_debug "shown"
# 2026-10-05 10:41:56 DEBUG shown
log_warn "disk 91% full"
# 2026-10-05 10:41:56 WARN  disk 91% full
DIE_CODE=3 die "custom code"                # logs ERROR, exit 3
```

```bash
# tb_strict stack trace
source toolbox.sh; tb_strict
load_config() { parse_file /nope; }
parse_file()  { cat "$1" >/dev/null; }
run_app()     { load_config; }
run_app
# cat: /nope: No such file or directory
# ... ERROR failed (rc=1): cat "$1" > /dev/null
# ... ERROR   at parse_file (app.sh:4)
# ... ERROR   at load_config (app.sh:3)
# ... ERROR   at run_app (app.sh:5)
# ... ERROR   at main (app.sh:6)
```

Notes: `local IFS=' '` keeps `$*` space-joined even if the caller set `IFS=$'\n\t'`. `log` returns 0 when filtered, so it is safe under `set -e`. Colors only when stderr is a terminal and `NO_COLOR` is unset.

## 3. Guards & validation

```bash
require_cmd() {  # require_cmd cmd...
  local IFS=' ' c missing=()
  for c; do command -v "$c" >/dev/null 2>&1 || missing+=("$c"); done
  (( ${#missing[@]} == 0 )) || die "missing command(s): ${missing[*]}"
}
require_root() { (( EUID == 0 )) || die "must run as root"; }
require_vars() {  # require_vars VAR...
  local v
  for v; do [[ -n ${!v:-} ]] || die "required variable not set: $v"; done
}
is_int()   { [[ $1 =~ ^-?[0-9]+$ ]]; }
is_uint()  { [[ $1 =~ ^[0-9]+$ ]]; }
is_float() { [[ $1 =~ ^-?[0-9]*\.?[0-9]+$ ]]; }
is_true()  { [[ ${1,,} =~ ^(1|y|yes|true|on)$ ]]; }
is_func()  { [[ $(type -t "$1") == function ]]; }
is_tty()   { [[ -t 1 ]]; }

confirm() {  # confirm [PROMPT] [DEFAULT y|n] -> 0 on yes
  local prompt=${1:-Continue?} def=${2:-n} hint='[y/N]' reply
  is_true "${ASSUME_YES:-0}" && return 0
  [[ $def == [Yy]* ]] && hint='[Y/n]'
  if [[ ! -t 0 ]]; then [[ $def == [Yy]* ]]; return; fi
  read -r -p "$prompt $hint " reply
  [[ ${reply:-$def} =~ ^[Yy]([Ee][Ss])?$ ]]
}

version_ge() {  # version_ge A B -> 0 if A >= B (needs sort -V)
  [[ $(printf '%s\n' "$1" "$2" | sort -V | head -n1) == "$2" ]]
}
```

```bash
require_cmd jq nosuchtool othertool
# ... ERROR missing command(s): nosuchtool othertool        (exit 1)
API_URL=https://x; require_vars API_URL API_TOKEN
# ... ERROR required variable not set: API_TOKEN

is_int 42; is_int -7; is_uint 007     # all true
is_int 3.14 || is_float 3.14          # float
is_true yes; is_true On; is_true 1    # true
is_true no;  is_true ""               # false

confirm "Delete?" && rm -rf -- "$dir"  # [y/N]; non-interactive -> default
confirm "Proceed?" y                  # [Y/n]
ASSUME_YES=1 ./deploy.sh              # skip all prompts

version_ge 1.10.0 1.9.3  # true  (not a string compare)
version_ge 1.2 1.10      # false
version_ge "$BASH_VERSION" 5.1 || die "need bash 5.1"
```

Note: `is_int 007` is true, but `$(( 007 ))` is octal — use `$(( 10#$v ))`.

## 4. Strings

```bash
str_trim() {
  local s=$1
  s=${s#"${s%%[![:space:]]*}"}
  s=${s%"${s##*[![:space:]]}"}
  printf '%s\n' "$s"
}
str_lower()       { printf '%s\n' "${1,,}"; }
str_upper()       { printf '%s\n' "${1^^}"; }
str_contains()    { [[ $1 == *"$2"* ]]; }
str_starts_with() { [[ $1 == "$2"* ]]; }
str_ends_with()   { [[ $1 == *"$2" ]]; }

str_repeat() {  # str_repeat STR N
  local out
  printf -v out '%*s' "$2" ''
  printf '%s\n' "${out// /"$1"}"
}

str_join() {  # str_join SEP item...
  local sep=$1
  shift
  (( $# )) || { printf '\n'; return 0; }
  local first=$1
  shift
  printf '%s' "$first" "${@/#/"$sep"}"
  printf '\n'
}

str_split() {  # str_split SEP STRING ARRAYNAME
  local __sep=$1 __s=$2
  local -n __out=$3
  __out=()
  [[ -z $__s ]] && return 0
  while [[ $__s == *"$__sep"* ]]; do
    __out+=("${__s%%"$__sep"*}")
    __s=${__s#*"$__sep"}
  done
  __out+=("$__s")
}

str_slug() {  # "Héllo, Wörld!" -> hello-world
  local s
  s=$(LC_ALL=C.UTF-8 iconv -f UTF-8 -t ASCII//TRANSLIT <<< "$1" 2>/dev/null) || s=$1
  s=${s,,}
  s=${s//[^a-z0-9]/-}
  while [[ $s == *--* ]]; do s=${s//--/-}; done
  s=${s#-}
  s=${s%-}
  printf '%s\n' "$s"
}

str_urlencode() {
  local LC_ALL=C s=$1 out='' c i
  for (( i = 0; i < ${#s}; i++ )); do
    c=${s:i:1}
    case $c in
      [a-zA-Z0-9.~_-]) out+=$c ;;
      *) printf -v c '%%%02X' "'$c"; out+=$c ;;
    esac
  done
  printf '%s\n' "$out"
}

str_random() {  # str_random [LEN] — ids/tokens; use openssl rand for secrets
  local n=${1:-16} chars='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789' out='' i
  for (( i = 0; i < n; i++ )); do out+=${chars:SRANDOM % ${#chars}:1}; done
  printf '%s\n' "$out"
}

json_escape() {  # json_escape STR -> "quoted JSON string"
  local s=$1 bs='\' q='"'
  s=${s//"$bs"/"$bs$bs"}
  s=${s//"$q"/"$bs$q"}
  s=${s//$'\n'/"${bs}n"}
  s=${s//$'\r'/"${bs}r"}
  s=${s//$'\t'/"${bs}t"}
  printf '"%s"\n' "$s"
}
```

```bash
str_trim $'  \t hello world \n '      # hello world
str_contains "a*b" "*"                # true (literal *, not glob)
str_repeat "=" 20                     # ====================
str_repeat "-&" 4                     # -&-&-&-&
str_join ", " a "b c" d               # a, b c, d
str_join "/" usr local bin            # usr/local/bin

str_split "," "a,b c,,d" parts
declare -p parts      # ([0]="a" [1]="b c" [2]="" [3]="d")
str_split "::" "x::y::z" p2           # multi-char separator -> x y z

str_slug "Hello, World! Ünïcode -- Test_2026"   # hello-world-unicode-test-2026
str_slug "  Café   Crème  "                     # cafe-creme
str_urlencode "a b&c=d/é?x"           # a%20b%26c%3Dd%2F%C3%A9%3Fx
str_random 24                         # sOJSVr... (A-Za-z0-9)

json_escape $'He said "hi"\nC:\\temp\tend'
# "He said \"hi\"\nC:\\temp\tend"
echo "{\"msg\": $(json_escape 'a "b" & c')}" | jq -c .
# {"msg":"a \"b\" & c"}
```

Notes: quoted replacements (`"$1"`, `"$sep"`) stop Bash 5.2 `patsub_replacement` from turning `&` into the match. Local names start with `__` so a caller's array can be called `s` or `parts`. `str_slug` transliterates with `iconv` + a UTF-8 locale; without them non-ASCII letters are dropped. `json_escape` covers `\ " \n \r \t`; for full JSON use `jq -n --arg v "$x" '$v'`.

## 5. Arrays

```bash
arr_contains() {  # arr_contains NEEDLE item...
  local __n=$1 __e
  shift
  for __e; do [[ $__e == "$__n" ]] && return 0; done
  return 1
}

arr_unique() {  # arr_unique ARRAYNAME — in place, keeps first occurrence
  local -n __a=$1
  local -A __seen=()
  local __out=() __e
  for __e in "${__a[@]}"; do
    [[ -n ${__seen[k$__e]+x} ]] && continue
    __seen[k$__e]=1
    __out+=("$__e")
  done
  __a=("${__out[@]}")
}

arr_reverse() {  # arr_reverse ARRAYNAME — in place
  local -n __a=$1
  local __out=() __i
  __a=("${__a[@]}")
  for (( __i = ${#__a[@]} - 1; __i >= 0; __i-- )); do __out+=("${__a[__i]}"); done
  __a=("${__out[@]}")
}

arr_sort() {  # arr_sort ARRAYNAME [sort options...] — in place, newline-safe
  local -n __a=$1
  shift
  (( ${#__a[@]} )) || return 0
  mapfile -d '' -t __a < <(printf '%s\0' "${__a[@]}" | sort -z "$@")
}
```

```bash
fruits=(apple "green pear" banana)
arr_contains "green pear" "${fruits[@]}"   # true
arr_contains "pear" "${fruits[@]}"         # false (exact match only)

a=(b a "" c a b "" "x]y" '$(echo pwn)' '$(echo pwn)')
arr_unique a
# ([0]="b" [1]="a" [2]="" [3]="c" [4]="x]y" [5]="\$(echo pwn)")

r=(1 2 3 4); unset 'r[1]'; arr_reverse r    # 4 3 1  (gaps handled)

n=(10 9 100 1); arr_sort n -n               # 1 9 10 100
n=(10 9 100 1); arr_sort n -rn              # 100 10 9 1
v=(1.10.0 1.9.3 1.2.0); arr_sort v -V       # 1.2.0 1.9.3 1.10.0
s=(pear "apple pie" $'multi\nline'); arr_sort s   # newline element stays one item

words=(b a b c a); arr_unique words; arr_sort words
str_join , "${words[@]}"                    # a,b,c
```

Notes: `arr_unique` prefixes keys with `k` so empty strings work as keys, and uses `${seen[k$e]+x}` (not `[[ -v ]]`) so values like `$(...)` or `]` are never evaluated. `arr_sort` order follows the locale; use `LC_ALL=C arr_sort name` for byte order.

## 6. Files, paths & cleanup

### Exit hooks & temp files

```bash
declare -ga _TB_EXIT_HOOKS=()
on_exit() {  # on_exit 'command string' — runs at exit, last-added first
  _TB_EXIT_HOOKS+=("$1")
  trap _tb_run_exit_hooks EXIT
}
_tb_run_exit_hooks() {
  local __i
  for (( __i = ${#_TB_EXIT_HOOKS[@]} - 1; __i >= 0; __i-- )); do
    eval "${_TB_EXIT_HOOKS[__i]}" || true
  done
}

fs_tempdir() {  # fs_tempdir VARNAME — mktemp -d, removed on exit
  local -n __d=$1
  __d=$(mktemp -d) || return 1
  on_exit "rm -rf -- $(printf '%q' "$__d")"
}
fs_tempfile() {  # fs_tempfile VARNAME — mktemp, removed on exit
  local -n __f=$1
  __f=$(mktemp) || return 1
  on_exit "rm -f -- $(printf '%q' "$__f")"
}
```

```bash
fs_tempdir work; fs_tempfile tf       # both deleted at exit
on_exit 'echo "hook 1"'
on_exit 'echo "hook 2"'
# at exit: hook 2, hook 1, then temp removal (LIFO)

bash -c 'source toolbox.sh; on_exit "echo cleanup"; exit 7'; echo $?   # cleanup, 7

# BAD: capturing in $( ) — cleanup runs when the subshell exits
d=$(fs_tempdir x; echo "$x")          # $d already deleted
# GOOD
fs_tempdir d
```

Notes: use `on_exit` instead of your own `trap ... EXIT` (a second trap replaces the first). Exit code is preserved. Hooks are `eval`'d like `trap` strings — quote paths with `printf %q`.

### Paths & files

```bash
fs_abspath() {  # resolves . .. and symlinks; path need not exist (GNU realpath)
  realpath -m -- "$1"
}
fs_script_dir() {  # dir of the calling script — call before any cd
  (cd -- "$(dirname -- "${BASH_SOURCE[1]}")" && pwd)
}
fs_ensure_dir() { [[ -d $1 ]] || mkdir -p -- "$1"; }
fs_is_empty_dir() { [[ -d $1 && -z $(ls -A -- "$1") ]]; }

fs_size() {  # bytes
  stat -c %s -- "$1" 2>/dev/null || stat -f %z -- "$1"
}
fs_age() {  # seconds since last modification
  local m
  m=$(stat -c %Y -- "$1" 2>/dev/null || stat -f %m -- "$1") || return 1
  printf '%s\n' $(( EPOCHSECONDS - m ))
}

fs_backup() {  # fs_backup FILE -> prints FILE.YYYYmmdd-HHMMSS.bak
  local b
  [[ -e $1 ]] || return 0
  printf -v b '%s.%(%Y%m%d-%H%M%S)T.bak' "$1" -1
  cp -p -- "$1" "$b" && printf '%s\n' "$b"
}

fs_atomic_write() {  # fs_atomic_write FILE [cmd...] — cmd output (or stdin) replaces FILE only on success
  local __f=$1 __tmp __rc=0
  shift
  __tmp=$(mktemp "$(dirname -- "$__f")/.${__f##*/}.XXXXXX") || return 1
  if (( $# )); then "$@" > "$__tmp" || __rc=$?; else cat > "$__tmp" || __rc=$?; fi
  if (( __rc )); then
    rm -f -- "$__tmp"
    return "$__rc"
  fi
  [[ -e $__f ]] && chmod --reference="$__f" -- "$__tmp" 2>/dev/null
  mv -f -- "$__tmp" "$__f"
}
```

```bash
SCRIPT_DIR=$(fs_script_dir)                 # at top of script
fs_abspath "../a/./b/../c.txt"              # /tmp/tmp.PHvfZ1rUKB/a/c.txt
fs_ensure_dir "$work/x/y/z"
fs_is_empty_dir "$work/x/y/z"               # true; false once a dotfile exists
fs_size f.txt                               # 6
fs_age f.txt                                # 90
fs_backup f.txt                             # f.txt.20261005-104340.bak

fs_atomic_write conf printf 'new\n'         # replaced; mode 640 kept
fs_atomic_write conf curl -fsS http://127.0.0.1:9/x \
  || echo "rc=$? -> conf unchanged"         # rc=7 -> conf unchanged
echo piped | fs_atomic_write conf           # stdin form
fs_atomic_write sorted sort -u conf
```

Notes: `fs_atomic_write` writes a hidden temp file in the same directory, then `mv` (atomic on one filesystem). Prefer the `cmd...` form: with `cmd | fs_atomic_write`, a failing `cmd` still replaces the file. `chmod --reference` is GNU; on BSD the replaced file ends up mode 600.

## 7. Process control

```bash
run() {  # run cmd... — DRY_RUN=1 prints instead of running
  local __cmd
  printf -v __cmd '%q ' "$@"
  if is_true "${DRY_RUN:-0}"; then
    log_info "[dry-run] ${__cmd% }"
    return 0
  fi
  log_debug "run: ${__cmd% }"
  "$@"
}

retry() {  # retry ATTEMPTS DELAY_S cmd... — delay doubles each time
  local __n=$1 __delay=$2 __i __rc __cmd
  shift 2
  printf -v __cmd '%q ' "$@"
  for (( __i = 1; ; __i++ )); do
    "$@" && return 0
    __rc=$?
    if (( __i >= __n )); then
      log_error "gave up after $__n attempts: ${__cmd% }"
      return "$__rc"
    fi
    log_warn "attempt $__i/$__n failed (rc=$__rc), retry in ${__delay}s: ${__cmd% }"
    sleep "$__delay"
    __delay=$(( __delay * 2 ))
  done
}

run_parallel() {  # run_parallel MAX FUNC item... — FUNC item, MAX at a time
  local __max=$1 __fn=$2 __item __running=0 __failed=0
  shift 2
  for __item; do
    "$__fn" "$__item" &
    __running=$(( __running + 1 ))
    if (( __running >= __max )); then
      wait -n || __failed=1
      __running=$(( __running - 1 ))
    fi
  done
  while (( __running > 0 )); do
    wait -n || __failed=1
    __running=$(( __running - 1 ))
  done
  return "$__failed"
}

lock_or_exit() {  # lock_or_exit [LOCKFILE] — single instance (flock)
  local f=${1:-${XDG_RUNTIME_DIR:-/tmp}/${0##*/}.lock}
  exec {_TB_LOCK_FD}>"$f" || die "cannot open lock file: $f"
  flock -n "$_TB_LOCK_FD" || die "already running (lock: $f)"
}
```

```bash
DRY_RUN=1 run rm -rf -- "/data/old files"
# ... INFO  [dry-run] rm -rf -- /data/old\ files

n=0; flaky() { n=$((n+1)); (( n >= 3 )); }
retry 5 1 flaky && echo "ok after $n tries"
# ... WARN  attempt 1/5 failed (rc=1), retry in 1s: flaky
# ... WARN  attempt 2/5 failed (rc=1), retry in 2s: flaky
# ok after 3 tries
retry 2 0 bash -c 'exit 4' || echo "rc=$?"
# ... ERROR gave up after 2 attempts: bash -c exit\ 4
# rc=4

work() { sleep 0.3; echo "done $1"; [[ $1 != bad ]]; }
run_parallel 2 work a b c d && echo "all ok"     # ~0.7s, not 1.2s
run_parallel 3 work a bad c || echo "some failed"

lock_or_exit                    # 2nd copy: ERROR already running (lock: ...), exit 1
```

Notes: Bash scope is dynamic — a function you pass in can see the caller's locals. These helpers use `__`-prefixed locals so your `n` or `cmd` is untouched (the `flaky` test above caught exactly that). `retry` delay is whole seconds. `run_parallel` output lines can interleave; `wait -n` also counts your other background jobs.

## 8. Time & formatting

```bash
now_iso() { printf '%(%Y-%m-%dT%H:%M:%S%z)T\n' -1; }
now_ms()  { local t=${EPOCHREALTIME/[.,]/}; printf '%s\n' "${t:0:-3}"; }

declare -gA _TB_TIMERS=()
timer_start() { _TB_TIMERS[${1:-default}]=${EPOCHREALTIME/[.,]/}; }
timer_elapsed() {  # timer_elapsed [NAME] -> 1.234s
  local name=${1:-default} now=${EPOCHREALTIME/[.,]/} t0 us
  t0=${_TB_TIMERS[$name]:-}
  [[ -n $t0 ]] || { log_error "timer not started: $name"; return 1; }
  us=$(( now - t0 ))
  printf '%d.%03ds\n' $(( us / 1000000 )) $(( us % 1000000 / 1000 ))
}

fmt_duration() {  # fmt_duration SECONDS -> 1d 2h 3m 4s
  local s=$1 out=''
  if (( s >= 86400 )); then out+="$(( s / 86400 ))d "; s=$(( s % 86400 )); fi
  if (( s >= 3600 ));  then out+="$(( s / 3600 ))h ";  s=$(( s % 3600 )); fi
  if (( s >= 60 ));    then out+="$(( s / 60 ))m ";    s=$(( s % 60 )); fi
  if (( s > 0 )) || [[ -z $out ]]; then out+="${s}s"; fi
  printf '%s\n' "${out% }"
}

fmt_bytes() {  # fmt_bytes BYTES -> 1.5K (1024-based)
  local b=$1 units=(B K M G T P) i=0 frac=0
  while (( b >= 1024 && i < 5 )); do
    frac=$(( (b % 1024) * 10 / 1024 ))
    b=$(( b / 1024 ))
    i=$(( i + 1 ))
  done
  if (( i == 0 )); then printf '%dB\n' "$b"; else printf '%d.%d%s\n' "$b" "$frac" "${units[i]}"; fi
}

progress_bar() {  # progress_bar CURRENT TOTAL [WIDTH] — to stderr
  local cur=$1 total=$2 w=${3:-40} bar
  (( total > 0 )) || total=1
  printf -v bar '%*s' $(( cur * w / total )) ''
  printf '\r[%-*s] %3d%%' "$w" "${bar// /#}" $(( cur * 100 / total )) >&2
  if (( cur >= total )); then printf '\n' >&2; fi
}
```

```bash
now_iso                 # 2026-10-05T10:45:30+0000
now_ms                  # 1791197130434

timer_start; sleep 0.25; timer_elapsed          # 0.251s
timer_start build; ...; timer_elapsed build     # named timers
timer_elapsed nope      # ERROR timer not started: nope  (rc=1)

fmt_duration 61         # 1m 1s
fmt_duration 3600       # 1h
fmt_duration 90061      # 1d 1h 1m 1s

fmt_bytes 1023          # 1023B
fmt_bytes 1536          # 1.5K
fmt_bytes 1610612736    # 1.5G
fmt_bytes "$(fs_size big.iso)"

for i in {1..100}; do progress_bar "$i" 100 20; sleep 0.01; done
# [####################] 100%   (redraws in place)
```

Notes: `EPOCHREALTIME` uses the locale decimal point (`.` or `,`); `${t/[.,]/}` handles both. `fmt_bytes` decimals truncate (1.99K → 1.9K).

## 9. Network

```bash
net_wait_port() {  # net_wait_port HOST PORT [TIMEOUT_S=30]
  local host=$1 port=$2 end=$(( EPOCHSECONDS + ${3:-30} ))
  until timeout 2 bash -c 'exec 3<>"/dev/tcp/$1/$2"' _ "$host" "$port" 2>/dev/null; do
    if (( EPOCHSECONDS >= end )); then return 1; fi
    sleep 1
  done
}
net_http_ok() {  # net_http_ok URL [TIMEOUT_S=10] -> 0 on 2xx/3xx
  curl -fsS -o /dev/null --max-time "${2:-10}" -- "$1"
}
```

```bash
# server starts after ~2s
( sleep 2; exec python3 -m http.server 8765 --bind 127.0.0.1 ) & srv=$!
on_exit "kill $srv"

net_wait_port 127.0.0.1 8765 10 && echo "port up after $(timer_elapsed)"
# port up after 3.021s
net_http_ok http://127.0.0.1:8765/            # rc=0
net_http_ok http://127.0.0.1:8765/missing
# curl: (22) The requested URL returned error: 404       rc=22
net_wait_port 127.0.0.1 8766 3                # rc=1 after 3.022s
net_http_ok http://127.0.0.1:8766/ 2
# curl: (7) Failed to connect ... Couldn't connect to server   rc=7

# Typical: wait for a dependency, then health-check with retries
net_wait_port db 5432 60 || die "db not reachable"
retry 5 2 net_http_ok http://localhost:8080/health
```

Notes: `/dev/tcp` is a Bash feature (no `nc` needed); `timeout 2` stops a filtered port from hanging each attempt. `net_http_ok` treats 4xx/5xx as failure (`curl -f`) and follows no redirects (add `-L` if needed).

## 10. Config

```bash
cfg_load() {  # cfg_load FILE ASSOC_NAME — KEY=VALUE lines, no code execution
  local __file=$1 __k __v
  local -n __cfg=$2
  while IFS='=' read -r __k __v || [[ -n $__k ]]; do
    __k=$(str_trim "$__k")
    [[ -z $__k || $__k == \#* ]] && continue
    if [[ ! $__k =~ ^[A-Za-z_][A-Za-z0-9_.]*$ ]]; then
      log_warn "cfg_load: skipping bad key: $__k"
      continue
    fi
    __v=$(str_trim "$__v")
    if [[ $__v =~ ^\"(.*)\"$ || $__v =~ ^\'(.*)\'$ ]]; then __v=${BASH_REMATCH[1]}; fi
    __cfg[$__k]=$__v
  done < "$__file"
}
```

Test file `app.conf` (CRLF line endings, no final newline):

```bash
# app config

HOST = example.com
PORT=8080
NAME="My App"
GREETING='hi there'
URL=https://x.io/?a=1&b=2
db.user=admin
EVIL=$(touch pwned)
bad key=1
  INDENTED=yes  
LAST=no-newline
```

```bash
declare -A cfg
cfg_load app.conf cfg
# ... WARN  cfg_load: skipping bad key: bad key

for k in "${!cfg[@]}"; do printf '%-10s = [%s]\n' "$k" "${cfg[$k]}"; done
# EVIL       = [$(touch pwned)]      <- stored as text, never run
# GREETING   = [hi there]
# HOST       = [example.com]
# INDENTED   = [yes]
# LAST       = [no-newline]
# NAME       = [My App]
# PORT       = [8080]
# URL        = [https://x.io/?a=1&b=2]
# db.user    = [admin]

is_uint "${cfg[PORT]}" || die "PORT must be a number"   # validate before (( ))
export HOST=${cfg[HOST]} PORT=${cfg[PORT]}
```

Notes: safe alternative to `source app.conf`. Values keep any `=` after the first. Validate numbers with `is_uint` before arithmetic — `(( cfg[X] ))` on untrusted text can execute code.

## 11. Function index

60 functions, 397 lines. ShellCheck 0.11.0: clean (4 false positives disabled in the file header).

| Function | Usage | Returns / prints |
| --- | --- | --- |
| `log` | `log LEVEL msg...` | timestamped line to stderr |
| `log_debug` `log_info` `log_warn` `log_error` | `log_info msg...` | same, fixed level |
| `die` | `die msg...` | logs ERROR, exits `DIE_CODE` (1) |
| `tb_strict` | `tb_strict` | `set -Eeuo pipefail` + stack trace |
| `require_cmd` | `require_cmd jq curl` | dies listing missing commands |
| `require_root` | `require_root` | dies unless EUID 0 |
| `require_vars` | `require_vars API_URL TOKEN` | dies on first empty var |
| `is_int` `is_uint` `is_float` | `is_int "$x"` | status |
| `is_true` | `is_true "$FLAG"` | 0 for 1/y/yes/true/on |
| `is_func` `is_tty` | `is_func name` | status |
| `confirm` | `confirm "Delete?" [y]` | 0 on yes; `ASSUME_YES=1` skips |
| `version_ge` | `version_ge 1.10 1.9` | 0 if A ≥ B |
| `str_trim` | `str_trim "$s"` | trimmed string |
| `str_lower` `str_upper` | `str_lower "$s"` | converted string |
| `str_contains` `str_starts_with` `str_ends_with` | `str_contains "$s" "x"` | status (literal match) |
| `str_repeat` | `str_repeat "=" 20` | repeated string |
| `str_join` | `str_join ", " a b c` | `a, b, c` |
| `str_split` | `str_split "," "$s" arr` | fills array `arr` |
| `str_slug` | `str_slug "Café Crème"` | `cafe-creme` |
| `str_urlencode` | `str_urlencode "a b"` | `a%20b` |
| `str_random` | `str_random 24` | `[A-Za-z0-9]{24}` |
| `json_escape` | `json_escape "$s"` | quoted JSON string |
| `arr_contains` | `arr_contains x "${a[@]}"` | status (exact) |
| `arr_unique` | `arr_unique a` | dedupes `a` in place |
| `arr_reverse` | `arr_reverse a` | reverses `a` in place |
| `arr_sort` | `arr_sort a -n` | sorts `a` in place |
| `on_exit` | `on_exit 'cmd'` | runs at exit, LIFO |
| `fs_tempdir` `fs_tempfile` | `fs_tempdir work` | sets `$work`, auto-deleted |
| `fs_abspath` | `fs_abspath ../x` | absolute path |
| `fs_script_dir` | `SCRIPT_DIR=$(fs_script_dir)` | caller's directory |
| `fs_ensure_dir` | `fs_ensure_dir path` | `mkdir -p` if missing |
| `fs_is_empty_dir` | `fs_is_empty_dir path` | status (dotfiles count) |
| `fs_size` | `fs_size file` | bytes |
| `fs_age` | `fs_age file` | seconds since modified |
| `fs_backup` | `fs_backup file` | backup path |
| `fs_atomic_write` | `fs_atomic_write file cmd...` | replaces file only on success |
| `run` | `run cmd...` | runs; `DRY_RUN=1` prints only |
| `retry` | `retry 5 1 cmd...` | 0 or last exit code |
| `run_parallel` | `run_parallel 4 func items...` | 1 if any failed |
| `lock_or_exit` | `lock_or_exit [file]` | dies if already running |
| `now_iso` | `now_iso` | `2026-10-05T10:45:30+0000` |
| `now_ms` | `now_ms` | epoch milliseconds |
| `timer_start` `timer_elapsed` | `timer_start [name]` | `0.251s` |
| `fmt_duration` | `fmt_duration 3725` | `1h 2m 5s` |
| `fmt_bytes` | `fmt_bytes 1536` | `1.5K` |
| `progress_bar` | `progress_bar 50 100` | bar on stderr |
| `net_wait_port` | `net_wait_port host 5432 60` | 0 when port open |
| `net_http_ok` | `net_http_ok URL [secs]` | 0 on 2xx/3xx |
| `cfg_load` | `cfg_load app.conf cfg` | fills assoc array `cfg` |

Needs: Bash 5.0+ (5.1 for `str_random`, which uses `SRANDOM`), coreutils (`realpath`, `stat`, `sort -V`, `mktemp`, `timeout`), `flock`, `curl`, `iconv` (optional).
