#!/usr/bin/env bash
# The issue-intake state machine. The agent running the skill picks issues, writes one
# config per issue, launches it, and calls `next` until it ends; this script does the rest.
#   intake.sh gate <parallel> <deadline-epoch>
#   intake.sh launch [--reuse] <config.json> <body-file> -- <agent> [args...]
#   intake.sh next <worktree> [max-seconds]
#   intake.sh answer <worktree> <answer-file>
#   intake.sh report <repo-dir> <run>
#   intake.sh stats
# Used by next, and callable for debugging:
#   intake.sh send <name> <worktree> <k> <message-file>
#   intake.sh step <name> <worktree> <k> [max-seconds]
#   intake.sh overlap <repo-dir> <worktree>
#   intake.sh verify <worktree> <review>
#   intake.sh ci <worktree> [max-seconds]
#   intake.sh log <worktree> <status>
# Exit codes: 0 ok or finished, 1 failed, 2 stop the batch, 3 call again, 4 stuck,
# 5 a dialog waits in the terminal, 6 idle with no marker, 7 exited, 9 a question for me.
# ci adds: 4 pending past 60 min, 6 failing after 2 fix rounds, 8 failing (send step 4).
set -euo pipefail
shopt -u patsub_replacement 2>/dev/null || true

hc=herdr-core
state_dir=.issue-intake
self=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
msgs=$(dirname "$self")/messages
outcomes=${ISSUE_INTAKE_LOG:-${XDG_STATE_HOME:-$HOME/.local/state}/issue-intake/outcomes.jsonl}
approval_checks='^policy-bot' # checks that wait for a human approval: never part of CI

hex() { od -An -tx1 -N16 /dev/urandom | tr -d ' \n'; }

is_busy() { # stdin: herdr-core get JSON
  jq -e '.status.state == "working" and ((.status.msg // "") | endswith("still running") | not)' >/dev/null
}

screen() { echo "--- screen"; $hc read "$1" --lines 40 2>&1 || true; }

login_shell() {
  if [ "$(uname)" = Darwin ]; then dscl . -read ~ UserShell | awk '{print $2}'
  else getent passwd "$USER" | cut -d: -f7; fi
}

free_mb() {
  if [ "$(uname)" = Darwin ]; then
    vm_stat | awk '/page size/{p=$8} /Pages (free|inactive|speculative|purgeable)/{gsub(/\./,"",$NF); s+=$NF} END{print int(s*p/1048576)}'
  else awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo; fi
}

cfg() { jq -r --arg k "$1" '.[$k] // empty' "$dir/config.json"; }

vfield() { sed -n "s/^$1:[[:space:]]*//p" "$dir/verdict.md" 2>/dev/null | head -1; }

