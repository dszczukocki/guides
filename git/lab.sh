#!/usr/bin/env bash
# lab.sh - build offline Git practice scenarios for git-daily-hands-on-guide.md
# Usage: ./lab.sh <scenario> | list | teammate <scenario> | clean
# shellcheck disable=SC2016  # single quotes are intentional: we write literal $1/$2 into generated files
set -Eeuo pipefail

(( BASH_VERSINFO[0] >= 5 )) || { echo "lab.sh: Bash 5 or newer is required (found $BASH_VERSION)" >&2; exit 1; }
shopt -u patsub_replacement 2>/dev/null || true   # keep "&" literal in ${var//a/b}

readonly SCRIPT_NAME="${0##*/}"
LAB_ROOT="${GIT_LAB_DIR:-./git-lab}"
[[ $LAB_ROOT == /* ]] || LAB_ROOT="$PWD/${LAB_ROOT#./}"
readonly LAB_ROOT
readonly MARKER=".git-lab-root"

# --- Isolation: setup never reads or writes the learner's own Git config -------
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM=1
export GIT_EDITOR=true
export GIT_TERMINAL_PROMPT=0
export GIT_PAGER=cat

# name | guide section | description
readonly SCENARIOS=(
  "config|0|Repo for .gitignore, check-ignore -v, rm --cached, global ignore"
  "inspect|1|Feature branch with staged, unstaged and untracked changes; merge history"
  "staging|2|One file with several separate changes for add -p, plus a debug line"
  "branches|3|Merged and unmerged branches, one branch with an upstream"
  "sync|4|Remote with a teammate clone; run './lab.sh teammate sync' to push work"
  "amend|5|Last commit has a typo, wrong author and a forgotten file"
  "stash|6|Dirty working tree: tracked changes plus an untracked file"
  "update-branch|7|Feature branch behind main with a guaranteed conflict"
  "undo|8|Pushed history with a bad commit and a merge commit, plus a dirty tree"
  "reflog|9|Feature branch with 3 commits; practice losing and recovering them"
  "cleanup-history|10|Feature branch with WIP, fix typo and fixup-style commits"
  "search|11|Added and removed string, renamed file, reformat commit, 2 authors"
  "cherry-pick|12|Release branch and main with commits to pick (one conflicts)"
  "pr-refs|13|Bare remote with a fake refs/pull/1/head (offline pull request)"
  "worktree|14|Feature branch with uncommitted work and a hotfix needed on main"
  "bisect|14|12 commits, bug added in commit 8, test.sh fails when bug exists"
  "rerere|14|Merge that conflicts in the same way every time"
  "tags|14|Lightweight tag, annotated tag and commits after the tag"
  "hooks|15|Repo with shared hook scripts in .githooks/"
  "signing|15|Repo plus a throwaway SSH key pair for commit signing"
)

usage() {
  cat <<EOF
Usage:
  $SCRIPT_NAME <scenario>            Recreate a scenario from zero
  $SCRIPT_NAME list                  Show scenarios and guide sections
  $SCRIPT_NAME teammate <scenario>   A teammate pushes one new commit to main
  $SCRIPT_NAME clean                 Delete the whole lab directory

Lab directory: \${GIT_LAB_DIR:-./git-lab}  (now: $LAB_ROOT)
Each scenario has: origin.git (bare remote), work/ (your clone), teammate/ (when used).
The script uses repo-local identity only. It never changes your global Git config.
EOF
}

die() { echo "$SCRIPT_NAME: $*" >&2; exit 1; }

# --- Helpers ----------------------------------------------------------------
REPO=""        # repository that g() acts on
SC_DIR=""      # directory of the current scenario
CLOCK=0
DAY_SHIFT=0
readonly BASE_EPOCH=1772442000   # fixed start time: stable commit hashes

tick() {
  CLOCK=$(( CLOCK + 1 ))
  local t=$(( BASE_EPOCH + DAY_SHIFT * 86400 + CLOCK * 3600 ))
  export GIT_AUTHOR_DATE="$t +0000" GIT_COMMITTER_DATE="$t +0000"
}

# Run git in $REPO without signing or hooks, whatever the environment says.
g() { git -C "$REPO" -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"; }

set_identity() {   # dir name email
  git -C "$1" config user.name "$2"
  git -C "$1" config user.email "$3"
  git -C "$1" config commit.gpgsign false
}

commit_paths() {   # message path...
  local msg=$1; shift
  tick
  g add -- "$@"
  g commit -q -m "$msg"
}

commit_all() {     # message
  tick
  g add -A
  g commit -q -m "$1"
}

merge_noff() {     # branch message
  tick
  g merge -q --no-ff --no-edit -m "$2" "$1"
}

replace_in() {     # file old new   (all occurrences)
  local f="$REPO/$1" c
  c=$(<"$f")
  printf '%s\n' "${c//"$2"/$3}" >"$f"
}

append_line() {    # file text
  printf '%s\n' "$2" >>"$REPO/$1"
}

reindent() {       # file: add 2 spaces to every indented line
  local f="$REPO/$1" out="" line
  while IFS= read -r line; do
    [[ $line == "  "* ]] && line="  $line"
    out+="$line"$'\n'
  done <"$f"
  printf '%s' "$out" >"$f"
}

write_readme() {
  printf '# Calc Lab\n\nA tiny calculator written in Bash.\n' >"$REPO/README.md"
}

write_conf() {
  printf 'mode=dev\nprecision=2\nlog_level=info\n' >"$REPO/app.conf"
}

declare -A CALC_EXPR=(
  [add]='$1 + $2' [mul]='$1 * $2' [sub]='$1 - $2'
  [div]='$1 / $2' [mod]='$1 % $2' [pow]='$1 ** $2'
)

write_calc() {     # command... ; header comes from $CALC_HEADER
  local f="$REPO/calc.sh" c list
  list=$(IFS='|'; echo "$*")
  {
    printf '#!/usr/bin/env bash\n# %s\nset -euo pipefail\n' "${CALC_HEADER:-calc.sh - tiny calculator}"
    for c in "$@"; do
      printf '\n%s() {\n  echo $(( %s ))\n}\n' "$c" "${CALC_EXPR[$c]}"
    done
    printf '\nusage() {\n  echo "usage: calc.sh %s A B" >&2\n  exit 1\n}\n\ncase "${1:-}" in\n' "$list"
    for c in "$@"; do
      printf '  %s) %s "$2" "$3" ;;\n' "$c" "$c"
    done
    printf '  *) usage ;;\nesac\n'
  } >"$f"
  chmod +x "$f"
}

write_test() {     # extra check lines like "8 pow 2 3"
  local f="$REPO/test.sh" line
  {
    printf '%s\n' '#!/usr/bin/env bash' \
      '# test.sh - run calc.sh checks; exit 1 on the first failure' \
      'cd "$(dirname "$0")"' '' 'check() {' '  local got' \
      '  got=$(bash ./calc.sh "$2" "$3" "$4" 2>&1 || true)' \
      '  if [[ "$got" != "$1" ]]; then' \
      '    echo "FAIL: calc.sh $2 $3 $4 gave [$got], want [$1]"' \
      '    exit 1' '  fi' '}' '' 'check 5 add 2 3' 'check 6 mul 2 3'
    for line in "$@"; do printf 'check %s\n' "$line"; done
    printf '%s\n' 'echo "all tests pass"'
  } >"$f"
  chmod +x "$f"
}

init_repos() {
  mkdir -p "$SC_DIR"
  git init -q --bare -b main "$SC_DIR/origin.git"
  git init -q -b main "$SC_DIR/work"
  REPO="$SC_DIR/work"
  set_identity "$REPO" "Lab User" "lab@example.com"
  g remote add origin "$SC_DIR/origin.git"
}

push_main() {
  g push -q -u origin main
  g remote set-head origin main >/dev/null
}

# Five commits that most scenarios share.
base_history() {
  REPO="$SC_DIR/work"
  write_readme;                 commit_paths "Add README" README.md
  write_calc add;               commit_paths "Add calc.sh with add command" calc.sh
  write_conf;                   commit_paths "Add app.conf" app.conf
  write_calc add mul;           commit_paths "Add mul command" calc.sh
  write_test;                   commit_paths "Add test.sh" test.sh
  push_main
}

ensure_teammate() {
  if [[ ! -d $SC_DIR/teammate ]]; then
    git clone -q "$SC_DIR/origin.git" "$SC_DIR/teammate"
    set_identity "$SC_DIR/teammate" "Teammate" "teammate@example.com"
  fi
}

as_teammate() {    # run a helper with Teammate as author
  GIT_AUTHOR_NAME="Teammate" GIT_AUTHOR_EMAIL="teammate@example.com" "$@"
}

# --- Scenarios --------------------------------------------------------------
sc_config() {
  init_repos; base_history
  printf '*.log\n!keep.log\nbuild/\n' >"$REPO/.gitignore"
  printf 'log from an old run\n' >"$REPO/debug.log"
  printf 'keep this log\n' >"$REPO/keep.log"
  tick
  g add .gitignore keep.log
  g add -f debug.log                 # tracked although *.log is ignored
  g commit -q -m "Add .gitignore and log files"
  g push -q origin main
  mkdir -p "$REPO/build"
  printf 'build output\n' >"$REPO/build/output.txt"
  printf 'password=not-a-real-secret\n' >"$REPO/secrets.local"
  printf 'finder metadata\n' >"$REPO/.DS_Store"
}

sc_inspect() {
  init_repos; base_history
  g switch -q -c feature/div
  write_calc add mul div;                         commit_paths "Add div command" calc.sh
  replace_in app.conf "precision=2" "precision=4"; commit_paths "Raise precision to 4 for div" app.conf
  g switch -q main
  append_line README.md "Run ./test.sh to check the code."
  commit_paths "Document test script" README.md
  g switch -q -c feature/help
  printf '# Help\n\nUse: calc.sh add|mul A B\n' >"$REPO/HELP.md"
  commit_paths "Add HELP.md" HELP.md
  g switch -q main
  merge_noff feature/help "Merge feature/help"
  g push -q origin main
  g switch -q feature/div
  g push -q -u origin feature/div
  replace_in calc.sh "tiny calculator" "tiny calculator for integers"
  append_line README.md "See HELP.md for usage."
  g add README.md
  printf 'scratch notes\n' >"$REPO/scratch.txt"
}

sc_staging() {
  init_repos; base_history
  CALC_HEADER="calc.sh - tiny calculator (v2)" write_calc add mul sub
  replace_in calc.sh 'case "${1:-}" in' 'echo "DEBUG: args=$*" >&2'$'\n''case "${1:-}" in'
  replace_in app.conf "log_level=info" "log_level=debug"
}

sc_branches() {
  init_repos; base_history
  g switch -q -c fix/typo
  append_line README.md "Run ./test.sh to check the code."
  commit_paths "Document test script" README.md
  g switch -q main
  g merge -q --ff-only fix/typo
  g push -q origin main
  g switch -q -c feature/div
  write_calc add mul div;                         commit_paths "Add div command" calc.sh
  replace_in app.conf "precision=2" "precision=4"; commit_paths "Raise precision to 4" app.conf
  g push -q -u origin feature/div
  g switch -q main
  g switch -q -c old-experiment
  write_calc add mul mod;                         commit_paths "Try mod command" calc.sh
  g switch -q main
}

sc_sync() {
  init_repos; base_history
  ensure_teammate
  REPO="$SC_DIR/teammate"
  g switch -q -c feature/old
  mkdir -p "$REPO/notes"
  printf 'old idea\n' >"$REPO/notes/old.md"
  commit_paths "Add old idea" notes/old.md
  g push -q -u origin feature/old
  g switch -q main
  REPO="$SC_DIR/work"
  g fetch -q origin
}

sc_amend() {
  init_repos; base_history
  write_calc add mul sub; commit_paths "Add sub command" calc.sh
  g push -q origin main
  write_calc add mul sub div
  GIT_AUTHOR_NAME="Wrong Name" GIT_AUTHOR_EMAIL="wrong@example.com" \
    commit_paths "Add dv comand" calc.sh
  append_line README.md "Commands: add, mul, sub, div."
  g add README.md
}

sc_stash() {
  init_repos; base_history
  write_calc add mul sub
  replace_in app.conf "log_level=info" "log_level=debug"
  printf 'idea: add a pow command\n' >"$REPO/notes.txt"
}

sc_update_branch() {
  init_repos; base_history
  g switch -q -c feature/div
  write_calc add mul div;                         commit_paths "Add div command" calc.sh
  replace_in app.conf "precision=2" "precision=4"; commit_paths "Raise precision to 4" app.conf
  g push -q -u origin feature/div
  ensure_teammate
  REPO="$SC_DIR/teammate"
  append_line README.md "Run ./test.sh to check the code."
  commit_paths "Document test script" README.md
  replace_in app.conf "precision=2" "precision=3"
  commit_paths "Raise precision to 3" app.conf
  g push -q origin main
  REPO="$SC_DIR/work"
  g fetch -q origin
}

sc_undo() {
  init_repos; base_history
  g switch -q -c feature/banner
  printf 'Calc Lab 1.0\n' >"$REPO/banner.txt"; commit_paths "Add banner.txt" banner.txt
  g switch -q main
  write_calc add mul div;          commit_paths "Add div command" calc.sh
  CALC_EXPR[pow]='$1 * $2'         # bug: pow multiplies
  write_calc add mul div pow;      commit_paths "Add pow command" calc.sh
  merge_noff feature/banner "Merge feature/banner"
  append_line README.md "Commands: add, mul, div, pow."
  commit_paths "Update docs" README.md
  g push -q origin main
  replace_in calc.sh "tiny calculator" "tiny calculator (draft)"
  append_line README.md "TODO: rewrite this file"
  g add README.md
  printf 'temporary log\n' >"$REPO/tmp.log"
}

sc_reflog() {
  init_repos; base_history
  g switch -q -c feature/export
  write_calc add mul mod;          commit_paths "Add mod command" calc.sh
  write_calc add mul mod pow;      commit_paths "Add pow command" calc.sh
  append_line README.md "Commands: add, mul, mod, pow."
  commit_paths "Document new commands" README.md
}

sc_cleanup_history() {
  init_repos; base_history
  g switch -q -c feature/div
  export CALC_HEADER="calc.sh - tiny calculater"   # typo on purpose
  write_calc add mul div;          commit_paths "Add div command" calc.sh
  write_test "8 pow 2 3";          commit_paths "wip" test.sh
  write_calc add mul div pow;      commit_paths "Add pow command" calc.sh
  unset CALC_HEADER
  write_calc add mul div pow;      commit_paths "fix typo" calc.sh
  append_line README.md "- div and pow"
  commit_paths "wip again" README.md
  replace_in README.md "- div and pow" "- div: integer division, pow: power"
  commit_paths "Document div and pow commands" README.md
}

sc_search() {
  init_repos; base_history
  append_line app.conf "legacy_mode=true"
  commit_paths "Add legacy_mode flag" app.conf
  write_calc add mul div
  as_teammate commit_paths "Add div command" calc.sh
  write_conf
  commit_paths "Remove legacy_mode flag" app.conf
  DAY_SHIFT=1
  reindent calc.sh
  as_teammate commit_paths "Reformat calc.sh with 4-space indent" calc.sh
  printf 'usage() {\n    echo "usage: calc.sh add|mul|div A B" >&2\n    exit 1\n}\n' >"$REPO/lib.sh"
  cat >"$REPO/calc.sh" <<'EOF'
#!/usr/bin/env bash
# calc.sh - tiny calculator
set -euo pipefail
source "$(dirname "$0")/lib.sh"

add() {
    echo $(( $1 + $2 ))
}

mul() {
    echo $(( $1 * $2 ))
}

div() {
    echo $(( $1 / $2 ))
}

case "${1:-}" in
    add) add "$2" "$3" ;;
    mul) mul "$2" "$3" ;;
    div) div "$2" "$3" ;;
    *) usage ;;
esac
EOF
  commit_paths "Move usage to lib.sh" calc.sh lib.sh
  mkdir -p "$REPO/config"
  g mv app.conf config/app.conf
  tick; g commit -q -m "Move app.conf to config/"
  replace_in config/app.conf "precision=2" "precision=3"
  commit_paths "Set precision to 3" config/app.conf
  g push -q origin main
}

sc_cherry_pick() {
  init_repos; base_history
  g switch -q -c release/1.0
  replace_in app.conf "precision=2" "precision=1"
  commit_paths "Lower precision for release" app.conf
  g push -q -u origin release/1.0
  g switch -q main
  write_calc add mul sub;            commit_paths "Add sub command" calc.sh
  write_calc add mul sub div;        commit_paths "Add div command" calc.sh
  CALC_HEADER="calc.sh - tiny calculator for integers" write_calc add mul sub div
  commit_paths "Clarify header comment" calc.sh
  replace_in app.conf "precision=2" "precision=3"
  commit_paths "Raise precision to 3" app.conf
  append_line README.md "Precision is set in app.conf."
  commit_paths "Document precision" README.md
  g push -q origin main
  g switch -q release/1.0
}

sc_pr_refs() {
  init_repos; base_history
  ensure_teammate
  REPO="$SC_DIR/teammate"
  g switch -q -c pr-source
  write_calc add mul pow
  as_teammate commit_paths "Add pow command" calc.sh
  append_line README.md "Commands: add, mul, pow."
  as_teammate commit_paths "Document pow command" README.md
  g push -q origin pr-source:refs/pull/1/head
  g switch -q main
  g branch -q -D pr-source
  REPO="$SC_DIR/work"
}

sc_worktree() {
  init_repos; base_history
  append_line README.md "Run ./test.sh to chek the code."     # typo on purpose
  commit_paths "Add test hint to README" README.md
  g push -q origin main
  g switch -q -c feature/div
  write_calc add mul div;            commit_paths "Add div command" calc.sh
  write_calc add mul div mod         # unfinished work, not committed
  printf 'todo: handle division by zero\n' >"$REPO/todo.txt"
}

sc_bisect() {
  init_repos; base_history
  g tag v1.0
  write_calc add mul sub;            commit_paths "Add sub command" calc.sh
  write_calc add mul sub div;        commit_paths "Add div command" calc.sh
  CALC_EXPR[mul]='$1 + $2'           # the bug: mul adds
  write_calc add mul sub div;        commit_paths "Tidy arithmetic helpers" calc.sh
  write_calc add mul sub div mod;    commit_paths "Add mod command" calc.sh
  append_line README.md "Commands: add, mul, sub, div, mod."
  commit_paths "Update README" README.md
  replace_in app.conf "log_level=info" "log_level=warn"
  commit_paths "Tune log level" app.conf
  write_calc add mul sub div mod pow; commit_paths "Add pow command" calc.sh
  g push -q origin main
}

sc_rerere() {
  init_repos; base_history
  g switch -q -c feature/div
  write_calc add mul div;                         commit_paths "Add div command" calc.sh
  replace_in app.conf "precision=2" "precision=4"; commit_paths "Raise precision to 4" app.conf
  g switch -q main
  replace_in app.conf "precision=2" "precision=3"
  commit_paths "Raise precision to 3" app.conf
  g push -q origin main
}

sc_tags() {
  init_repos; base_history
  g tag v0.1 HEAD~2                                # lightweight tag
  tick; g tag -a v1.0 -m "Release 1.0"             # annotated tag
  write_calc add mul sub;      commit_paths "Add sub command" calc.sh
  write_calc add mul sub div;  commit_paths "Add div command" calc.sh
  append_line README.md "Commands: add, mul, sub, div."
  commit_paths "Update README" README.md
  g push -q origin main
}

sc_hooks() {
  init_repos; base_history
  mkdir -p "$REPO/.githooks"
  cat >"$REPO/.githooks/pre-commit" <<'EOF'
#!/usr/bin/env bash
# pre-commit: block DEBUG lines and shell syntax errors in staged files
set -euo pipefail
if git diff --cached -U0 | grep -E '^\+.*DEBUG' >/dev/null; then
  echo "pre-commit: remove DEBUG lines before you commit" >&2
  exit 1
fi
while IFS= read -r f; do
  bash -n "$f" || { echo "pre-commit: syntax error in $f" >&2; exit 1; }
done < <(git diff --cached --name-only --diff-filter=ACM -- '*.sh')
EOF
  cat >"$REPO/.githooks/commit-msg" <<'EOF'
#!/usr/bin/env bash
# commit-msg: first line has at most 72 characters and does not start with "wip"
first=$(head -n 1 "$1")
if (( ${#first} > 72 )); then
  echo "commit-msg: first line has more than 72 characters" >&2
  exit 1
fi
if [[ $first =~ ^[Ww][Ii][Pp] ]]; then
  echo "commit-msg: do not commit WIP messages" >&2
  exit 1
fi
EOF
  chmod +x "$REPO/.githooks/pre-commit" "$REPO/.githooks/commit-msg"
  commit_paths "Add shared hooks" .githooks
  g push -q origin main
}

sc_signing() {
  init_repos; base_history
  local keys="$SC_DIR/keys"
  mkdir -p "$keys"
  command -v ssh-keygen >/dev/null || die "ssh-keygen not found"
  ssh-keygen -q -t ed25519 -N '' -C "lab signing key" -f "$keys/lab_signing_key"
  printf 'lab@example.com namespaces="git" %s\n' \
    "$(cut -d' ' -f1,2 "$keys/lab_signing_key.pub")" >"$keys/allowed_signers"
}

# --- Commands ---------------------------------------------------------------
cmd_list() {
  printf '%-16s %-8s %s\n' "SCENARIO" "SECTION" "DESCRIPTION"
  local entry name sec desc
  for entry in "${SCENARIOS[@]}"; do
    IFS='|' read -r name sec desc <<<"$entry"
    printf '%-16s %-8s %s\n' "$name" "$sec" "$desc"
  done
}

valid_scenario() {
  local entry
  for entry in "${SCENARIOS[@]}"; do
    [[ ${entry%%|*} == "$1" ]] && return 0
  done
  return 1
}

# The lab root may hold only the marker file, scenario folders, try.gitconfig and .DS_Store.
# This protects a GIT_LAB_DIR that points to a folder with other content.
check_lab_root() {
  local entry base
  [[ -d $LAB_ROOT ]] || return 0
  for entry in "$LAB_ROOT"/* "$LAB_ROOT"/.[!.]*; do
    [[ -e $entry ]] || continue
    base=${entry##*/}
    [[ $base == "$MARKER" || $base == try.gitconfig || $base == .DS_Store ]] && continue
    valid_scenario "$base" && [[ -d $entry/origin.git ]] && continue
    die "$LAB_ROOT contains '$base', which lab.sh did not create. Set GIT_LAB_DIR to an empty or new folder."
  done
}

