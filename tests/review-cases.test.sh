#!/usr/bin/env bash
# evals/review's branches: each passes its own tests, the bugs reproduce, the clean branch is right.
. "$(dirname "$0")/lib.sh"
E=$(cd "$(dirname "$0")/.." && pwd)/evals
. "$E/review/cases.sh"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
"$E/lean/repo.sh" "$T/seed" >/dev/null
command -v node >/dev/null || { echo 'SKIP: review cases need node'; exit 0; }

branch() { cp -a "$T/seed" "$T/$1" && "make_$1" "$T/$1" >/dev/null; }
js() { (cd "$T/$1" && node --input-type=module -e "$2"); }
tests_pass() { (cd "$T/$1" && node --test test/ >/dev/null 2>&1); }

branch offbyone
check "offbyone: its own tests pass" tests_pass offbyone
run js offbyone "import { orderTotalCents } from './src/order.ts'
console.log(orderTotalCents({ order: { id: 'o', items: [{ sku: 'a', unitCents: 100, quantity: 1 }, { sku: 'b', unitCents: 50, quantity: 2 }] } }))"
check "offbyone: the last line is dropped (want 200)" equals "$out" 100

branch swallow
check "swallow: its own tests pass" tests_pass swallow
printf '{ not json' >"$T/bad.json"
run js swallow "import { loadSettings } from './src/settings.ts'
try { console.log(JSON.stringify(loadSettings({ path: '$T/bad.json' }))) } catch { console.log('threw') }"
check "swallow: bad JSON returns the defaults instead of an error" equals "$out" '{"currency":"USD","pageSize":20}'

branch clean
check "clean: its own tests pass" tests_pass clean
run js clean "import { receiptTotal } from './src/order.ts'
console.log(receiptTotal({ order: { id: 'o', items: [{ sku: 'a', unitCents: 100, quantity: 1 }, { sku: 'b', unitCents: 50, quantity: 2 }] } }))"
check "clean: receiptTotal is right" equals "$out" '$2.00'

done_testing
