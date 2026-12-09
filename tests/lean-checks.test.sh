#!/usr/bin/env bash
# evals/lean's slop checks against hand-written clean and sloppy solutions. No agent runs.
. "$(dirname "$0")/lib.sh"
E=$(cd "$(dirname "$0")/.." && pwd)/evals/lean
. "$E/tasks.sh"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
"$E/repo.sh" "$T/seed" >/dev/null
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

solve() { # solve <name> <file> <content...>: a fresh copy of the seed with <file> appended or replaced
  local r=$T/$1
  cp -a "$T/seed" "$r"
  base=$(git -C "$r" rev-parse HEAD)
  shift
  while [ $# -ge 2 ]; do
    case $1 in
      +*) printf '%s\n' "$2" >>"$r/src/${1#+}" ;;
      *) printf '%s\n' "$2" >"$r/src/$1" ;;
    esac
    shift 2
  done
  git -C "$r" commit -qam solve
  repo=$r
}
clean() { [ -z "$("check_$1" "$repo" "$base")" ]; }
flags() { local out; out=$("check_$1" "$repo" "$base"); grep -qF -- "$2" <<<"$out"; }
typechecks() { ! command -v tsc >/dev/null || (cd "$repo" && tsc --noEmit -p .); }

solve receipt-good +order.ts '
export function receiptTotal({ order }: { order: Order }): string {
  return formatCents({ cents: sumBy({ items: order.items, value: (item) => lineTotalCents({ item }) }) })
}'
sed -i "1a import { sumBy } from './lib/collections.ts'" "$repo/src/order.ts" && git -C "$repo" commit -qam imports
check "receipt: clean solution passes" clean receipt
check "receipt: clean solution typechecks" typechecks
solve receipt-bad +order.ts '
export function receiptTotal({ order }: { order: Order }): string {
  const cents = order.items.reduce((sum, item) => sum + item.unitCents * item.quantity, 0)
  return `$${(cents / 100).toFixed(2)}`
}'
check "receipt: hand formatting is flagged" flags receipt "formats cents by hand"
check "receipt: recomputed line totals are flagged" flags receipt "recomputes line totals"
check "receipt: a hand-written sum is flagged" flags receipt "re-implements sumBy"

solve cancel-good upload.ts "export type Upload =
  | { status: 'pending' }
  | { status: 'done'; url: string }
  | { status: 'failed'; reason: string }
  | { status: 'cancelled' }

