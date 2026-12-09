# Code

Apply these rules when writing code, writing worker specs and reviewing.

## Reuse

- Search for an existing helper, type, schema, fixture or test util before writing one.
- Use existing types from the package that owns them.
- Add a helper only when it is reused or clearly needed.
- Put a repeated literal in one constant.
- Merge near-identical code that differs only in data.

## Structure

- Export only what another module imports. Check every new export.
- Don't add barrel files.
- Inline single-use types.

## Naming

- Pass function arguments as one named object, also for callbacks.
- Start function names with a verb.
- Keep existing names. Rename only when the meaning changes.

## Tests

- Don't change production code to a worse pattern to suit tests or stories.
- Don't add assertions on unrelated fields to existing tests.

## Comments

- Write a comment only to explain a non-obvious why.