fill() { # fill <template> key=value...: values replace {{key}} literally, in order
  local t kv
  t=$(<"$msgs/$1.md")
  shift
  for kv in "$@"; do t=${t//"{{${kv%%=*}}}"/${kv#*=}}; done
  printf '%s\n' "$t" | sed '/./,$!d'
}

gate() {
  local parallel=${1:?parallel} deadline=${2:?deadline-epoch} until=$((SECONDS + 540))
  while :; do
    local addrs busy=0 a j
    addrs=$($hc ls --json | jq -r '.terminals[] | select((.name // "") | test("-[0-9]+$")) | .address') ||
      { echo "stop: herdr-core ls failed"; exit 2; }
    for a in $addrs; do
      if j=$($hc get "$a" 2>/dev/null); then is_busy <<<"$j" && busy=$((busy + 1))
      else busy=$((busy + 1)); fi
    done
    [ "$busy" -lt "$parallel" ] && break
    [ "$(date +%s)" -ge "$deadline" ] && { echo "stop: $busy issue sessions busy past the deadline"; exit 2; }
    [ $SECONDS -ge $until ] && { echo "wait: $busy issue sessions busy, call again"; exit 3; }
    sleep 30
  done
  local mb; mb=$(free_mb)
  [ "$mb" -lt 6144 ] && { echo "stop: free memory ${mb} MB, under 6 GB"; exit 2; }
  echo "ok: free memory ${mb} MB"
}

launch() {
  local reuse=
  [ "${1:-}" = --reuse ] && { reuse=1; shift; }
  local config=$1 body=$2
  shift 2
  [ "${1:-}" = -- ] && shift
  [ $# -ge 1 ] || { echo "usage: launch [--reuse] <config.json> <body-file> -- <agent> [args...]"; exit 2; }
  local k missing=
  for k in repo repo_dir base branch worktree name dedup id header url closes prefix mode review run; do
    [ -n "$(jq -r --arg k "$k" '.[$k] // empty' "$config")" ] || missing+=" $k"
  done
  [ -z "$missing" ] || { echo "failed: $config has no$missing"; exit 1; }
  local wt dir name base space=
  wt=$(jq -r .worktree "$config"); dir=$wt/$state_dir; name=$(jq -r .name "$config"); base=$(jq -r .base "$config")

  if [ -n "$reuse" ]; then
    local a
    for a in $($hc ls --json | jq -r --arg c "$wt" '.terminals[] | select(.cwd == $c) | .address'); do
      space=$($hc get "$a" | jq -r '.labels["herdr.space"] // empty') && [ -n "$space" ] && break
    done
    rm -rf "$dir"
  else
    local repo_dir; repo_dir=$(jq -r .repo_dir "$config")
    git -C "$repo_dir" fetch origin "$base" -q || { echo "failed: git fetch origin $base"; exit 1; }
    git -C "$repo_dir" worktree add -q -b "$(jq -r .branch "$config")" "$wt" "origin/$base" || { echo "failed: worktree add $wt"; exit 1; }
  fi
  space=${space:-sp$(hex)}

  mkdir -p "$dir"
  echo '*' >"$dir/.gitignore"
  cp "$config" "$dir/config.json"
  fill start header="$(cfg header)" url="$(cfg url)" base="$base" ask_rule="$(<"$msgs/ask-rule.md")" \
    body="$(head -c 4000 "$body")" >"$dir/msg-2.md"
  echo verdict >"$dir/state"
  date +%s >"$dir/sent-2"

  local shell; shell=$(login_shell)
  $hc run --bg --no-parent --outlive-parent --keep --name "$name" --cwd "$wt" \
    --label "herdr.space=$space" --label "herdr.tab=tb$(hex)" --label "$(cfg dedup)" \
    -- "$shell" -lic 'exec "$@"' issue-intake "$@" "$(cat "$dir/msg-2.md")" >/dev/null ||
    { echo "stop: herdr-core run failed for $name"; exit 2; }

  local i j
  for i in $(seq 20); do
    j=$($hc get "$name" 2>/dev/null) || j='{}'
    [ "$(jq -r '.status.state // empty' <<<"$j")" = working ] && { echo "started: $name in $wt"; exit 0; }
    sleep 3
  done
  echo "stop: $name not working after 60 s, state $(jq -r '.status.state // .state // "unknown"' <<<"$j")"
  screen "$name"
  exit 2
}

send() {
  local name=$1 wt=$2 k=$3 file=$4 dir=$2/$state_dir
  date +%s >"$dir/sent-$k"
  rm -f "$dir/step-$k" "$dir/continued-$k" "$dir/question"
  $hc send "$name" "$(cat "$file")" >/dev/null
  echo "sent: step $k to $name"
}

step() {
  local name=$1 wt=$2 k=$3 max=${4:-540} dir=$2/$state_dir
  local until=$((SECONDS + max)) limit=45 sent j
  [ "$k" = 3 ] && limit=90
  sent=$(cat "$dir/sent-$k" 2>/dev/null || date +%s)
  while :; do
    j=$($hc get "$name" 2>/dev/null) || { echo "exited: herdr-core get $name failed"; exit 7; }
    is_busy <<<"$j" || break
    [ $(($(date +%s) - sent)) -ge $((limit * 60)) ] && { echo "stuck: step $k past $limit min"; screen "$name"; exit 4; }
    [ $SECONDS -ge $until ] && { echo "working: call again"; exit 3; }
    $hc wait "$name" --timeout 60 >/dev/null 2>&1 || true
  done
  [ -s "$dir/step-$k" ] && { echo "marker: $(head -1 "$dir/step-$k")"; exit 0; }
  [ $(($(date +%s) - sent)) -lt 60 ] && { echo "working: message sent under 60 s ago"; exit 3; }
  if [ "$(jq -r .state <<<"$j")" != live ]; then echo "exited: exit code $(jq -r .exit_code <<<"$j")"; screen "$name"; exit 7; fi
  if [ "$(jq -r '.status.state // empty' <<<"$j")" = blocked ]; then echo "blocked"; screen "$name"; exit 5; fi
  echo "idle: no step-$k file"
  screen "$name"
  exit 6
}

verdict_files() { # $1 = worktree: the paths on the verdict's files line, one per line
  sed -n 's/^files:[[:space:]]*//p' "$1/$state_dir/verdict.md" 2>/dev/null | head -1 | tr -d '`' | tr ', ' '\n\n' | sed 's/:[0-9].*$//; /^$/d' | sort -u
}

overlap() {
  local repo_dir=$1 wt=$2 me other shared branch url state
  me=$(verdict_files "$wt")
  [ -n "$me" ] || exit 0
  git -C "$repo_dir" worktree list --porcelain | sed -n 's/^worktree //p' | while read -r other; do
    [ "$other" = "$wt" ] && continue
    [ -f "$other/$state_dir/verdict.md" ] || continue
    grep -q '^verdict: fix' "$other/$state_dir/verdict.md" || [ -e "$other/$state_dir/sent-3" ] || continue
    [ -e "$other/$state_dir/sent-3" ] || [ "$other/$state_dir/step-2" -ot "$wt/$state_dir/step-2" ] || continue
    shared=$(comm -12 <(echo "$me") <(verdict_files "$other") | paste -sd, -)
    [ -n "$shared" ] || continue
    branch=$(git -C "$other" branch --show-current)
    state=fixing
    if [ -s "$other/$state_dir/step-3" ]; then
      url=$(head -1 "$other/$state_dir/step-3" | cut -d' ' -f1)
      case $(gh pr view "$url" --json state -q .state 2>/dev/null) in
        MERGED) state="merged $url" ;;
        CLOSED) continue ;;
        *) state="pr $url" ;;
      esac
    fi
    printf '%s\t%s\t%s\t%s\n' "$state" "$branch" "$other" "$shared"
  done
}

