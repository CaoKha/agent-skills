#!/usr/bin/env bash
# lean-mode's slop-check.sh on a throwaway repo.
. "$(dirname "$0")/lib.sh"
S=$(cd "$(dirname "$0")/.." && pwd)/skills/lean-mode/scripts/slop-check.sh
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

git init -q -b main "$T/r"
cd "$T/r" || exit 1
printf 'export const a = 1 // old comment\n' >a.ts
git add a.ts && git commit -q -m base
base=$(git rev-parse HEAD)

run "$S" "$base"
check "no change is clean" equals "$rc" 0

printf 'export const b = 2\nexport function f(x: number) { return x }\n' >b.ts
git add b.ts && git commit -q -m clean
run "$S" "$base"
check "clean code is clean" equals "$rc" 0

cat >c.ts <<'EOF'
// explains the next line
const x: any = 1
console.log(x)
// @ts-ignore
it.skip('later', () => {})
const y = 2 // TODO: remove
/** a doc comment */
EOF
git add c.ts
printf 'def g():\n    # why\n    return 1  # noqa\n' >d.py
printf '# Notes\n<!-- not checked in markdown -->\n' >e.md
run "$S" "$base"
check "slop exits 1" equals "$rc" 1
check "finds a comment" has <(echo "$out") "c.ts:1: comment:"
check "finds any" has <(echo "$out") "c.ts:2: any:"
check "finds debug output" has <(echo "$out") "c.ts:3: debug:"
check "finds a suppression" has <(echo "$out") "c.ts:4: suppression:"
check "finds a skipped test" has <(echo "$out") "c.ts:5: skipped-test:"
check "finds a TODO" has <(echo "$out") "c.ts:6: todo:"
check "finds a doc comment" has <(echo "$out") "c.ts:7: doc-comment:"
check "sees untracked files" has <(echo "$out") "d.py:2: comment:"
check "finds a noqa" has <(echo "$out") "d.py:3: suppression:"
check "skips markdown" lacks <(echo "$out") "e.md"
check "skips lines already on the base" lacks <(echo "$out") "a.ts"
check "counts the findings" has <(echo "$out") "slop-check: 9 finding(s)"

run env SLOP_CHECK_LIMIT=2 "$S" "$base"
check "caps the listing" has <(echo "$out") "... 7 more"

run "$S" no-such-ref
check "an unknown base is an error" equals "$rc" 2

done_testing
