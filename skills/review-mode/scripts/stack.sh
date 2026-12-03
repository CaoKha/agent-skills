#!/usr/bin/env bash
# Usage: stack.sh <top-pr>
# Walks open PR bases down to the default branch, fetches each head, and prints
# the stack bottom-up as TSV: number, parent ref, parent sha, head sha, title.
set -euo pipefail

pr=${1:?usage: stack.sh <top-pr>}
default=$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name)
out=""

while [ -n "$pr" ]; do
  row=$(gh pr view "$pr" --json number,baseRefName,headRefOid,title \
    -q '[.number, .baseRefName, .headRefOid, .title] | @tsv')
  IFS=$'\t' read -r num base head title <<<"$row"
  git fetch -q origin "pull/$num/head"
  out="$num"$'\t'"$base"$'\t'"$head"$'\t'"$title"$'\n'"$out"
  [ "$base" = "$default" ] && break
  pr=$(gh pr list --head "$base" --state open --json number -q '.[0].number // empty')
done

git fetch -q origin "$default"
# Fill each row's parent sha: the PR below's head, or the default branch tip.
parent=$(git rev-parse "origin/$default")
printf '%s' "$out" | while IFS=$'\t' read -r num base head title; do
  printf '%s\t%s\t%s\t%s\t%s\n' "$num" "$base" "$parent" "$head" "$title"
  parent=$head
done