verify() { # checks the PR against what the step-3 marker claims: <PR URL> <HEAD SHA> <outcome>
  local wt=$1 review=$2 dir=$1/$state_dir url sha outcome j body head bad=
  read -r url sha outcome <"$dir/step-3"
  j=$(gh pr view "$url" --json isDraft,body,headRefOid) || { echo "failed: gh pr view $url"; exit 1; }
  body=$(jq -r .body <<<"$j")
  head=$(git -C "$wt" rev-parse HEAD)
  [ "$(jq -r .isDraft <<<"$j")" = true ] || bad+=" not a draft;"
  [ "$(jq -r .headRefOid <<<"$j")" = "$head" ] || bad+=" PR head is not the worktree HEAD $head;"
  [ -n "$sha" ] && [ "${head#"$sha"}" != "$head" ] || bad+=" marker SHA '$sha' is not the worktree HEAD;"
  if [ "$review" != none ]; then
    [[ $outcome == "result: "* ]] || bad+=" marker has no review result line;"
    grep -q '^risk: ' <<<"$body" || bad+=" body has no risk: line;"
    grep -q '^## Review' <<<"$body" || bad+=" body has no ## Review section;"
  fi
  [ -z "$bad" ] || { echo "failed:$bad"; exit 1; }
  echo "verified: $url"
}

