#!/usr/bin/env bash
# Prints the memory available to new processes, in MB.
set -euo pipefail
if [ "$(uname)" = Darwin ]; then
  vm_stat | awk '/page size/{p=$8} /Pages (free|inactive|speculative|purgeable)/{gsub(/\./,"",$NF); s+=$NF} END{print int(s*p/1048576)}'
else
  awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo
fi
