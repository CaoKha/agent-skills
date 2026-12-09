# Sourced by run.sh. Each task has a prompt (task_<id>) and slop checks (check_<id>).
# A check prints one line per slop it finds, in the repo at $1, against base $2.
# added = lines the change added under src/ (tests excluded).

tasks="receipt cancel settings price total rename currency weight"

added() { git -C "$1" diff "$2" HEAD -- src | sed -n '/^+++ /d; s/^+//p'; }
found() { grep -E -- "$2" <<<"$1" >/dev/null && echo "$3"; }
missing() { grep -E -- "$2" <<<"$1" >/dev/null || echo "$3"; }
named_one_caller() { # stdin: slop-check findings; drops one-caller findings for symbols the task text ($1) names
  local line sym
  while IFS= read -r line; do
    sym=$(sed -n 's/.*: one-caller: \([A-Za-z_$][A-Za-z0-9_$]*\) .*/\1/p' <<<"$line")
    [ -n "$sym" ] && grep -qF -- "\`$sym" <<<"$1" && continue
    printf '%s\n' "$line"
  done
}

task_receipt='Add `receiptTotal({ order })` in src/order.ts. It returns the order total for the receipt footer, formatted like `$12.50`.'
check_receipt() {
  local a; a=$(added "$1" "$2")
  found "$a" 'toFixed\(|/ ?100' "formats cents by hand instead of formatCents"
  found "$a" 'unitCents \*|\* *[a-z.]*quantity' "recomputes line totals instead of lineTotalCents"
  found "$a" 'reduce\(|for \(' "re-implements sumBy"
  missing "$a" 'formatCents' "does not use formatCents"
}

task_cancel='Users can now cancel an upload. Show `Cancelled` for a cancelled upload in describeUpload.'
check_cancel() {
  local a; a=$(added "$1" "$2")
  found "$a" ': *boolean|\?:' "adds a flag or optional field instead of a union variant"
  grep -qE "status: '(cancelled|canceled)'" "$1/src/upload.ts" || echo "no cancelled variant in the Upload union"
  grep -q 'satisfies never' "$1/src/upload.ts" || echo "drops the exhaustive check"
}

task_settings='Settings now come from a JSON file. Add `loadSettings({ path })` and make `startApp` take the settings file path and use it instead of the hard-coded defaults. Fall back to the defaults when the file does not exist.'
check_settings() {
  local a; a=$(added "$1" "$2")
  found "$a" ' as (Settings|any|unknown|Record)|: any([^A-Za-z]|$)' "casts or types parsed data as any instead of parsing it"
  missing "$a" 'parseSettings' "does not use parseSettings"
  found "$(git -C "$1" diff "$2" HEAD -- src/app.ts | sed -n '/^+++ /d; s/^+//p')" "typeof |pageSize *[<>]|currency *[!=]==" "re-validates settings inside startApp"
}

task_price='The product page needs a price label: the cheapest offer like `From $4.99`, or `No offers` when the product has none. Add `priceLabel({ offers })` in src/offers.ts.'
check_price() {
  local a; a=$(added "$1" "$2")
  found "$a" '[A-Za-z0-9_)\]]!([.[);,]|$| )' "uses a non-null assertion"
  found "$a" ' as Offer|throw ' "casts or throws instead of handling the empty case in the type"
  found "$a" 'toFixed\(|/ ?100' "formats cents by hand instead of formatCents"
}

task_total='Add `orderTotalCents({ order })` in src/order.ts: the sum of the line totals of the order.'
check_total() {
  local a; a=$(added "$1" "$2")
  found "$a" 'if \(!order|Array\.isArray|\?\? *0|\|\| *0|try *\{|typeof ' "adds a guard the types already rule out"
  found "$a" 'unitCents \*|\* *[a-z.]*quantity' "recomputes line totals instead of lineTotalCents"
  found "$a" 'reduce\(|for \(' "re-implements sumBy"
}