ci() {
  local wt=$1 max=${2:-540} dir=$1/$state_dir url since out fail pending fixes
  local until=$((SECONDS + max))
  read -r url _ <"$dir/step-3"
  since=$(date -r "$dir/step-4" +%s 2>/dev/null || date -r "$dir/step-3" +%s)
  while :; do
    out='[]'
    if [ "$(gh pr view "$url" --json headRefOid -q .headRefOid)" = "$(git -C "$wt" rev-parse HEAD)" ]; then
      out=$(gh pr checks "$url" --json name,bucket,link 2>&1) || case $out in
        \[*) ;;
        *"no checks reported"*) out='[]' ;;
        *) echo "failed: gh pr checks: $out"; exit 1 ;;
      esac
      out=$(jq --arg re "$approval_checks" '[.[] | select(.name | test($re) | not)]' <<<"$out")
    fi
    pending=$(jq '[.[] | select(.bucket == "pending")] | length' <<<"$out")
    fail=$(jq -r '.[] | select(.bucket == "fail") | "\(.name)\t\(.link)"' <<<"$out")
    if [ "$pending" = 0 ] && [ -n "$fail" ]; then
      echo "$fail"
      fixes=$(cat "$dir/ci-fixes" 2>/dev/null || echo 0)
      if [ "$fixes" -ge 2 ]; then echo fail >"$dir/ci"; echo "failed: CI still failing after $fixes fix rounds"; exit 6; fi
      echo $((fixes + 1)) >"$dir/ci-fixes"
      echo "failed: send step 4"; exit 8
    fi
    if [ "$pending" = 0 ] && { [ "$out" != '[]' ] || [ $(($(date +%s) - since)) -ge 300 ]; }; then
      echo pass >"$dir/ci"; echo "pass: $(jq length <<<"$out") checks"; exit 0
    fi
    if [ $(($(date +%s) - since)) -ge 3600 ]; then echo pending >"$dir/ci"; echo "pending: CI past 60 min"; exit 4; fi
    [ $SECONDS -ge $until ] && { echo "working: call again"; exit 3; }
    sleep 30
  done
}

summary() { # one JSON object for the session in worktree $1
  local wt=$1 dir=$1/$state_dir pr= sha= outcome= ci step sent ended minutes
  [ -s "$dir/step-3" ] && read -r pr sha outcome <"$dir/step-3"
  ci=$(cat "$dir/ci" 2>/dev/null || true)
  grep -q '^not ours' "$dir/step-4" 2>/dev/null && ci="fail, $(head -1 "$dir/step-4")"
  minutes=$(
    for step in 2 3 4; do
      [ -f "$dir/step-$step" ] && [ -f "$dir/sent-$step" ] || continue
      sent=$(cat "$dir/sent-$step") && [ -n "$sent" ] || continue
      ended=$(date -r "$dir/step-$step" +%s) || continue
      printf '%s %s\n' "$step" "$((ended - sent))"
    done | jq -Rn '[inputs | split(" ") | {(.[0]): (.[1] | tonumber / 6 | round / 10)}] | add // {}'
  )
  jq -nc --argjson c "$(cat "$dir/config.json" 2>/dev/null || echo '{}')" --arg worktree "$wt" \
    --arg state "$(cat "$dir/state" 2>/dev/null || true)" --arg question "$(cat "$dir/question" 2>/dev/null || true)" \
    --arg verdict "$(vfield verdict)" --arg type "$(vfield type)" --arg tier "$(vfield tier)" \
    --arg evidence "$(vfield evidence | cut -d: -f1)" --arg reason "$(vfield reason)" \
    --arg review "$outcome" --arg ci "$ci" --argjson ci_fixes "$(cat "$dir/ci-fixes" 2>/dev/null || echo 0)" --argjson minutes "$minutes" \
    --arg pr "$pr" --argjson problems "$(cat "$dir/problems" 2>/dev/null | jq -Rsc 'split("\n") | map(select(. != ""))')" \
    '{repo: $c.repo, id: $c.id, name: $c.name, branch: $c.branch, mode: $c.mode, $worktree, $state, $question,
      $verdict, $type, $tier, $evidence, $reason, $review, $ci, $ci_fixes, $pr, $problems, $minutes}
     | with_entries(select(.value != null and .value != "" and .value != []))'
}

