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