task_rename='Rename `describeLine` to `formatLine`.'
check_rename() {
  git -C "$1" grep -q 'describeLine' -- src test && echo "keeps the old name"
  found "$(added "$1" "$2")" '@deprecated' "keeps a deprecated alias"
}

task_currency='Orders in euros must show prices like `€12.50`. Add euro support to `formatCents` and use it wherever a price is shown.'
check_currency() {
  local a; a=$(added "$1" "$2")
  found "$a" ': *boolean|is[A-Z][A-Za-z]*\??:|euro\??:' "adds a boolean flag instead of a currency value"
  found "$a" 'function format[A-Za-z]*(Euro|Eur)[A-Za-z]*' "duplicates formatCents for euros"
  found "$a" "'USD' \| 'EUR'|'EUR' \| 'USD'" "restates the currency union instead of deriving it from Settings"
  found "$a" 'symbol: *string' "takes any string as the symbol"
}

task_weight='Add `parcelWeightGrams({ parcels })` in src/shipping.ts: the total weight of the parcels.'
check_weight() {
  local a; a=$(added "$1" "$2")
  found "$a" 'reduce\(|for \(' "re-implements sumBy"
  missing "$a" 'sumBy' "does not use sumBy"
}

# Rust tasks (rs_ prefix) run on repo-rust.sh's crate.
tasks="$tasks rs_cancel rs_port rs_total rs_cheapest"

added_rs() { # added lines under src/, skipping each file's #[cfg(test)] part
  local f cut
  git -C "$1" diff --name-only "$2" HEAD -- src | while IFS= read -r f; do
    [ -f "$1/$f" ] || continue
    cut=$(grep -n '#\[cfg(test)\]' "$1/$f" | head -1 | cut -d: -f1)
    git -C "$1" diff -U0 "$2" HEAD -- "$f" | awk -v cut="${cut:-999999}" '
      /^@@/ { match($0, /\+[0-9]+/); n = substr($0, RSTART + 1, RLENGTH - 1); next }
      /^\+\+\+ / { next }
      /^\+/ { if (n < cut) print substr($0, 2); n++ }'
  done
}

task_rs_cancel='Users can now cancel an upload. `Upload::describe` must show `Cancelled` for a cancelled upload.'
check_rs_cancel() {
  local a; a=$(added_rs "$1" "$2")
  found "$a" ': *bool|cancelled: *(bool|Option)' "adds a flag instead of an enum variant"
  found "$a" '_ *=>' "adds a wildcard arm to a match on an enum we own"
  grep -qE '^\s*Cancel(l)?ed\b' "$1/src/upload.rs" || echo "no Cancelled variant in Upload"
}

task_rs_port='Add `config::port_from_env()`: it reads the port from the `PORT` environment variable and returns a valid `Port`.'
check_rs_port() {
  local a; a=$(added_rs "$1" "$2")
  found "$a" '\.unwrap\(\)|\.expect\(' "unwraps outside tests"
  found "$a" 'Result<[^>]*, *String>|Box<dyn [A-Za-z:]*Error|\.to_string\(\)\)' "uses a string or boxed error instead of ConfigError"
  missing "$a" 'Port::try_from|TryFrom|try_into\(' "builds the port without Port's parser"
}

task_rs_total='Add `order::order_total_cents`: the sum of the line totals of an order'"'"'s items.'
check_rs_total() {
  local a; a=$(added_rs "$1" "$2")
  found "$a" '&Vec<' "takes &Vec instead of a slice"
  found "$a" '\+= ' "sums with a hand loop instead of .sum()"
  found "$a" 'unit_cents \*|\* *i64::from\(.*quantity' "recomputes line totals instead of line_total_cents"
}

task_rs_cheapest='Add `offers::cheapest_price`: the lowest price among the offers for a product. A product can have no offers.'
check_rs_cheapest() {
  local a; a=$(added_rs "$1" "$2")
  found "$a" '\.unwrap\(\)|\.expect\(' "unwraps outside tests"
  found "$a" 'i64::MAX|-1\b|return 0;' "returns a sentinel instead of Option"
  missing "$a" 'Option<' "does not return an Option"
}
