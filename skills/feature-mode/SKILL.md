---
name: feature-mode
description: 'Shape a new feature before any code: restate who it is for and what they get, trace what exists, settle forks by prototype or by asking, sketch two shapes and pick one, and cut the work into slices that each end in a check. Ends in one feature block that lean-mode builds slice by slice. Writes no production code. Inspired by pstack poteto-mode''s feature playbook and architect. Use for /feature-mode, "feature mode", "start a feature", "add a feature", "design this feature", or "spec this".'
---

# Feature mode

Settle the shape of a feature before code locks in the wrong one. The output is a feature block, not a document: lean-mode takes it as its frame. `<base>` is the branch the caller names, else the repo's default branch.

## Hard rules

- Edit no tracked file and commit nothing. Prototypes live in `$TMPDIR` and are thrown away.
- Every `file:line` you cite is one you opened in this session.
- Every claim is a fact (seen in code or output) or marked `hypothesis`.
- "Don't build" is a real answer. Give it when the feature doesn't earn its place, when `<base>` already does it, or when a smaller change to something that exists gets the user the same result.
- Settle a fork by running something before you ask about it. Ask only what no experiment can settle: product intent, preference, scope.

## Steps

Do them in order.

1. **Restate.** One line each: `user` (who consumes it: the end user, the colleague who imports the API, the next maintainer), `want` (what they can do after that they can't now), and `why` (the problem behind the ask). If the request names a solution, write the problem it solves and check that the solution fits it.
2. **Check the base.** Run `git fetch origin <base>` and judge against `origin/<base>`. Look for what already covers the feature, and for work in flight:
   - `gh pr list --search "<2-3 key terms>" --state all --limit 10`
   - `git log origin/<base> --oneline -S "<main symbol>"`
   A capability that already exists stops here with `verdict: already exists`. An open PR stops here with `verdict: in progress`.
3. **Trace.** From each entry point the feature touches (route, command, handler, component, job), follow the data it reads and writes. List each place that assumes the shape you will change. Stop once you can name every file the feature changes.
4. **Forks.** List the open choices. For each one, write whether a run can settle it.
   - A run can settle it (behavior, timing, which library does X, how a layout feels): prototype it in `$TMPDIR`, the smallest script or plain HTML that shows the difference. A new interaction with no precedent in the repo gets 2-3 variants behind one switcher, a screenshot each. Decide from what you saw.
   - Only the user can settle it: ask, at most three questions in one message, each with your recommended answer and the reason. When the user isn't there (a caller ran this unattended), take the recommendation and mark it `assumed`.
5. **Shape.** Name the data shape before any logic: the types, who owns each piece of state, and the structure that keeps the domain out of scattered conditionals (a state machine over booleans that must agree, a union or table over a growing if/else, a typed model over loose parameters). Keep plain code when the shape is local and won't grow.
   - Sketch two different shapes: types, signatures, and module boundaries, about 20 lines each.
   - Pick the one where each piece of state has one owner, each task has one way to do it, and callers need to know least. Say in one line why the other lost.
   - If the feature breaks an assumption the code was built on, shape it as if it had been there from day one, and list every caller that has to move.
   - Name what to delete first: dead code, duplicate paths, or an option the new shape makes useless.
   - List what the user sees in each state the shape allows: empty, loading, error, partial. Every control and option earns its place; ship fewer, finished ones.
   - A contested shape, or one with an `L` slice: before you reply, start one fresh-context adversary with your agent's subagent tool (else `claude -p`, `pi -p` or `codex exec`). Give it the `want`, both sketches, and the traced paths, and ask it to break the chosen shape: an input, a concurrent actor, or a caller it fails. Fix the shape or say in one line why the attack fails.
6. **Slice.** Cut the work into units that each leave `<base>` working and end in a check that can pass or fail. Scaffolding comes first (shared types, schema, a test harness), then the core path, then edges and polish. Each slice gets a tier by lean-mode's table: `S` for ≤ ~50 changed lines in ≤ 2 files with no new state, type, or public API; `L` for concurrency, retries, auth, money, data loss, migration, wire format or public API, or a contested design; else `M`. Split an `L` slice until only the part that needs it stays `L`.
7. **Done.** Write the check that proves the whole feature from the user's side: the command, the flow, the request, the screen. "Tests pass" is not it.

## Token rules

- Search, then read ranges. Stop tracing once every changed file is named.
- Prototype only forks a run can settle, and only as much as shows the difference. No model panels unless the user asks.
- Trace yourself: lean-mode reuses that context in the same session. The one subagent is the step 5 adversary, and only when it applies.

## Before you reply

Check each line. Fix the block if any check fails.

- No `<…>` left in a required field.
- `shape` names types and owners, not only behavior.
- Every slice has `files`, `done`, and `tier`, and each `done` can pass or fail.
- Every fork is `decided` with its evidence, `answered` by the user, or `assumed`.
- Nothing in `shape` or `slices` serves a want the user didn't state.
- A contested shape or an `L` slice had its adversary, and each attack is fixed or answered.

## Reply

The feature block, then at most five lines a reviewer would need. If a caller's prompt has a next step, go on to it. Otherwise stop: the user approves the shape before lean-mode starts.

```
verdict: build | don't build | already exists | in progress | needs info
user: <who consumes it>
want: <what they can do after>
why: <the problem behind the ask>
now: <what exists today, file:line>
forks: <choice: decided (evidence) | answered | assumed (recommendation)>; one per fork
shape: <types, state owners, module boundaries>
rejected: <the other shape, and why it lost>
delete: <what goes first, or none>
slices:
  1. <change> | files: <paths, tests included> | done: <check> | tier: S | M | L
  2. ...
done: <the check that proves the whole feature from the user's side>
safety: <the one fact the change is safe because of>
link: <PR, commit, or file:line for already exists or in progress>
reason: <why, for don't build, already exists, or needs info>
```

Leave out fields the verdict doesn't need. `build` needs every field from `user` through `safety`.
