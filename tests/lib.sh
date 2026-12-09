#!/usr/bin/env bash
# Shared helpers for the script tests. Source it; end the test file with `done_testing`.
set -uo pipefail

passed=0
failed=0

check() { # check <name> <command...>: passes when the command succeeds
  local name=$1
  shift
  if "$@" >/dev/null 2>&1; then passed=$((passed + 1)); else failed=$((failed + 1)); echo "FAIL: $name"; fi
}

has() { grep -qF -- "$2" "$1"; }
lacks() { ! grep -qF -- "$2" "$1"; }
equals() { [ "$1" = "$2" ]; }

run() { # run <command...>: sets $out and $rc
  rc=0
  out=$("$@" 2>&1) || rc=$?
}

done_testing() {
  echo "$(basename "$0"): $passed passed, $failed failed"
  [ "$failed" = 0 ]
}