cmd_scenario() {
  local name=$1
  valid_scenario "$name" || die "unknown scenario '$name' (try: $SCRIPT_NAME list)"
  command -v git >/dev/null || die "git not found"
  check_lab_root
  mkdir -p "$LAB_ROOT"
  : >"$LAB_ROOT/$MARKER"
  SC_DIR="$LAB_ROOT/$name"
  rm -rf "$SC_DIR"
  "sc_${name//-/_}"
  echo "Scenario '$name' is ready."
  echo "  cd ${SC_DIR}/work"
  [[ -d $SC_DIR/teammate ]] && echo "  teammate clone: $SC_DIR/teammate"
  return 0
}

cmd_teammate() {
  local name=$1
  valid_scenario "$name" || die "unknown scenario '$name'"
  SC_DIR="$LAB_ROOT/$name"
  [[ -d $SC_DIR/origin.git ]] || die "scenario '$name' does not exist. Run: $SCRIPT_NAME $name"
  ensure_teammate
  REPO="$SC_DIR/teammate"
  local counter="$SC_DIR/.teammate-count" n=0
  [[ -f $counter ]] && n=$(<"$counter")
  n=$(( n + 1 ))
  echo "$n" >"$counter"
  CLOCK=$(( 100 + n ))
  DAY_SHIFT=30
  g fetch -q origin
  g switch -q main
  g merge -q --ff-only origin/main
  mkdir -p "$REPO/notes"
  printf 'Note %s from the teammate\n' "$n" >"$REPO/notes/teammate-$n.md"
  commit_paths "Add teammate note $n" "notes/teammate-$n.md"
  g push -q origin main
  echo "Teammate pushed to origin/main:"
  g log --oneline -1
}

cmd_clean() {
  [[ -d $LAB_ROOT ]] || { echo "Nothing to clean: $LAB_ROOT does not exist."; return 0; }
  [[ -f $LAB_ROOT/$MARKER ]] || die "$LAB_ROOT has no $MARKER file. Refusing to delete it."
  check_lab_root
  rm -rf "$LAB_ROOT"
  echo "Deleted $LAB_ROOT"
}

main() {
  case "${1:-}" in
    ''|-h|--help|help) usage ;;
    list)              cmd_list ;;
    clean)             cmd_clean ;;
    teammate)          [[ $# -eq 2 ]] || die "usage: $SCRIPT_NAME teammate <scenario>"
                       cmd_teammate "$2" ;;
    *)                 cmd_scenario "$1" ;;
  esac
}

main "$@"