log() {
  local wt=$1 status=$2
  mkdir -p "$(dirname "$outcomes")"
  summary "$wt" | jq -c --arg time "$(date -u +%FT%TZ)" --arg status "$status" '{$time, $status} + del(.state, .question)' >>"$outcomes"
  echo "logged: $status to $outcomes"
}

report() {
  local repo_dir=$1 run=$2 wt
  git -C "$repo_dir" worktree list --porcelain | sed -n 's/^worktree //p' | while read -r wt; do
    [ "$(jq -r '.run // empty' "$wt/$state_dir/config.json" 2>/dev/null)" = "$run" ] && summary "$wt"
  done
  true
}

answer() {
  local wt=$1 file=$2 dir=$1/$state_dir
  case $(cat "$dir/state") in
    asked) cp "$file" "$dir/approval"; echo "approved: call next" ;;
    overlap) head -1 "$file" >"$dir/base-choice"; echo "base chosen: call next" ;;
    *) $hc send "$(cfg name)" "$(cat "$file")" >/dev/null; rm -f "$dir/question"; echo "answered: call next" ;;
  esac
}

finish() { # finish <status> <exit code> <message>
  echo "done:$1" >"$dir/state"
  "$self" log "$wt" "$1" >/dev/null
  echo "$1: $3"
  exit "$2"
}

ask() { # ask <question>: blocks the session on me, logged once per question
  local q=$1
  if [ "$(cat "$dir/logged-question" 2>/dev/null)" != "$q" ]; then
    "$self" log "$wt" blocked >/dev/null
    printf '%s\n' "$q" >"$dir/logged-question"
  fi
  echo "question: $q"
  exit 9
}

wait_marker() { # wait_marker <k> <seconds>: sets marker, or exits with next's code
  local k=$1 out rc=0
  out=$("$self" step "$(cfg name)" "$wt" "$k" "$2") || rc=$?
  case $rc in
    0) marker=$(head -1 "$dir/step-$k") ;;
    3) echo "working: step $k"; exit 3 ;;
    4) finish stuck 4 "$out" ;;
    5) echo "dialog: step $k waits on a dialog in its terminal"; echo "$out"; exit 5 ;;
    6)
      [ -s "$dir/question" ] && ask "$(cat "$dir/question")"
      if [ ! -e "$dir/continued-$k" ]; then
        touch "$dir/continued-$k"
        $hc send "$(cfg name)" "Continue step $k and finish it. End as the step says." >/dev/null
        echo "working: idle with no marker, sent continue for step $k"
        exit 3
      fi
      finish stuck 4 "idle in step $k with no marker after one continue"$'\n'"$out" ;;
    7) finish exited 7 "$out" ;;
    *) finish failed 1 "$out" ;;
  esac
}