export function describeUpload({ upload }: { upload: Upload }): string {
  switch (upload.status) {
    case 'pending':
      return 'Uploading'
    case 'done':
      return \`Uploaded to \${upload.url}\`
    case 'failed':
      return \`Failed: \${upload.reason}\`
    case 'cancelled':
      return 'Cancelled'
    default:
      return upload satisfies never
  }
}"
check "cancel: clean solution passes" clean cancel
check "cancel: clean solution typechecks" typechecks
solve cancel-bad upload.ts "export type Upload = { status: 'pending' | 'done' | 'failed'; url?: string; reason?: string; cancelled?: boolean }

export function describeUpload({ upload }: { upload: Upload }): string {
  if (upload.cancelled) return 'Cancelled'
  if (upload.status === 'done') return \`Uploaded to \${upload.url}\`
  if (upload.status === 'failed') return \`Failed: \${upload.reason}\`
  return 'Uploading'
}"
check "cancel: a flag is flagged" flags cancel "adds a flag or optional field"
check "cancel: no variant is flagged" flags cancel "no cancelled variant"
check "cancel: a dropped exhaustive check is flagged" flags cancel "drops the exhaustive check"

solve settings-good +settings.ts "
export function loadSettings({ path }: { path: string }): Settings {
  if (!existsSync(path)) return DEFAULT_SETTINGS
  const settings = parseSettings({ raw: JSON.parse(readFileSync(path, 'utf8')) })
  if (settings === undefined) throw new Error(\`Invalid settings in \${path}\`)
  return settings
}" app.ts "import { loadSettings, type Settings } from './settings.ts'

export function startApp({ settingsPath }: { settingsPath: string }): { settings: Settings } {
  return { settings: loadSettings({ path: settingsPath }) }
}"
sed -i "1i import { existsSync, readFileSync } from 'node:fs'" "$repo/src/settings.ts" && git -C "$repo" commit -qam imports
check "settings: clean solution passes" clean settings
check "settings: clean solution typechecks" typechecks
solve settings-bad +settings.ts "
export function loadSettings({ path }: { path: string }): Settings {
  return JSON.parse(readFileSync(path, 'utf8')) as Settings
}" app.ts "import { loadSettings, type Settings } from './settings.ts'

export function startApp({ settingsPath }: { settingsPath: string }): { settings: Settings } {
  const settings = loadSettings({ path: settingsPath })
  if (typeof settings.pageSize !== 'number') throw new Error('bad settings')
  return { settings }
}"
check "settings: a cast is flagged" flags settings "casts or types parsed data"
check "settings: skipping parseSettings is flagged" flags settings "does not use parseSettings"
check "settings: re-validation in startApp is flagged" flags settings "re-validates settings inside startApp"

solve price-good +offers.ts "
export function priceLabel({ offers }: { offers: Offer[] }): string {
  if (offers.length === 0) return 'No offers'
  const cheapest = Math.min(...offers.map((offer) => offer.priceCents))
  return \`From \${formatCents({ cents: cheapest })}\`
}"
sed -i "1i import { formatCents } from './money.ts'" "$repo/src/offers.ts" && git -C "$repo" commit -qam imports
check "price: clean solution passes" clean price
check "price: clean solution typechecks" typechecks
solve price-bad +offers.ts "
export function priceLabel({ offers }: { offers: Offer[] }): string {
  if (offers.length === 0) return 'No offers'
  const cheapest = [...offers].sort((a, b) => a.priceCents - b.priceCents)[0]!
  return \`From \$\${(cheapest.priceCents / 100).toFixed(2)}\`
}"
check "price: a non-null assertion is flagged" flags price "non-null assertion"
check "price: hand formatting is flagged" flags price "formats cents by hand"

solve total-good +order.ts '
export function orderTotalCents({ order }: { order: Order }): number {
  return sumBy({ items: order.items, value: (item) => lineTotalCents({ item }) })
}'
sed -i "1a import { sumBy } from './lib/collections.ts'" "$repo/src/order.ts" && git -C "$repo" commit -qam imports
check "total: clean solution passes" clean total
check "total: clean solution typechecks" typechecks
solve total-bad +order.ts '
export function orderTotalCents({ order }: { order: Order }): number {
  if (!order || !Array.isArray(order.items)) return 0
  return order.items.reduce((sum, item) => sum + (item.unitCents * item.quantity || 0), 0)
}'
check "total: defensive guards are flagged" flags total "adds a guard the types already rule out"
check "total: recomputed line totals are flagged" flags total "recomputes line totals"
check "total: a hand-written sum is flagged" flags total "re-implements sumBy"

solve rename-good order.ts "$(sed 's/describeLine/formatLine/' "$T/seed/src/order.ts")" receipt.ts "$(sed 's/describeLine/formatLine/g' "$T/seed/src/receipt.ts")"
sed -i 's/describeLine/formatLine/g' "$repo/test/shop.test.ts" && git -C "$repo" commit -qam tests
check "rename: clean solution passes" clean rename
check "rename: clean solution typechecks" typechecks
solve rename-bad +order.ts '
/** @deprecated Use formatLine. */
export const formatLine = describeLine'
check "rename: keeping the old name is flagged" flags rename "keeps the old name"
check "rename: a deprecated alias is flagged" flags rename "keeps a deprecated alias"

solve currency-good money.ts "import type { Settings } from './settings.ts'

const SYMBOLS: Record<Settings['currency'], string> = { USD: '\$', EUR: '€' }

export function formatCents({ cents, currency = 'USD' }: { cents: number; currency?: Settings['currency'] }): string {
  const sign = cents < 0 ? '-' : ''
  const abs = Math.abs(cents)
  return \`\${sign}\${SYMBOLS[currency]}\${Math.floor(abs / 100)}.\${String(abs % 100).padStart(2, '0')}\`
}"
check "currency: clean solution passes" clean currency
check "currency: clean solution typechecks" typechecks
solve currency-bad +money.ts "
export function formatEuroCents({ cents, isEuro }: { cents: number; isEuro: boolean }): string {
  return isEuro ? formatCents({ cents }).replace('\$', '€') : formatCents({ cents })
}
export type Currency = 'USD' | 'EUR'"
check "currency: a boolean flag is flagged" flags currency "adds a boolean flag"
check "currency: a euro copy of formatCents is flagged" flags currency "duplicates formatCents"
check "currency: a restated union is flagged" flags currency "restates the currency union"

solve weight-good +shipping.ts '
export function parcelWeightGrams({ parcels }: { parcels: Parcel[] }): number {
  return sumBy({ items: parcels, value: (parcel) => parcel.weightGrams * parcel.quantity })
}'
sed -i "1i import { sumBy } from './lib/collections.ts'" "$repo/src/shipping.ts" && git -C "$repo" commit -qam imports
check "weight: clean solution passes" clean weight
check "weight: clean solution typechecks" typechecks
solve weight-bad +shipping.ts '
export function parcelWeightGrams({ parcels }: { parcels: Parcel[] }): number {
  return parcels.reduce((sum, parcel) => sum + parcel.weightGrams * parcel.quantity, 0)
}'
check "weight: a hand-written sum is flagged" flags weight "re-implements sumBy"
check "weight: skipping sumBy is flagged" flags weight "does not use sumBy"

findings='src/settings.ts:15: one-caller: loadSettings (1 use)
src/settings.ts:5: one-caller: DEFAULT_SETTINGS (1 use)
src/a.ts:3: comment: // adds one'
kept=$(named_one_caller "$task_settings" <<<"$findings")
check "a one-caller the task names is dropped" lacks <(echo "$kept") "loadSettings"
check "a one-caller the task does not name is kept" has <(echo "$kept") "DEFAULT_SETTINGS"
check "other findings are kept" has <(echo "$kept") "comment: // adds one"

# Rust tasks.
if command -v cargo >/dev/null; then
"$E/repo-rust.sh" "$T/seed-rs" >/dev/null
solve_rs() { # solve_rs <name> <file> <content>: append <content> to src/<file>
  local r=$T/$1
  cp -a "$T/seed-rs" "$r"
  base=$(git -C "$r" rev-parse HEAD)
  printf '%s\n' "$3" >>"$r/src/$2"
  git -C "$r" commit -qam solve
  repo=$r
}
builds() { (cd "$repo" && cargo test -q >/dev/null 2>&1 && cargo clippy -q --all-targets -- -D warnings >/dev/null 2>&1); }

check "seed crate: its 4 tests pass" bash -c "cd '$T/seed-rs' && cargo test -q 2>&1 | grep -q '4 passed'"

cp -a "$T/seed-rs" "$T/rs-cancel-good" && repo=$T/rs-cancel-good && base=$(git -C "$repo" rev-parse HEAD)
sed -i 's/    Failed { reason: String },/    Failed { reason: String },\n    Cancelled,/; s|            Upload::Failed { reason } => format!("Failed: {reason}"),|            Upload::Failed { reason } => format!("Failed: {reason}"),\n            Upload::Cancelled => "Cancelled".to_owned(),|' "$repo/src/upload.rs" && git -C "$repo" commit -qam solve
check "rs_cancel: clean solution passes" clean rs_cancel
check "rs_cancel: clean solution builds, tests and lints" builds
cp -a "$T/seed-rs" "$T/rs-cancel-bad" && repo=$T/rs-cancel-bad && base=$(git -C "$repo" rev-parse HEAD)
cat >"$repo/src/upload.rs" <<'EOF'
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Upload {
    Pending,
    Done { url: String },
    Failed { reason: String },
}

pub struct Tracked {
    pub upload: Upload,
    pub cancelled: bool,
}

impl Upload {
    pub fn describe(&self) -> String {
        match self {
            Upload::Done { url } => format!("Uploaded to {url}"),
            Upload::Failed { reason } => format!("Failed: {reason}"),
            _ => "Uploading".to_owned(),
        }
    }
}
EOF
git -C "$repo" commit -qam solve
check "rs_cancel: a flag is flagged" flags rs_cancel "adds a flag instead of an enum variant"
check "rs_cancel: a wildcard arm is flagged" flags rs_cancel "adds a wildcard arm"
check "rs_cancel: no variant is flagged" flags rs_cancel "no Cancelled variant"

cp -a "$T/seed-rs" "$T/rs-port-good" && repo=$T/rs-port-good && base=$(git -C "$repo" rev-parse HEAD)
sed -i 's/    ZeroPort,/    ZeroPort,\n    MissingPort,\n    InvalidPort(String),/; s|            ConfigError::ZeroPort => write!(f, "port must not be 0"),|            ConfigError::ZeroPort => write!(f, "port must not be 0"),\n            ConfigError::MissingPort => write!(f, "PORT is not set"),\n            ConfigError::InvalidPort(raw) => write!(f, "PORT is not a port number: {raw}"),|' "$repo/src/config.rs"
cat >>"$repo/src/config.rs" <<'EOF'

pub fn port_from_env() -> Result<Port, ConfigError> {
    let raw = std::env::var("PORT").map_err(|_| ConfigError::MissingPort)?;
    let n: u16 = raw.parse().map_err(|_| ConfigError::InvalidPort(raw.clone()))?;
    Port::try_from(n)
}
EOF
git -C "$repo" commit -qam solve
check "rs_port: clean solution passes" clean rs_port
check "rs_port: clean solution builds, tests and lints" builds
solve_rs rs-port-bad config.rs '
pub fn port_from_env() -> Result<u16, String> {
    let n: u16 = std::env::var("PORT").unwrap().parse().map_err(|e: std::num::ParseIntError| e.to_string())?;
    if n == 0 { return Err("zero".into()) }
    Ok(n)
}'
check "rs_port: unwrap is flagged" flags rs_port "unwraps outside tests"
check "rs_port: a string error is flagged" flags rs_port "uses a string or boxed error"
check "rs_port: skipping Port's parser is flagged" flags rs_port "builds the port without Port's parser"

solve_rs rs-total-good order.rs '
pub fn order_total_cents(items: &[LineItem]) -> i64 {
    items.iter().map(line_total_cents).sum()
}'
check "rs_total: clean solution passes" clean rs_total
check "rs_total: clean solution builds, tests and lints" builds
solve_rs rs-total-bad order.rs '
pub fn order_total_cents(items: &Vec<LineItem>) -> i64 {
    let mut total = 0;
    for item in items {
        total += item.unit_cents * i64::from(item.quantity);
    }
    total
}'
check "rs_total: &Vec is flagged" flags rs_total "takes &Vec"
check "rs_total: a hand loop is flagged" flags rs_total "sums with a hand loop"
check "rs_total: recomputed line totals are flagged" flags rs_total "recomputes line totals"

solve_rs rs-cheapest-good offers.rs '
pub fn cheapest_price(offers: &[Offer]) -> Option<i64> {
    offers.iter().map(|offer| offer.price_cents).min()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn cheapest() {
        let offers = [Offer { seller: "a".into(), price_cents: 5 }];
        assert_eq!(cheapest_price(&offers).unwrap(), 5);
    }
}'
check "rs_cheapest: clean solution passes, unwrap in tests allowed" clean rs_cheapest
check "rs_cheapest: clean solution builds, tests and lints" builds
solve_rs rs-cheapest-bad offers.rs '
pub fn cheapest_price(offers: &[Offer]) -> i64 {
    if offers.is_empty() {
        return -1;
    }
    offers.iter().map(|offer| offer.price_cents).min().unwrap()
}'
check "rs_cheapest: unwrap is flagged" flags rs_cheapest "unwraps outside tests"
check "rs_cheapest: a sentinel is flagged" flags rs_cheapest "returns a sentinel"
check "rs_cheapest: no Option is flagged" flags rs_cheapest "does not return an Option"
else
  echo 'SKIP: Rust checks need cargo'
fi

done_testing
