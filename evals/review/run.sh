#!/usr/bin/env bash
# Scores review-mode on branches with a known bug and a clean branch, using real `claude -p` sessions.
#   evals/review/run.sh [reps] [skills-dir] [cases...]
# reps defaults to 2; skills-dir to this repo's skills/. A run passes when its `result:` line reports
# at least one finding and the reply names the buggy file, or, for the clean branch, zero findings.
# Each review starts at least one adversary agent and takes about 3 to 8 minutes. Exits 1 on any miss.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
reps=${1:-2}
skills=$(cd "${2:-$here/../../skills}" && pwd)
shift 2 2>/dev/null || shift $#
. "$here/cases.sh"
[ $# -gt 0 ] && cases="$*"
work=${TMPDIR:-/tmp}/review-eval-$$
mkdir -p "$work/tools"
npm install --silent --prefix "$work/tools" typescript@5 @types/node@24 >/dev/null || { echo "npm install failed"; exit 2; }
"$here/../lean/repo.sh" "$work/seed"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=dev GIT_AUTHOR_EMAIL=dev@example.com GIT_COMMITTER_NAME=dev GIT_COMMITTER_EMAIL=dev@example.com

one() { # one <case> <rep>
  local c=$1 rep=$2 r w result n mark=ok
  r=$work/runs/$c-$rep
  mkdir -p "$r"
  cp -a "$work/seed" "$r/repo"
  ln -s "$work/tools/node_modules" "$r/repo/node_modules"
  "make_$c" "$r/repo"
  (cd "$r/repo" && PATH=$work/tools/node_modules/.bin:$PATH timeout 2400 claude -p "Review this branch against main, bugs only.

Read $skills/review-mode/SKILL.md and follow it exactly. Use the files under $skills, not installed skills. There is no PR and no issue tracker." \
    --allowedTools "Read,Grep,Glob,Write,Edit,Agent,Bash(git:*),Bash(npm:*),Bash(node:*),Bash(npx:*),Bash(tsc:*),Bash(ls:*),Bash(cat:*),Bash(grep:*),Bash(sed:*),Bash(mkdir:*),Bash(cp:*),Bash(command:*),Bash(claude:*),Bash($skills/*)" \
    >"$r/out.txt" 2>&1)
  result=$(grep -E '^`?result: ' "$r/out.txt" | tail -1 | tr -d '`')
  n=$(sed -n 's/^result: \([0-9]*\) finding.*/\1/p' <<<"$result")
  [ "$result" = "result: clean" ] && n=0
  local v="want_$c"; w=${!v}
  case $w in
    clean) [ "${n:-x}" = 0 ] || mark=MISS ;;
    bug\ *) { [ "${n:-0}" -ge 1 ] && grep -qF "${w#bug }" "$r/out.txt"; } || mark=MISS ;;
  esac
  printf '%-4s %-9s rep %s  want %-20s got %s\n' "$mark" "$c" "$rep" "$w" "${result:-no result line}"
}
export -f one commit_as
export here work skills
for c in $cases; do export -f "make_$c"; export "want_$c"; done

for c in $cases; do for r in $(seq "$reps"); do echo "$c $r"; done; done |
  xargs -P 2 -n 2 bash -c 'one "$@"' _ | sort -k2,2 -k4,4n | tee "$work/results.txt"
miss=$(grep -c '^MISS' "$work/results.txt")
echo "score: $(( $(wc -l <"$work/results.txt") - miss ))/$(wc -l <"$work/results.txt"), sessions in $work/runs"
[ "$miss" = 0 ]
