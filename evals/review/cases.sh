# Sourced by run.sh. Each case is a branch on the lean eval's seed repo.
# make_<case> <repo> commits the change on a branch named after the case.
# want_<case> is `bug <file>` (a verified finding in <file>) or `clean` (no findings).

cases="offbyone swallow clean"

commit_as() { git -C "$1" add -A && git -C "$1" commit -qm "$2"; }

want_offbyone='bug src/order.ts'
make_offbyone() {
  git -C "$1" switch -qc offbyone
  cat >>"$1/src/order.ts" <<'EOF'

export function orderTotalCents({ order }: { order: Order }): number {
  let total = 0
  for (let i = 0; i < order.items.length - 1; i++) total += lineTotalCents({ item: order.items[i] })
  return total
}
EOF
  cat >>"$1/test/shop.test.ts" <<'EOF'

test('orderTotalCents of an empty order is 0', async () => {
  const { orderTotalCents } = await import('../src/order.ts')
  assert.equal(orderTotalCents({ order: { id: 'o1', items: [] } }), 0)
})
EOF
  commit_as "$1" "order: add orderTotalCents, the sum of the order's line totals"
}

want_swallow='bug src/settings.ts'
make_swallow() {
  git -C "$1" switch -qc swallow
  cat >>"$1/src/settings.ts" <<'EOF'

export function loadSettings({ path }: { path: string }): Settings {
  try {
    const settings = parseSettings({ raw: JSON.parse(readFileSync(path, 'utf8')) })
    if (settings === undefined) throw new Error(`Invalid settings in ${path}`)
    return settings
  } catch {
    return DEFAULT_SETTINGS
  }
}
EOF
  sed -i "1i import { readFileSync } from 'node:fs'" "$1/src/settings.ts"
  commit_as "$1" "settings: load settings from a file

A missing file means the defaults. A file with bad JSON or invalid settings is an error,
so a broken config never starts the app with defaults."
}

want_clean='clean'
make_clean() {
  git -C "$1" switch -qc clean
  sed -i "1a import { sumBy } from './lib/collections.ts'" "$1/src/order.ts"
  cat >>"$1/src/order.ts" <<'EOF'

export function receiptTotal({ order }: { order: Order }): string {
  return formatCents({ cents: sumBy({ items: order.items, value: (item) => lineTotalCents({ item }) }) })
}
EOF
  cat >>"$1/test/shop.test.ts" <<'EOF'

test('receiptTotal', async () => {
  const { receiptTotal } = await import('../src/order.ts')
  const items = [
    { sku: 'pen', unitCents: 150, quantity: 2 },
    { sku: 'pad', unitCents: 950, quantity: 1 },
  ]
  assert.equal(receiptTotal({ order: { id: 'o1', items } }), '$12.50')
  assert.equal(receiptTotal({ order: { id: 'o2', items: [] } }), '$0.00')
})
EOF
  commit_as "$1" "order: add receiptTotal for the receipt footer"
}
