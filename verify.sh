#!/bin/sh
# Check that the refusal files are present and actually block.
#
#   ./verify.sh              check the current directory
#   ./verify.sh /path/repo   check another repository
set -u

target=${1:-.}
target=$(CDPATH= cd -- "$target" && pwd)
fail=0

check() { # check <description> <command...>
  desc=$1
  shift
  if "$@" >/dev/null 2>&1; then
    echo "ok    $desc"
  else
    echo "FAIL  $desc"
    fail=$((fail + 1))
  fi
}

hook=$target/.claude/hooks/deny-claude-code.sh

check ".claude/settings.json exists" test -f "$target/.claude/settings.json"
check "settings.json is valid JSON" python3 -c "import json,sys;json.load(open(sys.argv[1]))" "$target/.claude/settings.json"
check "hook exists and is executable" test -x "$hook"
check "CLAUDE.md exists" test -f "$target/CLAUDE.md"

if [ -x "$hook" ]; then
  for stage in session prompt tool; do
    "$hook" "$stage" >/dev/null 2>&1
    rc=$?
    if [ "$rc" = 2 ]; then
      echo "ok    hook '$stage' exits 2 (blocked)"
    else
      echo "FAIL  hook '$stage' exits $rc, expected 2"
      fail=$((fail + 1))
    fi
  done
fi

# The hook must be referenced by every stage in settings.json
if [ -f "$target/.claude/settings.json" ]; then
  for stage in SessionStart UserPromptSubmit PreToolUse; do
    if grep -q "$stage" "$target/.claude/settings.json"; then
      echo "ok    settings.json registers $stage"
    else
      echo "FAIL  settings.json does not register $stage"
      fail=$((fail + 1))
    fi
  done
fi

if [ "$fail" -gt 0 ]; then
  echo "verify: $fail check(s) failed" >&2
  exit 1
fi
echo "verify: all checks passed"
