#!/usr/bin/env bash
# TEMPLATE: PreToolUse hook that blocks `cd` in Bash commands.
# Why: "use absolute paths, never cd" lives in a global instruction file as prose, and an
# agent may or may not follow prose. This hook enforces the rule (BLD §6, §8).
#
# Install (Claude Code; hook contract docs-checked 2026-12, https://code.claude.com/docs/en/hooks):
#   1. Copy to .claude/hooks/block-cd.sh and chmod +x it.
#   2. Add to .claude/settings.json (or ~/.claude/settings.json to cover all projects):
#      {
#        "hooks": {
#          "PreToolUse": [
#            { "matcher": "Bash",
#              "hooks": [ { "type": "command",
#                           "command": "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/block-cd.sh" } ] }
#          ]
#        }
#      }
#      ($CLAUDE_PROJECT_DIR shows up in many examples [verify]. An absolute path always works.)
#
# Contract: the tool call arrives as JSON on stdin. Exit 2 blocks the call, and stderr goes
# back to the model so it can correct itself. Exit 0 allows the call.
#
# Test that it fires:      echo '{"tool_input":{"command":"cd /tmp && ls"}}' | ./block-cd.sh; echo $?   # expect 2
# Test that it doesn't:    echo '{"tool_input":{"command":"ls /tmp/abcd"}}'  | ./block-cd.sh; echo $?   # expect 0
#
# Known gaps:
#  - False positive: it also matches `cd` inside a quoted string after ; or |,
#    e.g. echo "a; cd b". That's rare, and the agent can rephrase.
#  - False negative: it misses `cd` hidden inside `bash -c "..."`, eval, or a script file.
#    A pattern check like this only slows the agent down. The OS sandbox is what actually
#    stops it (SAF §3).

set -euo pipefail

# Fail closed. Without jq we can't inspect the command, and a non-2 exit would let the call through.
command -v jq >/dev/null 2>&1 || { echo "block-cd hook: jq not installed; blocking to be safe." >&2; exit 2; }

cmd="$(jq -r '.tool_input.command // ""')" || { echo "block-cd hook: could not parse hook input." >&2; exit 2; }

# Match `cd` at the start, or after ; & | ( or a newline, with optional leading whitespace.
if printf '%s\n' "$cmd" | grep -Eq '(^|[;&|(])[[:space:]]*cd([[:space:]]|$)'; then
  echo "Blocked: don't use 'cd'. Use absolute paths in the command instead (project rule)." >&2
  exit 2
fi

exit 0
