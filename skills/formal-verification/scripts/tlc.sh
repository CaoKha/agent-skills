#!/usr/bin/env bash
# Usage: tlc.sh [TLC options] Spec.tla
# Overrides: TLA2TOOLS_JAR, TLC_MEM_MB, TLC_WORKERS.
# Without TLA2TOOLS_JAR, uses ~/.local/share/tlaplus/tla2tools.jar if present, else nix.
set -euo pipefail

default_jar=${XDG_DATA_HOME:-$HOME/.local/share}/tlaplus/tla2tools.jar
command -v java >/dev/null || { echo 'tlc: java is required' >&2; exit 2; }
if [[ ${TLA2TOOLS_JAR+x} ]]; then
  jar=$TLA2TOOLS_JAR
elif [[ -f $default_jar ]]; then
  jar=$default_jar
elif command -v nix >/dev/null; then
  store_path=$(nix build --no-link --print-out-paths nixpkgs#tlaplus) || exit 2
  jar=$store_path/share/java/tla2tools.jar
else
  echo "tlc: put tla2tools.jar from github.com/tlaplus/tlaplus/releases at $default_jar, or set TLA2TOOLS_JAR" >&2
  exit 2
fi
[[ -f $jar && -r $jar ]] || { echo "tlc: cannot read jar: $jar" >&2; exit 2; }

if [[ -n ${TLC_MEM_MB:-} ]]; then
  budget=$TLC_MEM_MB
else
  if [[ $(uname) == Darwin ]]; then
    budget=$(vm_stat | awk '/page size/{p=$8} /Pages (free|inactive|speculative|purgeable)/{s+=$NF} END{print int(s*p/2097152)}')
  else
    budget=$(awk '/^MemAvailable:/{print int($2/2048)}' /proc/meminfo)
  fi
fi
if [[ ! $budget =~ ^[1-9][0-9]*$ ]] || (( budget < 256 )); then
  echo "tlc: budget $budget MB is under 256: free memory or set TLC_MEM_MB" >&2
  exit 2
fi
heap=$((budget / 2))
if [[ " $* " == *" -workers "* ]]; then
  workers=caller
else
  cpus=$(nproc 2>/dev/null || sysctl -n hw.ncpu)
  workers=${TLC_WORKERS:-$((cpus < 4 ? cpus : 4))}
  set -- -workers "$workers" "$@"
fi

metadir=$(mktemp -d)
trap 'rm -rf -- "$metadir"' EXIT
java_cmd=(java "-Xmx${heap}m" "-XX:MaxDirectMemorySize=$((budget / 4))m" -XX:+UseParallelGC
  -cp "$jar" tlc2.TLC "$@" -metadir "$metadir")
scope=(systemd-run --user --scope -q -p "MemoryMax=${budget}M" -p MemorySwapMax=0)
echo "tlc: budget $budget MB, heap $heap MB, workers $workers" >&2
if "${scope[@]}" true >/dev/null 2>&1; then
  "${scope[@]}" "${java_cmd[@]}"
else
  echo 'tlc: no systemd user scope, so only JVM limits apply' >&2
  "${java_cmd[@]}"
fi
