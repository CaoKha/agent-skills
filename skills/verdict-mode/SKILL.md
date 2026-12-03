---
name: verdict-mode
description: 'Decide whether an issue should be fixed, with evidence: restate it, check it against the current base, look for an existing fix, reproduce or trace the cause, and recommend the smallest solution. Ends in one verdict block (fix, don''t fix, already fixed, in progress, needs info) that lean-mode and review-mode take as their frame. Read only. Use for /verdict-mode, "verdict mode", "should we fix this", or "triage this issue".'
---

# Verdict mode

Decide whether an issue earns a change, and if so, which change. Read only: edit no tracked file and post nothing. "Don't fix" is a real answer: give it when it is true.

## 1. Restate

From the issue (rephrased if it came through rephrase) and its URL: what happens now, what should happen, and where in the code (`file:line`). Name the type: bug, perf, feature, refactor, docs, or chore. Mark each claim as fact (you saw it in code, output, or the issue's evidence) or hypothesis.

## 2. Check the base

Run `git fetch origin <base>` and judge against `origin/<base>`, not the issue's description of it.

- Still true, partly true, or already fixed, each with `file:line`.
- Look for a fix in flight: `gh pr list --search "<ID or key terms>" --state all`, `git log origin/<base> --grep "<ID>"`, `git log -S "<symbol>"` on the touched code. An open PR or a merged commit that addresses the symptom owns the fix: verdict `in progress` or `already fixed`, with the link. Never plan a competing change.
- A long-closed issue with the same symptom is a regression lead, not a duplicate: check what changed since.

## 3. Evidence

- **Bug or perf.** Reproduce at `origin/<base>` with the cheapest check that runs the real code: a failing test, a script, a command, a measured number. Run it twice when the issue says intermittent. A test goes where the repo keeps tests, uncommitted; a script goes in `$TMPDIR`. Then trace to the root cause: the first place the code makes a wrong decision, not where the symptom shows.
- **Feature or refactor.** Find what exists today that the request touches, and any capability that already covers it.
- Evidence levels: `reproduced` (ran it, saw the failure), `traced` (cause pinned to `file:line` with the input that reaches it), `unconfirmed`. A bug needs `reproduced` or `traced` for a `fix` verdict. Otherwise `needs info`, with the one question that would settle it.

## 4. Decide

- `fix`: the problem is real at the base, nothing in flight covers it, and the gain is worth the change.
- `don't fix`: intended behavior, cost or risk out of proportion to the gain, over-engineering for the case, or it belongs to code we don't own. Give the reason in one or two sentences.
- `already fixed`, `in progress`: with the commit or PR link.
- `needs info`: the exact question, and who can answer it.

## 5. Recommend (fix only)

The smallest change at the root cause, not at the symptom. Name the data shape when logic is involved, and what to delete. If two shapes are both plausible, give each in two lines and pick the one where state has one owner and callers need to know least. Size it with lean-mode's tiers: S (≤ ~50 lines, ≤ 2 files, no new state, type, or API), L (concurrency, auth, money, data loss, migration, contested design), else M. Name the one fact the change will be safe because of.

## Token rules

- Search, then read ranges. Stop reading once the verdict is settled.
- Paste only the lines of output that show the failure.
- No subagents: the verdict needs the context you build, and the fix reuses it.

## Reply

The verdict block, then at most five lines of reasoning a reviewer would need.

```
verdict: fix | don't fix | already fixed | in progress | needs info
type: bug | perf | feature | refactor | docs | chore
now: <current behavior, file:line>
want: <expected behavior>
evidence: reproduced | traced | unconfirmed: <command and the failing line, or the trace>
cause: <first wrong decision, file:line>            (bug, perf)
plan: <smallest change; data shape; what to delete>  (fix)
done: <a check that can pass or fail, usually the repro passing>  (fix)
tier: S | M | L                                      (fix)
safety: <the one fact the change is safe because of> (fix)
link: <PR or commit>                                 (already fixed, in progress)
reason: <why>                                        (don't fix, needs info)
```
