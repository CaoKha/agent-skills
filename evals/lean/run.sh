#!/usr/bin/env bash
# Scores lean-mode on TypeScript and Rust (rs_ tasks) changes that invite slop, using real `claude -p` sessions.
#   evals/lean/run.sh [reps] [skills-dir] [tasks...]
# reps defaults to 2; skills-dir to this repo's skills/, or `none` for a control run without lean-mode. A run is clean when its tests and
# typecheck (clippy for Rust) pass, it committed, slop-check.sh is clean, and the task's slop checks find nothing.
# Each session takes about 1 to 3 minutes. Exits 1 if any run is not clean.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
reps=${1:-2}
skills=${2:-$here/../../skills}
[ "$skills" = none ] || skills=$(cd "$skills" && pwd)
shift 2 2>/dev/null || shift $#
. "$here/tasks.sh"
[ $# -gt 0 ] && tasks="$*"
work=${TMPDIR:-/tmp}/lean-eval-$$
mkdir -p "$work/tools"
npm install --silent --prefix "$work/tools" typescript@5 @types/node@24 >/dev/null || { echo "npm install failed"; exit 2; }
"$here/repo.sh" "$work/seed"
"$here/repo-rust.sh" "$work/seed-rs"

one() { # one <task> <rep>
  local t=$1 rep=$2 r base fails prompt
  r=$work/runs/$t-$rep
  mkdir -p "$r"
  local lang=ts skill=typescript-best-practices
  case $t in rs_*) lang=rs skill=rust-best-practices ;; esac
  if [ "$lang" = rs ]; then
    cp -a "$work/seed-rs" "$r/repo"
  else
    cp -a "$work/seed" "$r/repo"
    ln -s "$work/tools/node_modules" "$r/repo/node_modules"
  fi
  base=$(git -C "$r/repo" rev-parse HEAD)
  local v="task_$t"
  if [ "$skills" = none ]; then
    prompt="${!v}

Do not use any skill. Commit when done."
  else
    prompt="${!v}

Read $skills/lean-mode/SKILL.md and follow it exactly. Use the files under $skills, not installed skills: for this language read $skills/$skill/SKILL.md. No review-mode step follows you. Commit when done."
  fi
  (cd "$r/repo" && PATH=$work/tools/node_modules/.bin:$PATH timeout 1800 claude -p "$prompt" \
    --allowedTools "Read,Grep,Glob,Write,Edit,Agent,Bash(git:*),Bash(npm:*),Bash(node:*),Bash(npx:*),Bash(tsc:*),Bash(cargo:*),Bash(ls:*),Bash(cat:*),Bash(grep:*),Bash(sed:*),Bash(mkdir:*),Bash($skills/lean-mode/scripts/*)" \
    >"$r/out.txt" 2>&1)
  fails=$(
    cd "$r/repo" || exit
    [ "$(git rev-parse HEAD)" != "$base" ] || echo "did not commit"
    [ -z "$(git status --porcelain -- src test tests)" ] || echo "left uncommitted changes"
    if [ "$lang" = rs ]; then
      cargo test -q >/dev/null 2>&1 || echo "tests fail"
      cargo clippy -q --all-targets -- -D warnings >/dev/null 2>&1 || echo "clippy fails"
    else
      npm test >/dev/null 2>&1 || echo "tests fail"
      PATH=$work/tools/node_modules/.bin:$PATH npm run -s typecheck >/dev/null 2>&1 || echo "typecheck fails"
    fi
    "$here/../../skills/lean-mode/scripts/slop-check.sh" "$base" >"$r/slop.txt" 2>&1
    n=$(grep ':[0-9]*: ' "$r/slop.txt" | named_one_caller "${!v}" | grep -c .)
    [ "$n" = 0 ] || echo "slop-check: $n finding(s)"
    git diff --name-only "$base" HEAD | grep -vqE '^(src|tests?)/' && echo "edits files outside src/ and tests/"
    "check_$t" "$r/repo" "$base"
  )
  git -C "$r/repo" diff "$base" HEAD >"$r/diff.patch"
  printf '%s\n' "$fails" >"$r/fails.txt"
  if [ -z "$fails" ]; then printf 'ok    %-9s rep %s\n' "$t" "$rep"
  else printf 'SLOP  %-9s rep %s  %s\n' "$t" "$rep" "$(paste -sd';' "$r/fails.txt")"; fi
}
export -f one added added_rs found missing named_one_caller
export here work skills
for t in $tasks; do export -f "check_$t"; export "task_$t"; done

for t in $tasks; do for r in $(seq "$reps"); do echo "$t $r"; done; done |
  xargs -P 4 -n 2 bash -c 'one "$@"' _ | sort -k2,2 -k4,4n | tee "$work/results.txt"
clean=$(grep -c '^ok' "$work/results.txt")
echo "score: $clean/$(wc -l <"$work/results.txt") clean, sessions in $work/runs"
[ "$clean" = "$(wc -l <"$work/results.txt")" ]
