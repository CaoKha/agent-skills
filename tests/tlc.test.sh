#!/usr/bin/env bash
# Check the passing and broken claim models in a temporary directory.
. "$(dirname "$0")/lib.sh"
S=$(cd "$(dirname "$0")/.." && pwd)/skills/formal-verification
if ! command -v java >/dev/null || { [[ ! ${TLA2TOOLS_JAR+x} ]] && ! command -v nix >/dev/null; }; then
  echo 'SKIP: TLC needs java and either nix or TLA2TOOLS_JAR'
  exit 0
fi
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
cp "$S"/example/Claim* "$T" && cd "$T" || exit 1

run env TLC_MEM_MB=600 bash -c 'exec "$1" Claim.tla >tlc.stdout' _ "$S/scripts/tlc.sh"
check "Claim.cfg exits 0" equals "$rc" 0
check "budget override is on stderr" has <(echo "$out") "tlc: budget 600 MB, heap 300 MB, workers"

run "$S/scripts/tlc.sh" -config ClaimBroken.cfg Claim.tla
check "ClaimBroken.cfg exits 12" equals "$rc" 12
check "the violation names the promise" has <(echo "$out") "Invariant AtMostOneOwner is violated"
check "TLC leaves no states directory" test ! -e states

run env TLA2TOOLS_JAR=/nonexistent "$S/scripts/tlc.sh" Claim.tla
check "missing jar exits 2" equals "$rc" 2

done_testing
