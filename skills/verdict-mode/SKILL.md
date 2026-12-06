---
name: verdict-mode
description: 'Decide whether an issue should be fixed, with evidence: restate it, check it against the current base, look for an existing fix, reproduce or trace the cause, and recommend the smallest solution. Ends in one verdict block (fix, don''t fix, already fixed, in progress, needs info) that lean-mode and review-mode take as their frame. Read only. Use for /verdict-mode, "verdict mode", "should we fix this", or "triage this issue".'
---

# Verdict mode

Decide whether an issue earns a change, and if so, which change. `<base>` is the branch the caller names, else the repo's default branch.

## Hard rules

- Read only: edit no tracked file, commit nothing, post nothing. Repro files are the one exception (step 3).
- Every `file:line` you cite is one you opened in this session.
- Every claim is a fact (seen in code, output, or the issue's own evidence) or marked `hypothesis`.
- "Don't fix" is a real answer. Give it when it is true.
- No subagents: the verdict needs the context you build, and a fix after it reuses it.
- A `<placeholder>` in the issue statement is a missing fact. Find it in code or output, or name it in `reason` when it blocks the verdict. Never guess it.

## Steps

Do them in order. Don't skip one.

1. **Restate.** Write what happens now, what should happen, and where in the code (`file:line`). Name the type: `bug`, `perf`, `feature`, `refactor`, `docs`, or `chore`.
2. **Check the base.** Run `git fetch origin <base>`. Judge against `origin/<base>`, not against the issue's description of it. Then look for a fix already made or in flight, and run all three:
   - `gh pr list --search "<issue ID or 2-3 key terms>" --state all --limit 10`
   - `git log origin/<base> --oneline --grep "<issue ID>"`
   - `git log origin/<base> --oneline -S "<main symbol>" -- <touched paths>`, where the main symbol is the function or type whose behavior the issue is about
   A long-closed issue with the same symptom is a regression lead, not a duplicate: run `git log --oneline <fix SHA>..origin/<base> -- <touched paths>`, or `git bisect` from the fix SHA when you have a repro.
3. **Evidence.**
   - `bug` or `perf`: reproduce at `origin/<base>` with the cheapest check that runs the real code: a failing test, a script, a command, or a measured number. Run it twice when the issue says intermittent. A one-line command is fine. A test goes where the repo keeps tests, uncommitted. A longer script goes in `$TMPDIR`. Then trace to the root cause: the first place the code makes a wrong decision, not the place the symptom shows.
   - `feature`, `refactor`, `docs`, `chore`: find what exists today that the request touches, and any capability that already covers it. Evidence is `traced` when you found that code (`file:line`), else `unconfirmed`.
   - Set the evidence level: `reproduced` (you ran it and saw the failure), `traced` (cause pinned to `file:line` with the input that reaches it), `not reproduced` (your repro of the issue's steps ran and passed), or `unconfirmed` (you could neither run nor trace it).
4. **Decide.** Walk this table top to bottom. The first row that matches is the verdict.

| # | If | Verdict |
| --- | --- | --- |
| 1 | A merged commit or PR on `origin/<base>` already fixes it | `already fixed` + link |
| 2 | An open PR addresses it | `in progress` + link. Never plan a competing change |
| 3 | A `feature`, `refactor`, `docs`, or `chore` request that `origin/<base>` already satisfies | `already fixed`, link = the `file:line` that satisfies it |
| 4 | Evidence `not reproduced` (bug, perf) or `unconfirmed` (any type) | `needs info` + the one question that settles it (steps, version, data, the code it means) |
| 5 | The issue's own text doesn't say which of two behaviors it wants, and the code doesn't settle it | `needs info` + the question. A behavior the issue's text states is the expectation; a confirm line that rephrase added doesn't override it |
| 6 | Intended behavior (only with evidence: a doc, a test that asserts the current behavior, or a commit or PR message that chose it; without it, the issue's expectation stands), cost or risk out of proportion to the gain, over-engineering for the case, or the cause is in code we don't own | `don't fix` + the reason |
| 7 | Otherwise | `fix` |

5. **Recommend** (`fix` only).
   - The smallest change at the root cause, not at the symptom. Name the data shape when logic is involved, and what to delete.
   - If two shapes are plausible, write each in two lines and pick the one where state has one owner and callers need to know least.
   - Tier: `L` if it touches concurrency, retries, auth, money, data loss, a migration, a wire format or public API, or a contested design. Else `S` if it is ≤ ~50 changed lines in ≤ 2 files with no new state, type, or public API. Else `M`.
   - Name the one fact the change will be safe because of.
   - Tier `L`: change the verdict to `needs info`. Keep `plan`, `done`, `tier`, and `safety`, and put the decision a human must approve in `reason`.

## Token rules

- Search, then read ranges. Stop reading once the verdict is settled.
- Paste only the lines of output that show the failure.

## Before you reply

Check each line. Fix the block if any check fails.

- Every field the verdict requires is filled (table below). No `<…>` left.
- `fix` for a `bug` or `perf` has evidence `reproduced` or `traced`.
- `fix` never has tier `L`.
- `done` can pass or fail. "Works correctly" can't.
- `plan` changes code at `cause`, not only where the symptom shows.

## Reply

The verdict block, then at most five lines of reasoning a reviewer would need. Nothing else in this reply. If a caller's prompt has a next step, go on to it in the same turn.

```
verdict: fix | don't fix | already fixed | in progress | needs info
type: bug | perf | feature | refactor | docs | chore
now: <current behavior, file:line>
want: <expected behavior>
evidence: reproduced | traced | not reproduced | unconfirmed: <command and the failing output line, or the trace>
cause: <first wrong decision, file:line>
plan: <smallest change; data shape; what to delete>
files: <the paths the plan changes, comma-separated, tests included>
done: <a check that can pass or fail, usually the repro passing>
tier: S | M | L
safety: <the one fact the change is safe because of>
link: <PR or commit URL, the file:line that already satisfies it, or none found>
reason: <why, in one or two sentences>
```

| Field | Required for |
| --- | --- |
| verdict, type, now, want, evidence | every verdict |
| cause | `bug`, `perf` |
| plan, files, done, tier, safety | `fix`, and `needs info` from tier `L` |
| link | `already fixed`, `in progress` |
| reason | `don't fix`, `needs info`, `already fixed` |

Leave out fields the verdict doesn't require.
