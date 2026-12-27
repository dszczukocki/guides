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
