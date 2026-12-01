#!/usr/bin/env bash
# Usage: slop-check.sh [base-ref]
# Lists added lines (committed, staged, unstaged, untracked) that look like slop:
# comments, lint/type suppressions, skipped tests, debug output, TODOs, and `any`.
# Exits 1 when it finds something, 0 when clean, 2 on error.
set -u

top=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "slop-check: not a git repository" >&2; exit 2; }
cd "$top" || exit 2

base=${1:-}
if [ -z "$base" ]; then
  for ref in origin/HEAD origin/main main origin/master master; do
    if git rev-parse -q --verify "$ref^{commit}" >/dev/null; then
      base=$(git merge-base HEAD "$ref") && break
    fi
  done
fi
base=${base:-HEAD}
git rev-parse -q --verify "$base^{commit}" >/dev/null || { echo "slop-check: unknown base '$base'" >&2; exit 2; }

limit=${SLOP_CHECK_LIMIT:-50}

{
  git diff -U0 --no-color --no-ext-diff "$base" --
  git ls-files --others --exclude-standard | while IFS= read -r f; do
    [ -f "$f" ] || continue
    git diff -U0 --no-color --no-ext-diff --no-index /dev/null "$f"
  done
} | awk '
  /^\+\+\+ / { f = substr($0, 5); sub(/^b\//, "", f); next }
  /^@@/ { match($0, /\+[0-9]+/); n = substr($0, RSTART + 1, RLENGTH - 1); next }
  /^\+/ { print f "\t" n "\t" substr($0, 2); n++ }
' | awk -F'\t' -v limit="$limit" '
  {
    f = $1; l = $2; t = substr($0, length($1) + length($2) + 3)
    if (f ~ /(\.md|\.mdx|\.txt|\.lock|\.snap|\.svg|-lock\.json|-lock\.yaml|\.sum)$/) next
    e = f; sub(/.*\//, "", e); e = (e ~ /\./) ? tolower(substr(e, match(e, /\.[^.]*$/) + 1)) : ""
    cstyle = e ~ /^(js|jsx|ts|tsx|mjs|cjs|mts|cts|go|rs|java|kt|kts|swift|c|h|cc|cpp|hpp|cs|scala|dart|php|css|scss|less|vue|svelte|astro|zig|proto)$/
    hstyle = e ~ /^(py|sh|bash|zsh|fish|rb|yml|yaml|toml|r|pl|ex|exs|tf|nix|ini|conf)$/ || f ~ /(^|\/)(Dockerfile|Makefile|Justfile)$/

    cat = ""
    if (t ~ /@ts-(ignore|expect-error|nocheck)|eslint-disable|biome-ignore|oxlint-disable|# *type: *ignore|# *noqa|# *pyright: *ignore|\/\/ *nolint|#\[allow\(|@SuppressWarnings|istanbul ignore|c8 ignore/)
      cat = "suppression"
    else if (t ~ /(describe|it|test|context)\.(skip|only|todo)\(|(^|[^A-Za-z0-9_.])x(it|describe|test)\(|@pytest\.mark\.(skip|xfail)|t\.Skip\(|#\[ignore\]|@Disabled/)
      cat = "skipped-test"
    else if (t ~ /console\.(log|debug|trace)\(|(^|[^A-Za-z0-9_])debugger *;?[ \t]*$|dbg!\(|breakpoint\(\)/)
      cat = "debug"
    else if (t ~ /(TODO|FIXME|XXX|HACK)([^A-Za-z]|$)/)
      cat = "todo"
    else if (e ~ /^(ts|tsx|mts|cts|vue|svelte)$/ && t ~ /(: *any|as any|<any>|any\[\])([^A-Za-z0-9_]|$)/)
      cat = "any"
    else if (cstyle && t ~ /^[ \t]*(\/\*\*|\/\/\/)/)
      cat = "doc-comment"
    else if ((cstyle && (t ~ /^[ \t]*(\/\/|\/\*|\*\/|\*( |$))/ || t ~ /[;{}),][ \t]+\/\/ /)) || (hstyle && t ~ /^[ \t]*#/ && !(l == 1 && t ~ /^#!/)) || (e == "sql" && t ~ /^[ \t]*--/) || t ~ /^[ \t]*<!--/)
      cat = "comment"

    if (cat == "") next
    c++
    if (c <= limit) { gsub(/^[ \t]+/, "", t); if (length(t) > 120) t = substr(t, 1, 117) "..."; printf "%s:%s: %s: %s\n", f, l, cat, t }
  }
  END {
    if (c > limit) printf "... %d more (set SLOP_CHECK_LIMIT to see them)\n", c - limit
    if (c > 0) { printf "slop-check: %d finding(s)\n", c; exit 1 }
    print "slop-check: clean"
  }
'
