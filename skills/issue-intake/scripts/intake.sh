#!/usr/bin/env bash
# Mechanical parts of issue-intake: gate, launch, send, step.
#   intake.sh gate <parallel> <deadline-epoch>
#   intake.sh launch [--reuse] <repo-dir> <base> <branch> <worktree> <name> <dedup-label> <prompt-file> -- <agent> [args...]
#   intake.sh send <name> <worktree> <k> <message-file>
#   intake.sh step <name> <worktree> <k> [max-seconds]
#   intake.sh overlap <repo-dir> <worktree>
# Exit codes: 0 ok, 1 failed (report, next issue), 2 stop the batch, 3 call again,
# 4 stuck, 5 blocked, 6 idle with no marker, 7 exited.
set -euo pipefail

hc=herdr-core
state_dir=.issue-intake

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
  local repo_dir=$1 base=$2 branch=$3 wt=$4 name=$5 label=$6 prompt=$7
  shift 7
  [ "${1:-}" = -- ] && shift
  [ $# -ge 1 ] || { echo "usage: launch ... -- <agent> [args...]"; exit 2; }

  local space=
  if [ -n "$reuse" ]; then
    local a
    for a in $($hc ls --json | jq -r --arg c "$wt" '.terminals[] | select(.cwd == $c) | .address'); do
      space=$($hc get "$a" | jq -r '.labels["herdr.space"] // empty') && [ -n "$space" ] && break
    done
  else
    git -C "$repo_dir" fetch origin "$base" -q || { echo "failed: git fetch origin $base"; exit 1; }
    git -C "$repo_dir" worktree add -q -b "$branch" "$wt" "origin/$base" || { echo "failed: worktree add $wt"; exit 1; }
  fi
  space=${space:-sp$(hex)}

  mkdir -p "$wt/$state_dir"
  echo '*' >"$wt/$state_dir/.gitignore"
  date +%s >"$wt/$state_dir/sent-2"

  local shell; shell=$(login_shell)
  $hc run --bg --no-parent --outlive-parent --keep --name "$name" --cwd "$wt" \
    --label "herdr.space=$space" --label "herdr.tab=tb$(hex)" --label "$label" \
    -- "$shell" -lic 'exec "$@"' issue-intake "$@" "$(cat "$prompt")" >/dev/null ||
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
  local name=$1 wt=$2 k=$3 file=$4
  date +%s >"$wt/$state_dir/sent-$k"
  $hc send "$name" "$(cat "$file")" >/dev/null
  echo "sent: step $k to $name"
}

step() {
  local name=$1 wt=$2 k=$3 max=${4:-540} dir=$2/$state_dir
  local until=$((SECONDS + max)) sent j
  sent=$(cat "$dir/sent-$k" 2>/dev/null || date +%s)
  while :; do
    j=$($hc get "$name" 2>/dev/null) || { echo "exited: herdr-core get $name failed"; exit 7; }
    is_busy <<<"$j" || break
    [ $(($(date +%s) - sent)) -ge 2700 ] && { echo "stuck: step $k past 45 min"; screen "$name"; exit 4; }
    [ $SECONDS -ge $until ] && { echo "working: call again"; exit 3; }
    $hc wait "$name" --timeout 60 >/dev/null 2>&1 || true
  done
  [ -s "$dir/step-$k" ] && { echo "marker: $(head -1 "$dir/step-$k")"; exit 0; }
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
  [ -n "$me" ] || { echo "none: no files line in $wt/$state_dir/verdict.md"; exit 0; }
  git -C "$repo_dir" worktree list --porcelain | sed -n 's/^worktree //p' | while read -r other; do
    [ "$other" = "$wt" ] && continue
    [ -f "$other/$state_dir/verdict.md" ] || continue
    grep -q '^verdict: fix' "$other/$state_dir/verdict.md" || [ -e "$other/$state_dir/sent-3" ] || continue
    [ -e "$other/$state_dir/sent-3" ] || [ "$other/$state_dir/step-2" -ot "$wt/$state_dir/step-2" ] || continue
    shared=$(comm -12 <(echo "$me") <(verdict_files "$other") | paste -sd, -)
    [ -n "$shared" ] || continue
    branch=$(git -C "$other" branch --show-current)
    state=fixing
    if [ -s "$other/$state_dir/step-5" ]; then
      url=$(head -1 "$other/$state_dir/step-5")
      case $(gh pr view "$url" --json state -q .state 2>/dev/null) in
        MERGED) state="merged $url" ;;
        CLOSED) continue ;;
        *) state="pr $url" ;;
      esac
    fi
    printf '%s\t%s\t%s\t%s\n' "$state" "$branch" "$other" "$shared"
  done
}

cmd=${1:?usage: intake.sh gate|launch|send|step|overlap ...}
shift
case $cmd in
  gate | launch | send | step | overlap) "$cmd" "$@" ;;
  *) echo "unknown command: $cmd"; exit 2 ;;
esac
