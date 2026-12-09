#!/usr/bin/env bash
# Runs every tests/*.test.sh. Run it after changing a script under skills/.
cd "$(dirname "$0")" || exit 1
status=0
for t in ./*.test.sh; do bash "$t" || status=1; done
exit $status
