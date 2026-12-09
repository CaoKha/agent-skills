---
name: typescript-best-practices
description: 'Rules for writing and reviewing TypeScript and React: parse at the boundary, unions over flags, branded ids, module boundaries, components and hooks only when reused, design tokens over ad-hoc styles, one source of truth for state and server data (TanStack Query and Router), and empty states. Use when writing, changing or reviewing .ts, .tsx, .mts or .cts files. lean-mode loads it for TypeScript changes.'
---

# TypeScript best practices

Apply the sections the change touches.

## Types

Sources: [Parse, don't validate](https://lexi-lambda.github.io/blog/2019/11/05/parse-don-t-validate/), [Discriminated unions](https://www.typescriptlang.org/docs/handbook/2/narrowing.html#discriminated-unions), [`satisfies`](https://www.typescriptlang.org/docs/handbook/release-notes/typescript-4-9.html#the-satisfies-operator), [Zod](https://zod.dev/), [Effective TypeScript](https://effectivetypescript.com/).

- Parse external data (API responses, search params, storage, env) with a schema where it enters, and derive the type from the schema. Inside, trust the type: no `as` on unknown data, no `any`, no re-checks.
- Model states as a discriminated union, not booleans or optional fields that must agree. Handle each case in a `switch` that ends in an exhaustive check.

```ts
type Upload =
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
```

- Brand ids and units that must not mix. Only a check creates them, never `as`: a schema's `.brand()`, or a type guard that verifies the value, named `isX` or `hasX`. A guard that checks less than its type claims is worse than `as`.

```ts
export type UserId = string & { readonly brand: 'UserId' }

export function isUserId(raw: unknown): raw is UserId {
  return typeof raw === 'string' && /^u_[a-z0-9]+$/.test(raw)
}

export function parseUserId({ raw }: { raw: unknown }): UserId | undefined {
  return isUserId(raw) ? raw : undefined
}
```

- Make illegal values impossible to build from the type's parts, instead of checking them at runtime: `NonEmpty<T>` for a list that can't be empty, `[T, T][]` for pairs, `{ start, durationMs }` instead of `{ start, end }` with a comment that start comes first.
- Keep the simplest type that keeps every operation total: `T[]` is fine while nothing needs an element. Strengthen it only where the loose type forces `!`, a cast, or a "can't happen" throw. Narrow once with a guard where the loose value arrives, and the fact travels in the type.

```ts
export type NonEmpty<T> = [T, ...T[]]

export function isNonEmpty<T>(items: T[]): items is NonEmpty<T> {
  return items.length > 0
}

// Not `sessions: Session[]` with `sessions[0]!`
export function pickNewest({ sessions }: { sessions: NonEmpty<Session> }): Session {
  return sessions.reduce((newest, s) => (s.startedAt > newest.startedAt ? s : newest), sessions[0])
}
```

- Derive types from their source instead of restating them: `typeof`, indexed access, `(typeof ITEMS)[number]` over an `as const` array.
- Pass arguments as one named object, also for callbacks, so call sites read and arguments can't swap. Type guards are the exception: they take the checked value as their one positional argument, because a type predicate can't name a destructured field (TS1230).
- Start function names with a verb.
- Inline a prop or argument type used once.
- Use one of `null` or `undefined` for each kind of missing value, the same along the whole path.

## Modules

- A component file exports components only.
- No barrel files. Import from the file that defines the thing.
- Put code next to its users: a domain helper in its domain package, an app-only component in the app, a helper used by several routes in the app's shared `lib/`. Never import from another route's private folder.

## Components

Sources: [Thinking in React](https://react.dev/learn/thinking-in-react), [You might not need an effect](https://react.dev/learn/you-might-not-need-an-effect), [Passing JSX as children](https://react.dev/learn/passing-props-to-a-component#passing-jsx-as-children), [Keys](https://react.dev/learn/rendering-lists#keeping-list-items-in-order-with-key).

- Add a component or hook only when it is reused or clearly needed. Inline a hook that shares nothing.
- Compose with `children` and slots instead of props that only pass things through. Add a prop such as `className` only when a caller uses it.
- Build every variant of one UI (menu and drawer, header, cells and skeleton) from one shared definition, such as one `as const` column array that each part maps.

```ts
export const COLUMNS = [
  { key: 'name', label: 'Name' },
  { key: 'size', label: 'Size' },
] as const

export type ColumnKey = (typeof COLUMNS)[number]['key']
```

- Stories and tests render the real component, never a copy of its layout. Export the layout if a story needs it.
- Derive values during render instead of syncing them with state and effects.
- Keys are stable and unique among siblings: an id, not the index of a list that changes order.
- For UI that changes at a known time, set one timeout for that instant, not a re-render loop.

## Styling

Sources: [Tailwind theme variables](https://tailwindcss.com/docs/theme).

- Use the design system: component props (`Typography` variants) over raw text classes, theme tokens (spacing scale, `size-3`) over arbitrary values (`w-[13px]`).
- Don't add classes a component already applies or that have no effect.
- Write conditional classes as objects in `cn`: `cn('grow', { 'overflow-visible': sticky })`, not `sticky && 'overflow-visible'`.

## State and server data

Sources: [Choosing the state structure](https://react.dev/learn/choosing-the-state-structure), [TanStack Query: query options](https://tanstack.com/query/latest/docs/framework/react/guides/query-options), [TanStack Router: search params](https://tanstack.com/router/latest/docs/framework/react/guide/search-params).

- One source of truth per value. Read store defaults from the store (`getState()`), never copy them into local state. Read URL state with `Route.useSearch()`, parsed by the route's search schema.
- Define each query once with `queryOptions` and reuse it for `useQuery`, prefetch and loaders. Spread a shared options object only to add a per-call override such as `select`. Never rebuild its key or query function. Same for mutations: all options inside `mutationOptions`.
- Prefetch without waiting: `void queryClient.prefetchQuery(...)`.
- Do date math with `date-fns`, not by hand.

## Copy

- Show an empty value as a muted `—` or `None`, not `0 x`.
- Write empty states as `No items yet`.
