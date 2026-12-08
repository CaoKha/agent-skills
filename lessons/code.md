# Code

## Reuse

- Search for an existing helper, type, schema, fixture or test util before writing one.
- No helper unless reused or clearly needed.
- Repeated literals: one constant.
- Merge near-identical code that differs only in data.

## Structure

- Export only what another module imports. Check every new export before hand-back, in worker specs and reviews too.
- No barrel files.
- Inline single-use types.

## Naming

- Named object params, also for callbacks.
- Function names start with a verb.
- Keep existing names; rename when meaning changes.
- Use existing types from the owning package.

## Tests

- Don't adopt worse prod patterns to suit tests or stories.
- Don't add assertions for unrelated fields to existing tests.

## Comments

- Only comments that explain a non-obvious why.
