---
name: lean-mode
description: 'Implement a code change: shape first, smallest diff, a scripted slop check, one fresh-context reviewer only when the change is big enough to need it, and proof from a real run. A trimmed version of pstack poteto-mode. Use for /lean-mode or when asked to work in lean mode.'
---

# Lean mode

Spend tokens on the three things that buy quality: design before code, a check you run, and one review by an agent that did not write the code. Everything else is earned by evidence. `<dir>` is the folder that holds this file.

## 1. Frame (first reply)

Print three lines before you edit anything: `goal:`, `change:` (the smallest change that meets it), and `done:` (a check that can pass or fail). Then `tier:`, the lowest that fits. With a verdict-mode block in context, take them from it instead of deriving them again (goal = `want`, change = `plan`, done = `done`, tier = `tier`), and use its repro as the failing-before proof. With a feature-mode block, build one slice at a time in its order: goal = `want`, change = the slice, done = the slice's `done`, tier = the slice's `tier`. Build its `shape` as written, delete its `delete` first, and commit each slice before the next. After the last slice, run the block's own `done`.

| Tier | When | Review |
| --- | --- | --- |
| S | ≤ ~50 changed lines, ≤ 2 files, no new state, type, or public API | `slop-check.sh` + self-check |
| M | everything else | `slop-check.sh` + one reviewer |
| L | concurrency, retries, auth, money, data loss, migration, wire format or public API, contested design, or two failed fixes | two shape sketches first, then the reviewer in adversary mode for a full review |

Move up a tier only on evidence: the reviewer finds a design flaw, or two fixes that share one premise fail (write the premise down and test it directly before a third fix).

## 2. Build

Before writing code, load the skill for each language the change touches, by file extension: `.rs` → `rust-best-practices`, `.ts`/`.tsx`/`.mts`/`.cts` → `typescript-best-practices`. Also load the repo's skill for each domain the change touches, when AGENTS.md or CLAUDE.md names one. No skill for a language: go on without one. When the change uses a third-party framework or library API (calls, types, decorators, config), read its docs for the version the repo pins: the Context7 MCP when it is connected, else the installed package's own docs, types or source. Use the API that version documents, not the one you remember. Then apply the items the change touches. The repo's own rules and the conventions of the code around the change win over these items and the language skills; they fill the gaps.

1. **Shape first.** Name the data shape before logic. A state machine over booleans that must agree, a union or table over a growing if/else chain, one owner per piece of state. Keep plain code when the shape is local and won't grow.
2. **Subtract first.** Delete dead or duplicate code in the path you touch before adding. No guards, options, or parsers the goal does not need. Put a repeated literal in one constant. Merge near-identical code that differs only in data.
3. **Fit the neighbours.** Before adding a helper, type, schema, component, fixture or test util, search the repo for one, and find how the same file and its neighbours do that job (`file:line`), and reuse or match it: same abstraction level and layer, same names for the same concept. Use types from the module that owns them.
4. **Redesign, don't bolt on.** If the requirement breaks a core assumption, change the design as if it had been there from day one, and update every reference.
5. **Boundaries.** Parse external data (input, config, network, DB rows) into typed values where it enters (parse, don't validate). Inside, trust the types: no re-validation, no redundant null checks. Make illegal states unrepresentable.
6. **Reader load.** Inline wrappers with one caller. Returns over mutation, locals over fields. Derive values instead of syncing copies. Export only what another module imports. Keep existing names unless the meaning changes.
7. **Root cause.** For a bug, reproduce first. Add a guard only for a state that is legitimate. If the state should never exist, fix what produced it, and every other place with the same fault. Every shipped line traces to evidence: when evidence refutes a hypothesis, revert what it motivated.
8. **Comments.** None, except license headers, public API docs, a constraint from code we can't change, or an issue link. If our own code needs explaining, rename or extract instead.
9. **Tests.** Assert what callers observe. A test must fail when the behavior breaks and keep passing when only the internals change. Don't bend production code into a worse pattern to suit tests or stories. Don't add assertions on unrelated fields to existing tests.
10. **Refactors.** Pin current behavior first (characterization test, snapshot, or output diff), then move structure. Say why before deleting a test or an assertion. Migrate every caller and delete the old API in the same change: no shims, no parallel old and new paths. Revert a reshape that doesn't lower reader load.

## 3. Prove

For a bug, in this order: run the repro and see it fail, then edit, then run the same repro and see it pass. No failing run first means no proof. With a verdict whose evidence is `traced`, first write a repro that feeds the traced input, and see it fail.

Every bug fix ships a regression test in the repo's test layout that fails before the fix and passes after: the repro test verdict-mode left, or a new one built from the repro command. Skip it only when a test would need heavy harness setup or production-only state, and say why in the reply. Don't commit scripts from `$TMPDIR`.

Run the real thing: the command, the flow, the stored value. "It compiles" and "tests pass" are not proof of the feature. Show trimmed output (tail, grep, counts), never whole logs.

## 4. Check the diff

- Run `<dir>/scripts/slop-check.sh [base]`. Fix each finding, or say in one line why it stays.
- Tier S: check your own diff against items 2 to 4 (Shape, Surplus, Hidden bugs) of `<dir>/reviewer.md`.
- When review-mode runs next, the M or L reviewer still runs. Put `structure only` in its brief and use the same scope if you self-review. Review-mode does the bug hunt.
- Tier M and L: run `<dir>/scripts/wait-free-mb.sh 3584 9` first, with a 10 min command timeout. It waits for other agents' tasks to free memory. Exit 1: run it again, at most 3 runs in all. Still under 3.5 GB after the third: review the diff yourself against `<dir>/reviewer.md` and say so in the reply. Otherwise start one fresh-context reviewer with your agent's subagent tool, on its default model unless the user named one. With no subagent tool, run your agent's CLI non-interactively in a new process with the same brief (`claude -p`, `pi -p`, `codex exec`). The brief's first line is `Read <dir>/reviewer.md before anything else.` Then give the goal, the done check, the base ref, the tier, and the paths you traced with one line each on what they hold. Don't paste the diff or file contents.
- Fix accepted findings yourself. Reject the rest with a one-line reason. Run a second review only if a fix changed the shape.

## Before you commit

Don't commit until every line holds:

- `done` passes, and its output is in your reply.
- The repo's test, lint, and typecheck commands pass (from AGENTS.md, CLAUDE.md, or the package scripts). A failure that also happens on the base is named, not hidden.
- `slop-check.sh` is clean, or each remaining finding has a one-line reason.
- You walked the repo's code-style rules (AGENTS.md, CLAUDE.md) and the touched domain and language skills rule by rule against the diff. A rule with no hit is fine; a skipped rule is not.
- The tier's review ran: S self-check, M or L reviewer (`structure only` when review-mode runs next; self-review only when the memory wait ran out).
- The diff holds nothing the goal didn't need: no debug output, unrelated edits, or new files you didn't mean to add.

Then commit the change and its test, unless the caller said not to.

## Token rules

- Write the code yourself. A delegate re-reads everything you already read. Delegate only bulk reading whose conclusion is all you need (a wide search, a long log).
- One experiment at a time is fine when running it settles a choice. No parallel prototypes or model panels unless the user asks. In tier L, sketch two shapes in text (types and signatures, about 20 lines each) and pick the one where state has one owner and callers need to know least.
- No step-by-step narration.

## Reply

What changed, the proof, and each rule above that changed a decision, with the decision it changed. Open questions last.
