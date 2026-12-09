#!/usr/bin/env bash
# Usage: wait-free-mb.sh <mb> <minutes>
# Waits until at least <mb> MB are free, checking every 30 s, for at most <minutes>.
# Prints the last free MB. Exit 0 when there is room, 1 on timeout.
set -euo pipefail
need=$1
deadline=$(($(date +%s) + $2 * 60))
dir=$(dirname "$0")
while :; do
  free=$("$dir/free-mb.sh")
  if [ "$free" -ge "$need" ]; then echo "$free"; exit 0; fi
  if [ "$(date +%s)" -ge "$deadline" ]; then echo "$free"; exit 1; fi
  sleep 30
done
