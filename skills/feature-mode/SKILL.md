---
name: feature-mode
description: 'Shape a feature and define verifiable slices for lean-mode. Use for /feature-mode, "feature mode", "start a feature", "add a feature", "design this feature", or "spec this".'
---

# Feature mode

Settle the feature's shape before implementation. Define the user, what they gain, and the problem behind the request. If the request names a solution, check that it fits that problem. Edit no tracked files, commit nothing, and post nothing to trackers. Prototype in `$TMPDIR`. Open each cited `file:line` and label unsupported claims `hypothesis`. Give `don't build` when the feature would not earn its place or a smaller change serves the same need.

## Base and trace

Check for existing work before designing: use the caller's base or the repo default. Run `git fetch origin <base>` and check `origin/<base>` with:

- `gh pr list --search "<2-3 key terms>" --state all --limit 10`
- `git log origin/<base> --oneline -S "<main symbol>"`

Return `already exists` for an existing capability or `in progress` for an open PR. Trace affected entry points, reads, writes, and assumptions until you can name every affected file. Trace it yourself so implementation can reuse the context. For each third-party API, read the repo's pinned-version docs via Context7 if connected, else the installed docs, types, or source. Identify what that version provides and lacks.

## Choices and shape

- Prototype choices a run can settle. For a new interaction with no repo precedent, show 2–3 variants in one switcher and capture each. Ask only about choices an experiment cannot settle, up to three at once with recommendations and reasons. In unattended runs use the recommendations and mark them `assumed`.
- Sketch two shapes with types, signatures, state owners, and boundaries. Choose the simplest fit with one owner per state and the least knowledge required of callers. Explain why the other lost. If an assumption breaks, redesign around the requirement and list callers to migrate.
- Name what to delete. Cover what users see in empty, loading, error, and partial states where reachable. Keep controls and options tied to the stated need.
- For a contested shape or tier L slice, get one fresh adversary before replying to catch missed states or callers. Use the subagent tool or `claude -p`, `pi -p`, or `codex exec`. Give it the want, both sketches, and traced paths. Fix the shape or explain why the attack fails.

## Slices

Each slice must leave the base working and end in a pass/fail check. Put prerequisites before the behavior that uses them. Rate each slice with the tier table in `../lean-mode/SKILL.md`. Split L slices until only the work that needs L remains there. Define a final check that exercises the whole feature from the user's entry point.

## Reply

Return the block, then only the context a reviewer needs that the block does not carry. Follow any next step the caller requested. Otherwise wait for shape approval before lean-mode.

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
