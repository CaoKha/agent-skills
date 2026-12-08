# Web/ui code taste

## Reuse

- Grep for an existing component, helper, type, schema, fixture or test util before writing one.
- Typography component props over raw text classes (`font-mono`, sizes, weights).
- Tokens (`size-3`, spacing scale), never arbitrary values.
- `date-fns` for date math.
- No classes a component already applies or that do nothing (`w-auto` on a text component).
- Conditional classes in `cn`: object syntax (`cn('grow', { 'overflow-visible': stickyHeader })`), not `cond && 'class'`.

## Structure

- No helper, hook or component unless reused or clearly needed. Remove hooks with nothing to share.
- Inline single-use types.
- A component file exports components, not unrelated hooks.
- Domain helpers in their domain package. App-only components in the app, not the shared UI package.
- A helper used by several routes lives in the app's shared `lib/`, never imported from another route's private components.
- Composition (slots, children) over glue props. No extra `className` props without a use.
- Repeated items: map one `as const` array, shared by header, cells and skeleton.
- Repeated literals (format strings, class strings): one constant.
- Merge near-identical components that differ only in content.
- Variants of the same UI (menu and drawer) are built the same way.
- Stories render the real component, never a copy of its layout. Move the layout into an exported component if needed.

## State and data

- Never hardcode store defaults in local state. Read them from the store (`getState()`).
- Typed `queryOptions` with `select`; never spread options; all mutation options inside `mutationOptions`.
- `void` prefetches instead of awaiting.
- `Route.useSearch()` for typed search params.
- One timeout at the change instant, not a 1s re-render loop.
- Keep `null` or `undefined` consistent.

## Naming

- Named object params, also for callbacks.
- Function names start with a verb (`buildRowProps`).
- Keep existing names; rename keys when meaning changes.
- Use existing types; real types live in the owning package.

## Tests

- Don't adopt worse prod patterns to suit stories or tests.
- Don't add assertions for unrelated fields to existing tests.
- React keys only need uniqueness among siblings.

## Comments and copy

- Only comments that explain a non-obvious why. No comments that restate the code.
- Empty values: muted `None` or `—`, not `0 x`. Copy like `No items yet`.
