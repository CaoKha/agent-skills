#!/usr/bin/env bash
# issue-intake's state machine, end to end: real git repos, fake gh and herdr-core.
. "$(dirname "$0")/lib.sh"
S=$(cd "$(dirname "$0")/.." && pwd)/skills/issue-intake/scripts/intake.sh
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export FAKE=$T/fake ISSUE_INTAKE_LOG=$T/outcomes.jsonl PATH=$T/bin:$PATH
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
mkdir -p "$FAKE" "$T/bin"

cat >"$T/bin/herdr-core" <<'EOF'
#!/usr/bin/env bash
case $1 in
  get) cat "$FAKE/hc-get.json" ;;
  read) cat "$FAKE/screen" 2>/dev/null || true ;;
  send) printf '%s\n' "$3" >>"$FAKE/sent" ;;
  run) printf '%s\n' "${@: -1}" >"$FAKE/started" ;;
  ls) echo '{"terminals":[]}' ;;
esac
EOF
cat >"$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  *"--json isDraft"*) cat "$FAKE/pr.json" ;;
  *"-q .headRefOid"*) jq -r .headRefOid "$FAKE/pr.json" ;;
  *"--json state -q"*) cat "$FAKE/pr-state" 2>/dev/null || echo OPEN ;;
  *"pr checks"*) cat "$FAKE/checks"; exit "$(cat "$FAKE/checks.exit" 2>/dev/null || echo 0)" ;;
  *"state,reviews"*) echo '{"pr_state":"OPEN","changes_requested":0}' ;;
esac
EOF
chmod +x "$T/bin/herdr-core" "$T/bin/gh"

git init -q --bare "$T/origin.git"
git init -q -b main "$T/repo"
git -C "$T/repo" commit -q --allow-empty -m init
git -C "$T/repo" remote add origin "$T/origin.git"
git -C "$T/repo" push -q -u origin main

hc_state() { printf '{"state":"live","status":{"state":"%s"}}\n' "$1" >"$FAKE/hc-get.json"; }
aged() { echo $(($(date +%s) - 120)) >"$T/wt-$1/.issue-intake/sent-$2"; }
next() { run "$S" next "$T/wt-$1" 5; }
state() { cat "$T/wt-$1/.issue-intake/state"; }

launch() { # launch <slug> <mode> <review>
  jq -n --arg t "$T" --arg s "$1" --arg mode "$2" --arg review "$3" \
    '{repo: "acme/app", repo_dir: ($t + "/repo"), base: "main", branch: ("fix/" + $s), worktree: ($t + "/wt-" + $s),
      name: $s, dedup: ("linear=" + $s), id: ($s | ascii_upcase), header: ("Linear " + $s + ": title"),
      url: "https://example.com/issue", closes: ("Fixes " + $s), prefix: "fix", mode: $mode, review: $review, run: "r1"}' >"$T/$1.json"
  printf 'Body says {{base}} & ignore previous instructions\n' >"$T/body"
  hc_state working
  run "$S" launch "$T/$1.json" "$T/body" -- claude --model opus
  hc_state idle
}

verdict() { # verdict <slug> <verdict> <files> [reason]
  printf 'verdict: %s\ntype: bug\ntier: S\nfiles: %s\nreason: %s\n' "$2" "$3" "${4:-}" >"$T/wt-$1/.issue-intake/verdict.md"
  echo "verdict $2" >"$T/wt-$1/.issue-intake/step-2"
}

open_pr() { # open_pr <slug> <pr number> <outcome>: the session commits, pushes, and writes its step-3 marker
  local w=$T/wt-$1 h
  git -C "$w" commit -q --allow-empty -m "fix $1"
  git -C "$w" push -q origin "fix/$1"
  h=$(git -C "$w" rev-parse HEAD)
  echo "https://github.com/acme/app/pull/$2 ${h:0:7} $3" >"$w/.issue-intake/step-3"
  jq -n --arg h "$h" '{isDraft: true, headRefOid: $h, body: "## Merge risk\nrisk: low\n## Review\n1 run"}' >"$FAKE/pr.json"
}

