---
name: lean-mode
description: 'Implement a scoped code change, check the diff at its risk tier, and prove the result with a real run. Use for /lean-mode or when asked to work in lean mode.'
---

# Lean mode

Set the goal, smallest change, pass/fail done check, and the lowest tier that fits. Reuse a verdict's `want`, `plan`, `done`, `tier`, and repro. With a feature block, the goal is its `want`: build its `shape`, apply its `delete` first, then each slice in order with the slice's own `done` and `tier`, committing each before the next; finish by running the block's `done`. `<dir>` holds this file.

| Tier | When | Review |
| --- | --- | --- |
| S | ≤ ~50 changed lines, ≤ 2 files, no new state, type, or public API, none of the L triggers | `slop-check.sh` + self-check |
| M | everything else | `slop-check.sh` + one reviewer |
| L | concurrency, retries, auth, money, data loss, migration, wire format or public API, contested design, or two failed fixes | two shape sketches first, then the reviewer in adversary mode for a full review |

Raise the tier when the evidence exposes more risk. After two failed fixes with the same premise, test that premise before a third. For tier L, sketch two shapes before editing and choose the one with clearer ownership and simpler callers.

## Build

Follow the repo's rules and neighboring code where they differ from this guidance. Load domain skills named in AGENTS.md or CLAUDE.md and the skill for each touched language when available (`.rs` → `rust-best-practices`, `.ts`/`.tsx`/`.mts`/`.cts` → `typescript-best-practices`). Before using a third-party framework or library API, read the repo's pinned-version docs via Context7 if connected, else the installed docs, types, or source. Use APIs that version supports.

1. Choose the data shape first. Use one owner per state, derive copies, and represent coupled flags or cases with a state machine, union, or table when plain code no longer fits.
2. Remove dead or duplicate paths. Consolidate repeated literals and code that differs only in data. Skip speculative guards and options.
3. Search for existing helpers, types, components, schemas, and fixtures before adding one. Reuse the owning module's types and match the abstraction level of adjacent code.
4. When a core assumption breaks, redesign around it and migrate every caller.
5. Parse external data (CLI args, config, env, network, files, database rows) into domain types where it enters, so internal code trusts those types: no re-validation or redundant null checks inside. When a schema file (proto, OpenAPI, SQL migration) owns a shape, derive the type from it. Keep transport and framework types (request objects, ORM rows, generated wire types) out of the domain API. Make illegal states unrepresentable.
6. Put business logic in pure functions with no I/O or framework dependency. Keep the shell that calls them thin.
7. Favor local derived values and returns over synchronized fields and mutation. Inline one-caller wrappers and export only what callers need. Rename when the meaning changes.
8. Fix the source of invalid state and other paths with the same fault. Guard legitimate states only. Revert changes whose premise the evidence refutes.
9. Match surrounding comment density and idiom. Omit comments that restate the code. When your own code needs explaining, prefer a rename, extraction, or type.
10. Test what callers observe: a test fails when the behavior breaks and passes through a pure refactor. Keep production design independent of test or story convenience and leave unrelated assertions alone.
11. Pin behavior before refactoring. Explain removed tests or assertions. Migrate callers and remove obsolete APIs in the same change to avoid parallel paths. Revert reshaping that fails to simplify the code.

## Prove

For a bug, see the repro fail before editing so a passing run can prove the fix. If the verdict only traced the input, write and run a repro for it first. Run the same repro after the fix. Ship a regression test in the repo's layout that fails before and passes after. Skip only for heavy harness setup or production-only state and explain why. Keep scratch repro scripts out of the commit.

Run the actual flow, command, or data path and show trimmed output. Run the repo's test, lint, and typecheck commands and report any failure also present on the base.

## Check the finished diff

- Run `<dir>/scripts/slop-check.sh [base]`. Fix findings or give a one-line reason for each that stays. A comment finding can stay if it matches the neighbors and follows item 9.
- Tier S: self-check against Shape, Surplus, and Hidden bugs in `<dir>/reviewer.md`.
- Tier M/L: get one fresh reviewer to challenge the finished diff. When review-mode follows, use `structure only` for the reviewer or fallback self-review because review-mode handles bugs.
- Before launching the reviewer, run `<dir>/scripts/wait-free-mb.sh 3584 9` with a 10 min timeout to leave memory for other work. On exit 1 retry, at most 3 runs total. If still under 3.5 GB, self-review against `<dir>/reviewer.md` and disclose it.
- Use the subagent tool and its default model unless the caller names one. Without that tool, run `claude -p`, `pi -p`, or `codex exec` in a fresh process. Start the brief with `Read <dir>/reviewer.md before anything else.` Give goal, done check, base, tier, and traced paths with their roles. Send pointers so the reviewer reads the source directly.
- Resolve accepted findings and give one line for each rejection. Repeat the review only after a shape change.

Commit only when `done` passes (its output in your reply), the repo checks pass or fail the same on the base, slop findings are fixed or explained, the tier's review ran, and the diff follows the repo and skill rules with nothing the goal didn't need. Commit unless the caller says otherwise.

## Token rules

Implement yourself to reuse the context you built. Delegate only bulk reading when its conclusion suffices. Run experiments that settle open choices. Use parallel prototypes or model panels only on request.

## Reply

Summarize the change, trimmed proof, review decisions, and open questions.
