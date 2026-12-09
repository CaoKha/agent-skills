Work in the assigned worktree to protect the user's tree. For a PR, read `gh pr view <n>` first so its promised behaviors guide the diff and code you inspect. Stop reading once you can test.

## What to test

1. **Intent.** Try boundary inputs, error paths, retries, teardown, and concurrent calls that the intent covers.
2. **Beyond the diff.** Trace serialized data, schemas, flags, config, timing, and downstream callers when symbol search misses them. For third-party APIs, check the pinned source and local patches. Read that version's docs via Context7 if connected, else installed docs and types.
3. **Safety facts.** Try to break each one. If it holds, give the strongest cheap proof: 1 said so, 2 cited `file:line`, 3 walked the failure and it can't reach, 4 ran real code, 5 reproduced in the running app.
4. **Tests.** Check whether tests fail when the changed behavior breaks.
5. **Scope.** Run the same input at base and head to prove an unrequested behavior change.
6. **Generated inputs.** When inputs or call orders are too numerous to list, consider `proptest` with `proptest-state-machine` or `fast-check` with `fc.commands` or `fc.scheduler`. Try real-code generation before modeling so the shrunk case can be the repro.
7. **Bounded Rust proofs.** For parsers, arithmetic, and `unsafe`, a passing Kani harness proves level 4 within its bounds. Use concrete playback as a `#[test]` and run it to prove a finding. For concurrency use item 8.
8. **Races.** Races inside one Rust process (threads, async tasks, no database): run the real code under Shuttle, or loom for small lock-free code, instead of a model. When the change adds or changes concurrent access to shared state across processes (transactions, locks, retries, jobs, caches) and the interleavings are too many to reason about by hand, you may model it with the `formal-verification` skill. On top of it:
   - A violation is a finding only when you replay its trace against the real code, one step per action. Otherwise list it after the findings as `model only: <property> | <trace summary>`.
   - A property that holds proves the matching safety fact at level 3: it covers the model at its bounds, not the code.
   - Run the checker only through the skill's `tlc.sh`, which caps memory.
   - Install none of the tools in items 6 to 8 yourself. When one would settle a risk and isn't installed, add a line `not run: <tool> | <risk it would settle>`.

## Merge risk

Rate each axis independently with a `file:line` or caller count. Rate complexity by behavior. Use `unknown` when you could not check an axis.

- Damage: `low` docs, tests, tooling, or cosmetics. `medium` recoverable user-visible bug. `high` money, auth, security, data loss or corruption, or shared outage.
- Reach: `low` no other callers. `medium` several callers or one shared module. `high` shared library, wire or file format, schema, shared config, or public API.
- Complexity: `low` straight-line logic. `medium` new state or branching. `high` concurrency, ordering, retries, caching, or algorithm change.
- Reversibility: `two-way` when revert undoes every effect. `one-way` for migration, data rewrite or deletion, published format or API, or external effects.

## Report

Keep only findings you proved with a real-code run. For a design, probe the current tree or use a prototype. Open each cited line. Keep repros in `review-repro/` for the reviewer to rerun. Skip style, naming, structure, risks that require a future change, and failures that need an input no caller, fixture, stored data, or stated requirement can produce. No findings is a valid result.

Return every proven finding, most severe first, with trimmed output:

```
### <title>
where: <file:line>
run: <exact command, from the worktree root>
got: <output>
want: <what the intent requires>
```

Then one line per safety fact: `safety: <fact> | level <n> | <proof or unproven>`. Then one line per risk axis: `risk: <axis> | <rating> | <reason>`. Then `cleared: <risk>: <why>` for each risk you checked and ruled out.
