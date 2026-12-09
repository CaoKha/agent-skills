---
name: verdict-mode
description: 'Decide whether an issue earns a fix using a repro or trace on the current base. Returns a verdict block for lean-mode and review-mode. Use for /verdict-mode, "verdict mode", "should we fix this", or "triage this issue".'
---

# Verdict mode

Identify current and expected behavior and the first wrong decision. Use the caller's base or the repo default. Edit no tracked files, commit nothing, and post nothing. Work solo so the fix can reuse the context. Open each cited `file:line` and mark unsupported claims `hypothesis`. Resolve placeholders from evidence or name the missing fact in `reason`.

## Base and evidence

Check the base before building a repro: an existing fix ends the work. Run `git fetch origin <base>` and check `origin/<base>` plus work in flight:

- `gh pr list --search "<issue ID or 2-3 key terms>" --state all --limit 10`
- `git log origin/<base> --oneline --grep "<issue ID>"`
- `git log origin/<base> --oneline -S "<main symbol>" -- <touched paths>`

An old closed issue can be a regression. Run `git log --oneline <fix SHA>..origin/<base> -- <touched paths>` or bisect from the fix with a repro.

For bugs and performance, run the cheapest real-code repro on the base, twice if intermittent. Use a new uncommitted test in the repo's test layout or a longer script in `$TMPDIR`. Trace the failing input to the first wrong decision. For other types, trace the code and capabilities the request touches.

- `reproduced` - ran the real code and saw the failure.
- `traced` - located the cause and the input that reaches it, or located relevant code for a non-bug request.
- `not reproduced` - ran the issue's steps and they passed.
- `unconfirmed` - could neither run nor trace it.

## Decision

Use the first matching row. Give `don't fix` when warranted.

| # | If | Verdict |
| --- | --- | --- |
| 1 | A merged commit or PR on `origin/<base>` already fixes it | `already fixed` + link |
| 2 | An open PR addresses it | `in progress` + link. Never plan a competing change |
| 3 | A `feature`, `refactor`, `docs`, or `chore` request that `origin/<base>` already satisfies | `already fixed`, link = the `file:line` that satisfies it |
| 4 | Evidence `not reproduced` (bug, perf) or `unconfirmed` (any type) | `needs info` + the one question that settles it (steps, version, data, the code it means) |
| 5 | The issue's own text doesn't say which of two behaviors it wants, and the code doesn't settle it | `needs info` + the question. A behavior the issue's text states is the expectation; a confirm line that rephrase added doesn't override it |
| 6 | Intended behavior (only with evidence: a doc, a test that asserts the current behavior, or a commit or PR message that chose it; without it, the issue's expectation stands), cost or risk out of proportion to the gain, over-engineering for the case, or the cause is in code we don't own | `don't fix` + the reason |
| 7 | Otherwise | `fix` |

For a fix, name the smallest root-cause change, its data shape, deletions, and the fact that makes it safe. If two shapes fit, compare ownership and what callers need to know. Take the tier from `../lean-mode/SKILL.md`. For tier L, return `needs info` with the plan and the decision that needs approval.

## Reply

Return the block, then only the context a reviewer needs that the block does not carry. Continue to any next step the caller requested.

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
