---
name: step-back
description: 'Step back before solving an open-ended problem: find the outcome behind the request, apply the methods real experts use on raw data, and borrow approaches from other fields. Use when picking up a ticket or spec, choosing between designs (schema, where logic lives, sync vs job), diagnosing a problem with no clear cause (flaky test, perf, incident), weighing a perf or cost trade-off, or on "how should we approach", "is this the right problem", "think bigger", "step back". Not for implementing an agreed design, bugs with a known cause, mechanical edits, tests, code review, or PR/CI work.'
---

1. Outcome: state the request, then the outcome it serves, then the goal behind that. If the real goal differs from the task or spec, ask; never widen scope on your own.
2. Experts: name who solves this professionally (SRE, DBA, quant, lifecycle marketer…), the tools and methods they use, and apply them to raw data (queries, logs, source, query plans), not summaries.
3. Range: rephrase the problem as verbs ("reduce wait", "match supply") and list 2–3 approaches from other fields that solve that verb.
4. Challenge: list the assumptions the obvious answer rests on; check the weakest one.
5. Validate: name the outside evidence that would confirm the recommendation (a measurement, a doc, a second model's review), and get it or mark it unchecked.
6. Output: one recommendation and the decision the developer needs to make, not a survey.
