# Web code (React, Tailwind, TanStack Query and Router, date-fns)

## Styling

- Use Typography component props, not raw text classes (`font-mono`, sizes, weights).
- Use tokens (`size-3`, the spacing scale), never arbitrary values.
- Don't add classes that a component already applies or that have no effect (`w-auto` on a text component).
- Write conditional classes in `cn` with object syntax (`cn('grow', { 'overflow-visible': stickyHeader })`), not `cond && 'class'`.

## Structure

- Add a hook or component only when it is reused or clearly needed. Inline hooks that share nothing.
- Export only components from a component file, not unrelated hooks.
- Put domain helpers in their domain package.
- Put app-only components in the app, not in the shared UI package.
- Put a helper used by several routes in the app's shared `lib/`. Never import it from another route's private components.
- Prefer composition (slots, children) over glue props.
- Add a `className` prop only when a caller uses it.
- For repeated items, map one `as const` array shared by the header, cells and skeleton.
- Build variants of the same UI (menu and drawer) the same way.
- Render the real component in stories, never a copy of its layout. If needed, move the layout into an exported component.

## State and data

- Read store defaults from the store (`getState()`). Never hardcode them in local state.
- Use typed `queryOptions` with `select`. Never spread query options.
- Put all mutation options inside `mutationOptions`.
- Prefetch with `void`, not `await`.
- Read search params with `Route.useSearch()`.
- Use `date-fns` for date math.
- For UI that changes at a known time, set one timeout at that instant, not a 1 s re-render loop.
- Use `null` or `undefined` consistently for one kind of missing value.
- Make React keys unique among siblings only.

## Copy

- Show empty values as muted `None` or `—`, not `0 x`.
- Write empty states like `No items yet`.
