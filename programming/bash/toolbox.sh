#!/usr/bin/env bash
# toolbox.sh — reusable Bash 5 helpers.
# Usage: source /path/to/toolbox.sh
# Does not change caller's shell options (tb_strict is opt-in).
# Logs -> stderr, data -> stdout. Env: LOG_LEVEL, NO_COLOR, DRY_RUN, ASSUME_YES.
#
# ShellCheck false positives silenced file-wide:
#   SC1003 literal backslash in json_escape   SC2016 /dev/tcp args expanded by inner bash
#   SC2178 nameref __a reused across helpers  SC2004 assoc key in cfg_load needs $
# shellcheck disable=SC1003,SC2016,SC2178,SC2004

[[ -n ${_TOOLBOX_LOADED:-} ]] && return 0
(( BASH_VERSINFO[0] >= 5 )) || { echo "toolbox.sh: bash 5+ required" >&2; return 1; }
_TOOLBOX_LOADED=1

# =============================================================================
# Logging & errors
# =============================================================================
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

# =============================================================================
# Guards & validation
# =============================================================================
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

# =============================================================================
# Strings
# =============================================================================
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

# =============================================================================
# Arrays (pass the array NAME)
# =============================================================================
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

# =============================================================================
# Exit hooks, temp files
# =============================================================================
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

# =============================================================================
# Files & paths
# =============================================================================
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

# =============================================================================
# Process control
# =============================================================================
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

# =============================================================================
# Time & formatting
# =============================================================================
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

# =============================================================================
# Network
# =============================================================================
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

# =============================================================================
# Config
# =============================================================================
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
