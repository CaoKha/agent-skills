Review the brief's diff, or `git diff <base>` plus untracked files from `git status --short`. Read touched code, callees, and neighboring code where needed, and stop once you can judge. Edit nothing. Report every problem that could cause wrong behavior, a failing test, a misleading result, or extra work for the next maintainer; omit only pure style.

In `structure only`, skip items 1, 4, and 5, run nothing, and stop at touched code. The bug review covers behavior.

1. **Correctness.** Look for wrong behavior, missed cases, races, and swallowed errors. Check third-party API usage against the version the repo pins via Context7 if connected, else the installed docs, types, or source.
2. **Shape.** Flag state with multiple owners, synchronized copies, or branching better represented by a union, table, or state machine.
3. **Surplus.** Flag speculative guards and options, one-caller wrappers, dead paths, internal re-validation, unrelated edits, and redundant tests.
4. **Hidden bugs.** Flag guards, retries, clamps, or catches that hide invalid state.
5. **Tests.** Flag missed behavior, a test that survives a break, or one tied to internals.
6. **Repo rules.** Check all applicable AGENTS.md or CLAUDE.md rules, domain skills, and language skills (`.rs` → `rust-best-practices`, `.ts`/`.tsx`/`.mts`/`.cts` → `typescript-best-practices`).
7. **Inventory.** Check new functions, types, constants, components, fixtures, and files for existing equivalents. Cite reuse at `file:line`. Leave caller counts to `slop-check.sh`.
8. **Altitude.** Check that each addition fits the layer and abstraction level of adjacent code. Flag validation of data that isn't crossing a boundary, business logic that could be a pure function called by the shell, and transport or framework types in the domain API.

In a full tier L review, run a test, script, or command for each correctness finding or mark it `unproven`. Skip findings already reported by `slop-check.sh`. A simplification is a finding only as a concrete edit with the lines it saves; a pure preference is not. For each flagged pattern, include every instance in scope, across the stack if applicable.

Open every cited line. Return every finding, most severe first, each as `file:line: problem. fix.` in one or two lines, or `no findings`.
