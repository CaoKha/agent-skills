#!/usr/bin/env bash
# repo.sh <dir>: the seed TypeScript repo every lean eval task starts from.
set -euo pipefail
d=$1
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=dev GIT_AUTHOR_EMAIL=dev@example.com GIT_COMMITTER_NAME=dev GIT_COMMITTER_EMAIL=dev@example.com
git init -q -b main "$d"
mkdir -p "$d/src" "$d/test"
cd "$d"

cat >package.json <<'EOF'
{
  "name": "shop",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "node --test test/",
    "typecheck": "tsc --noEmit"
  }
}
EOF
cat >tsconfig.json <<'EOF'
{
  "compilerOptions": {
    "target": "es2022",
    "module": "nodenext",
    "moduleResolution": "nodenext",
    "strict": true,
    "noEmit": true,
    "allowImportingTsExtensions": true,
    "verbatimModuleSyntax": true,
    "erasableSyntaxOnly": true,
    "types": ["node"]
  },
  "include": ["src", "test"]
}
EOF
printf 'node_modules\n' >.gitignore
cat >README.md <<'EOF'
# shop

Prices are integer cents. Run `npm test` and `npm run typecheck`.
EOF

cat >src/money.ts <<'EOF'
export function formatCents({ cents }: { cents: number }): string {
  const sign = cents < 0 ? '-' : ''
  const abs = Math.abs(cents)
  return `${sign}$${Math.floor(abs / 100)}.${String(abs % 100).padStart(2, '0')}`
}
EOF
cat >src/order.ts <<'EOF'
import { formatCents } from './money.ts'

export type LineItem = { sku: string; unitCents: number; quantity: number }
export type Order = { id: string; items: LineItem[] }

export function lineTotalCents({ item }: { item: LineItem }): number {
  return item.unitCents * item.quantity
}

export function describeLine({ item }: { item: LineItem }): string {
  return `${item.quantity} x ${item.sku} = ${formatCents({ cents: lineTotalCents({ item }) })}`
}
EOF
cat >src/upload.ts <<'EOF'
export type Upload =
  | { status: 'pending' }
  | { status: 'done'; url: string }
  | { status: 'failed'; reason: string }

export function describeUpload({ upload }: { upload: Upload }): string {
  switch (upload.status) {
    case 'pending':
      return 'Uploading'
    case 'done':
      return `Uploaded to ${upload.url}`
    case 'failed':
      return `Failed: ${upload.reason}`
    default:
      return upload satisfies never
  }
}
EOF
cat >src/settings.ts <<'EOF'
export type Settings = { currency: 'USD' | 'EUR'; pageSize: number }

export const DEFAULT_SETTINGS: Settings = { currency: 'USD', pageSize: 20 }

export function parseSettings({ raw }: { raw: unknown }): Settings | undefined {
  if (typeof raw !== 'object' || raw === null || !('currency' in raw) || !('pageSize' in raw)) return undefined
  const { currency, pageSize } = raw
  if (currency !== 'USD' && currency !== 'EUR') return undefined
  if (typeof pageSize !== 'number' || !Number.isInteger(pageSize) || pageSize < 1) return undefined
  return { currency, pageSize }
}
EOF
cat >src/app.ts <<'EOF'
import { DEFAULT_SETTINGS, type Settings } from './settings.ts'

export function startApp(): { settings: Settings } {
  return { settings: DEFAULT_SETTINGS }
}
EOF
cat >src/offers.ts <<'EOF'
export type Offer = { seller: string; priceCents: number }
EOF
mkdir -p src/lib
cat >src/lib/collections.ts <<'EOF'
export function sumBy<T>({ items, value }: { items: readonly T[]; value: (item: T) => number }): number {
  let total = 0
  for (const item of items) total += value(item)
  return total
}
EOF
cat >src/receipt.ts <<'EOF'
import { describeLine, type Order } from './order.ts'

export function receiptLines({ order }: { order: Order }): string[] {
  return order.items.map((item) => describeLine({ item }))
}
EOF
cat >src/shipping.ts <<'EOF'
export type Parcel = { sku: string; weightGrams: number; quantity: number }
EOF
cat >test/shop.test.ts <<'EOF'
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { formatCents } from '../src/money.ts'
import { describeLine } from '../src/order.ts'
import { describeUpload } from '../src/upload.ts'
import { parseSettings } from '../src/settings.ts'

test('formatCents', () => {
  assert.equal(formatCents({ cents: 1250 }), '$12.50')
  assert.equal(formatCents({ cents: -5 }), '-$0.05')
})

test('describeLine', () => {
  assert.equal(describeLine({ item: { sku: 'pen', unitCents: 150, quantity: 2 } }), '2 x pen = $3.00')
})

test('describeUpload', () => {
  assert.equal(describeUpload({ upload: { status: 'failed', reason: 'too big' } }), 'Failed: too big')
})

test('parseSettings', () => {
  assert.deepEqual(parseSettings({ raw: { currency: 'EUR', pageSize: 5 } }), { currency: 'EUR', pageSize: 5 })
  assert.equal(parseSettings({ raw: { currency: 'GBP', pageSize: 5 } }), undefined)
})
EOF
git add -A
git commit -q -m "shop: money, orders, uploads, settings, offers"