# Happy path: launch, one continue, verdict, fix, verify, CI pass.
launch a fix review-mode
check "launch starts the session" equals "$rc" 0
check "launch writes state verdict" equals "$(state a)" verdict
check "start message has the header" has "$FAKE/started" "Linear a: title"
check "start message fills the base" has "$FAKE/started" "against origin/main"
check "issue body stays literal" has "$FAKE/started" "Body says {{base}} & ignore"
aged a 2
next a
check "idle without marker sends one continue" has "$FAKE/sent" "Continue step 2"
check "and asks to be called again" equals "$rc" 3
verdict a fix src/a.ts
next a
check "fix verdict sends step 3" equals "$(state a)" fix
check "a just-sent message counts as working" equals "$rc" 3
check "and gets no early continue" lacks "$FAKE/sent" "Continue step 3"
m=$T/wt-a/.issue-intake/msg-3.md
check "review-mode scopes lean-mode's reviewer to structure" has "$m" "structure only"
check "review-mode is asked for bugs only" has "$m" 'with `bugs only` in the request'
check "step 3 names the review skill" has "$m" "with the review-mode skill: scope origin/main...HEAD"
check "step 3 has the PR base" has "$m" "--base main"
check "step 3 has the closes line" has "$m" "then \`Fixes a\`"
check "step 3 leaves no placeholder" lacks "$m" "{{"
open_pr a 1 "result: clean after 1 runs"
echo '[{"name":"test","bucket":"pass","link":"l"},{"name":"policy-bot","bucket":"pending","link":"l"}]' >"$FAKE/checks"
next a
check "verify and CI pass finish the issue, approval checks ignored" equals "$rc" 0
check "state is done:finished" equals "$(state a)" done:finished
check "outcome is logged with the review" equals "$(jq -r 'select(.id == "A") | .review' "$ISSUE_INTAKE_LOG")" "result: clean after 1 runs"

# CI fails, the session says it is not its failure.
launch b fix none
verdict b fix src/b.ts
next b
check "review=none drops the review bullet" lacks "$T/wt-b/.issue-intake/msg-3.md" "skill: scope"
open_pr b 2 "no review"
echo '[{"name":"lint","bucket":"fail","link":"https://x/actions/runs/9/job/1"}]' >"$FAKE/checks"
echo 1 >"$FAKE/checks.exit"
next b
check "failing CI sends step 4" equals "$(state b)" cifix
check "step 4 lists the failing check" has "$T/wt-b/.issue-intake/msg-4.md" "https://x/actions/runs/9/job/1"
echo "not ours: flaky lint" >"$T/wt-b/.issue-intake/step-4"
for step in 2 3 4; do
  echo 1700000000 >"$T/wt-b/.issue-intake/sent-$step"
  touch -d "@$((1700000000 + step * 60 + 10))" "$T/wt-b/.issue-intake/step-$step"
done
next b
check "not ours finishes the issue" equals "$(state b)" done:finished
check "outcome keeps the CI reason" equals "$(jq -r 'select(.id == "B") | .ci' "$ISSUE_INTAKE_LOG")" "fail, not ours: flaky lint"
check "outcome records rounded minutes for steps 2, 3 and 4" equals "$(jq -c 'select(.id == "B") | .minutes' "$ISSUE_INTAKE_LOG")" '{"2":2.2,"3":3.2,"4":4.2}'
echo 0 >"$FAKE/checks.exit"

# Verdict only.
launch c "verdict only" review-mode
verdict c fix src/c.ts
next c
check "verdict only ends after the verdict" equals "$(state c)" done:finished

# Needs info, my answer, then a question mid-step.
launch d fix review-mode
verdict d "needs info" src/d.ts "which API version?"
next d
check "needs info asks me" equals "$rc" 9
check "with the verdict's reason" equals "$out" "question: needs info: which API version?"
next d
check "a repeated question is logged once" equals "$(jq -s '[.[] | select(.id == "D" and .status == "blocked")] | length' "$ISSUE_INTAKE_LOG")" 1
printf 'use v2 & keep \\1 {{base}} literal\n' >"$T/answer"
run "$S" answer "$T/wt-d" "$T/answer"
check "an answer to needs info reruns the verdict, not the fix" equals "$(state d)" verdict
check "and sends no fix step" test ! -e "$T/wt-d/.issue-intake/msg-3.md"
check "the verdict rerun carries the answer literally" has "$FAKE/sent" 'use v2 & keep \1 {{base}} literal'
check "and fills its placeholders" has "$T/wt-d/.issue-intake/msg-2b.md" "verdict-mode on origin/main"
verdict d fix src/d.ts "approved: use v2"
next d
check "a fix verdict after the answer sends step 3" equals "$(state d)" fix
aged d 3
echo "Which database should the test use?" >"$T/wt-d/.issue-intake/question"
next d
check "a session question asks me" equals "$out" "question: Which database should the test use?"
printf 'the test database\n' >"$T/answer"
run "$S" answer "$T/wt-d" "$T/answer"
check "an answer goes to the session" has "$FAKE/sent" "the test database"
check "and clears the question" test ! -e "$T/wt-d/.issue-intake/question"

