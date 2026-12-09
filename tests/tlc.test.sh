#!/usr/bin/env bash
# Check the passing and broken claim models in a temporary directory.
. "$(dirname "$0")/lib.sh"
S=$(cd "$(dirname "$0")/.." && pwd)/skills/formal-verification
default_jar=${XDG_DATA_HOME:-$HOME/.local/share}/tlaplus/tla2tools.jar
if ! command -v java >/dev/null || { [[ ! ${TLA2TOOLS_JAR+x} ]] && [[ ! -f $default_jar ]] && ! command -v nix >/dev/null; }; then
  echo "SKIP: TLC needs java and one of TLA2TOOLS_JAR, $default_jar, or nix"
  exit 0
fi
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
cp "$S"/example/Claim* "$T" && cd "$T" || exit 1

run env TLC_MEM_MB=1200 bash -c 'exec "$1" Claim.tla >tlc.stdout' _ "$S/scripts/tlc.sh"
check "Claim.cfg exits 0" equals "$rc" 0
check "budget override is on stderr" has <(echo "$out") "tlc: budget 1200 MB, heap 600 MB, workers"

run "$S/scripts/tlc.sh" -config ClaimBroken.cfg Claim.tla
check "ClaimBroken.cfg exits 12" equals "$rc" 12
check "the violation names the promise" has <(echo "$out") "Invariant AtMostOneOwner is violated"
check "TLC leaves no states directory" test ! -e states

run env TLA2TOOLS_JAR=/nonexistent "$S/scripts/tlc.sh" Claim.tla
check "missing jar exits 2" equals "$rc" 2

mkdir -p "$T/data/tlaplus"
run env -u TLA2TOOLS_JAR XDG_DATA_HOME="$T/data" PATH="$(dirname "$(command -v java)"):/usr/bin:/bin" "$S/scripts/tlc.sh" Claim.tla
check "no jar anywhere exits 2" equals "$rc" 2
check "and names the default path" has <(echo "$out") "at $T/data/tlaplus/tla2tools.jar"
if [[ -f $default_jar ]]; then
  ln -s "$default_jar" "$T/data/tlaplus/"
  run env -u TLA2TOOLS_JAR XDG_DATA_HOME="$T/data" TLC_MEM_MB=1200 "$S/scripts/tlc.sh" Claim.tla
  check "without TLA2TOOLS_JAR the default jar is used" equals "$rc" 0
fi

done_testing