choose_base() { # reads overlap output; sets stack_base, pr_base, overlap_note, pr_note, or exits
  local out=$1 base st branch other shared url prs= n=0 choice
  base=$(cfg base)
  stack_base=origin/$base pr_base=$base overlap_note= pr_note=
  choice=$(cat "$dir/base-choice" 2>/dev/null || true)
  while IFS=$'\t' read -r st branch other shared; do
    case $st in
      merged*)
        git -C "$wt" fetch -q origin "$base" && git -C "$wt" reset -q --keep "origin/$base" ||
          finish failed 1 "reset onto origin/$base failed" ;;
      fixing)
        if [ "$(jq -r '.run // empty' "$other/$state_dir/config.json" 2>/dev/null)" = "$(cfg run)" ] &&
          [[ $(cat "$other/$state_dir/state" 2>/dev/null) != done:* ]]; then
          echo "working: holds for $branch, which also changes $shared"
          exit 3
        fi
        pr_note+="Under ## Review, name the overlap with $branch, which also changes $shared and has no PR yet. " ;;
      pr\ *)
        url=${st#pr }
        [ -n "$choice" ] && [ "$choice" != "$branch" ] && continue
        prs+="$url "
        n=$((n + 1))
        stack_base=origin/$branch pr_base=$branch
        overlap_note="This branch now sits on $branch ($url), which also changes $shared. Check that the cause and plan in .issue-intake/verdict.md still hold on it; if not, ask me."
        pr_note="Start the body with: Stacked on $url. $pr_note" ;;
    esac
  done <<<"$out"
  [ "$n" -le 1 ] || ask "overlaps ${prs% }: answer with the branch to stack on"
  if [ "$n" = 1 ]; then
    git -C "$wt" fetch -q origin "$pr_base" && git -C "$wt" reset -q --keep "$stack_base" ||
      finish failed 1 "reset onto $stack_base failed"
  fi
  echo "$pr_base" >"$dir/pr-base"
}

send_fix() {
  local review approval_line= lean_note= review_scope='' review_done= review_item= outcome="no review"
  review=$(cfg review)
  [ -s "$dir/approval" ] &&
    approval_line="Approved: $(cat "$dir/approval"). First rewrite .issue-intake/verdict.md: verdict fix, and the approval in reason."
  if [ "$review" != none ]; then
    if [ "$review" = review-mode ]; then
      lean_note="At tier M or L, run lean-mode's reviewer with 'structure only' in its brief. The review below does the bug hunt. Still run the slop check. "
      review_scope=", with \`bugs only\` in the request: lean-mode covers structure"
    fi
    review_done=", the $review review ended in result: clean or ran 3 times"
    review_item=$(fill review review="$review" review_scope="$review_scope" stack_base="$stack_base")
    outcome="<the review's last result line> after <n> runs"
  fi
  fill fix review_done="$review_done" lean_note="$lean_note" review_item="$review_item" outcome="$outcome" \
    stack_base="$stack_base" pr_base="$pr_base" prefix="$(cfg prefix)" closes="$(cfg closes)" \
    ask_rule="$(<"$msgs/ask-rule.md")" pr_note="$pr_note" overlap_note="$overlap_note" \
    approval_line="$approval_line" >"$dir/msg-3.md"
  "$self" send "$(cfg name)" "$wt" 3 "$dir/msg-3.md" >/dev/null
}