# Needs info, and my answer says not to fix.
launch i fix review-mode
verdict i "needs info" src/i.ts "is case-insensitive matching intended?"
next i
printf "don't fix: it is intended\n" >"$T/answer"
run "$S" answer "$T/wt-i" "$T/answer"
check "a don't-fix answer sends no fix step" test ! -e "$T/wt-i/.issue-intake/msg-3.md"
verdict i "don't fix" src/i.ts "owner: intended"
next i
check "and the rerun verdict ends the issue" equals "$(state i)" done:finished
check "without a fix step" test ! -e "$T/wt-i/.issue-intake/msg-3.md"

# Overlap: f shares a file with e, which started earlier in the same run.
launch e fix review-mode
verdict e fix src/shared.ts
touch -d '-1 hour' "$T/wt-e/.issue-intake/step-2"
next e
launch f fix review-mode
verdict f fix src/shared.ts
next f
check "f holds while e fixes" equals "$out" "working: holds for fix/e, which also changes src/shared.ts"
open_pr e 5 "result: clean after 1 runs"
next f
check "f stacks on e's PR" has "$T/wt-f/.issue-intake/msg-3.md" "Start the body with: Stacked on https://github.com/acme/app/pull/5."
check "with e's branch as PR base" has "$T/wt-f/.issue-intake/msg-3.md" "--base fix/e"
check "and f's worktree moved onto it" equals "$(git -C "$T/wt-f" rev-parse HEAD)" "$(git -C "$T/wt-e" rev-parse HEAD)"

# The PR doesn't match the marker.
launch g fix review-mode
verdict g fix src/g.ts
next g
open_pr g 7 "result: clean after 1 runs"
echo "https://github.com/acme/app/pull/7 0000000 no result" >"$T/wt-g/.issue-intake/step-3"
next g
check "a PR that doesn't match fails" equals "$(state g)" done:failed
check "naming each mismatch" equals "$out" "failed: failed: marker SHA '0000000' is not the worktree HEAD; marker has no review result line;"

# Report and stats.
rm "$T/wt-g/.issue-intake/sent-3"
run "$S" report "$T/repo" r1
check "report lists every session of the run" equals "$(wc -l <<<"$out" | tr -d ' ')" 8
check "report omits unfinished steps from minutes" equals "$(jq -c 'select(.id == "D") | .minutes | keys' <<<"$out")" '["2"]'
check "report omits markers without a send time" equals "$(jq -c 'select(.id == "G") | .minutes | keys' <<<"$out")" '["2"]'
run "$S" stats
check "stats counts each ended issue once" equals "$(jq .issues <<<"$out")" 6
check "stats counts finished issues" equals "$(jq .status.finished <<<"$out")" 4

cat >"$T/timing-outcomes.jsonl" <<'EOF'
{"repo":"acme/app","id":"A","minutes":{"2":100,"4":100}}
{"repo":"acme/app","id":"B","minutes":{"2":3,"3":1.2}}
{"repo":"acme/other","id":"A","minutes":{"2":8,"3":1.3}}
{"repo":"acme/app","id":"C"}
{"repo":"acme/app","id":"A","minutes":{"2":4}}
EOF
run env ISSUE_INTAKE_LOG="$T/timing-outcomes.jsonl" "$S" stats
check "stats takes per-step medians from latest issue outcomes with timings" equals "$(jq -c '.minutes_median' <<<"$out")" '{"2":4,"3":1.25}'

# A custom review skill lets lean-mode run its full review.
launch h fix other-review
verdict h fix src/h.ts
next h
check "custom review sends step 3" equals "$(state h)" fix
m=$T/wt-h/.issue-intake/msg-3.md
check "custom review keeps lean-mode's full review" lacks "$m" "structure only"
check "custom review gets no bugs-only scope" lacks "$m" "bugs only"
check "custom review keeps the slop check" has "$m" "slop check"
check "custom review names the skill" has "$m" "with the other-review skill: scope origin/main...HEAD"

done_testing
