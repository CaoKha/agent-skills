#!/usr/bin/env bash
# Usage: adversary-tree.sh <dest> [ref]
# Detached worktree at <ref> (default HEAD). With no ref, the current tree's
# uncommitted and untracked changes are copied in too.
set -euo pipefail

dest=${1:?usage: adversary-tree.sh <dest> [ref]}
ref=${2:-}
root=$(git rev-parse --show-toplevel)

git -C "$root" worktree add --detach --quiet "$dest" "${ref:-HEAD}"
[ -n "$ref" ] && { echo "$dest"; exit 0; }

git -C "$root" diff --binary HEAD | git -C "$dest" apply --allow-empty
git -C "$root" ls-files -o --exclude-standard -z |
  (cd "$root" && rsync -a --from0 --files-from=- ./ "$dest"/)
echo "$dest"