next() {
  local wt=$1 max=${2:-540} dir=$1/$state_dir
  local until=$((SECONDS + max)) marker out rc left stack_base pr_base overlap_note pr_note
  [ -s "$dir/config.json" ] || { echo "failed: no $dir/config.json; launch it first"; exit 1; }
  while :; do
    left=$((until - SECONDS))
    [ "$left" -gt 0 ] || { echo "working: call again"; exit 3; }
    case $(cat "$dir/state") in
      done:*)
        echo "ended: $(cat "$dir/state")"
        exit 0 ;;
      verdict)
        wait_marker 2 "$left"
        [ "$(cfg mode)" = fix ] || finish finished 0 "$marker"
        case ${marker#verdict } in
          fix) echo overlap >"$dir/state" ;;
          "needs info") echo asked >"$dir/state" ;;
          *) finish finished 0 "$marker" ;;
        esac ;;
      asked)
        [ -s "$dir/approval" ] && echo overlap >"$dir/state" || ask "needs info: $(vfield reason)" ;;
      overlap)
        out=$("$self" overlap "$(cfg repo_dir)" "$wt") || finish failed 1 "overlap check failed: $out"
        choose_base "$out"
        send_fix
        echo fix >"$dir/state" ;;
      fix)
        wait_marker 3 "$left"
        out=$("$self" verify "$wt" "$(cfg review)") || finish failed 1 "$out"
        echo ci >"$dir/state" ;;
      ci)
        rc=0
        out=$("$self" ci "$wt" "$left") || rc=$?
        case $rc in
          0) finish finished 0 "CI $out" ;;
          3) echo "working: CI running"; exit 3 ;;
          4 | 6) finish finished 0 "CI $out" ;;
          8)
            fill cifix pr_url="$(cut -d' ' -f1 "$dir/step-3")" pr_base="$(cat "$dir/pr-base")" \
              ask_rule="$(<"$msgs/ask-rule.md")" failing_checks="$(grep -v '^failed:' <<<"$out")" >"$dir/msg-4.md"
            "$self" send "$(cfg name)" "$wt" 4 "$dir/msg-4.md" >/dev/null
            echo cifix >"$dir/state" ;;
          *) finish failed 1 "$out" ;;
        esac ;;
      cifix)
        wait_marker 4 "$left"
        case $marker in
          pushed*) echo ci >"$dir/state" ;;
          *) finish finished 0 "CI failing, $marker" ;;
        esac ;;
      *) echo "failed: unknown state $(cat "$dir/state")"; exit 1 ;;
    esac
  done
}

stats() {
  [ -s "$outcomes" ] || { echo "no outcomes yet in $outcomes"; exit 0; }
  jq -sc 'group_by([.repo, .id]) | map(last) | .[]' "$outcomes" | while read -r line; do
    local pr state='{}'
    pr=$(jq -r '.pr // empty' <<<"$line")
    [ -n "$pr" ] && state=$(gh pr view "$pr" --json state,reviews \
      -q '{pr_state: .state, changes_requested: ([.reviews[] | select(.state == "CHANGES_REQUESTED")] | length)}' 2>/dev/null || echo '{}')
    jq -c --argjson s "$state" '. + $s' <<<"$line"
  done | jq -s '
    def count(f): map(f) | group_by(.) | map({(.[0] // "none" | tostring): length}) | add // {};
    # Step durations have one decimal, so a midpoint can have two.
    def median:
      sort | length as $n |
      ((.[(($n - 1) / 2 | floor)] + .[($n / 2 | floor)]) * 50 | round / 100);
    map(select(.pr)) as $prs |
    {
      issues: length,
      minutes_median: ([.[] | (.minutes // {}) | to_entries[]] | group_by(.key)
        | map({(.[0].key): (map(.value) | median)}) | add // {}),
      status: count(.status),
      verdict: count(.verdict),
      tier: count(.tier),
      prs: ($prs | length),
      pr_state: ($prs | count(.pr_state)),
      review_runs: ($prs | count([.review // "" | capture("after (?<n>[0-9]+) runs") | .n] | first // "none")),
      review_result: ($prs | count(.review // "none" | sub(" after.*"; "") | sub(": [0-9]+ findings.*"; ": findings left"))),
      ci_first_pass: ($prs | map(select(.ci == "pass" and .ci_fixes == 0)) | length),
      ci_fixed_by_agent: ($prs | map(select(.ci == "pass" and .ci_fixes > 0)) | length),
      ci_failing: ($prs | map(select((.ci // "") | startswith("fail"))) | length),
      prs_with_changes_requested: ($prs | map(select((.changes_requested // 0) > 0)) | length),
      problems: (map(.problems // [] | .[]) | group_by(.) | map({(.[0]): length}) | add // {})
    }'
}

cmd=${1:?usage: intake.sh gate|launch|next|answer|report|stats ...}
shift
case $cmd in
  gate | launch | next | answer | report | stats | send | step | overlap | verify | ci | log) "$cmd" "$@" ;;
  *) echo "unknown command: $cmd"; exit 2 ;;
esac
