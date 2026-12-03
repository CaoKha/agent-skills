---
name: rephrase
description: "Rewrite a draft prompt in the precise terms a domain expert would use, so the agent that runs it picks the right method and knows when it is done. Rewrites only, never does the task. Use for /rephrase, \"rephrase this\", \"say it like an expert\", \"improve my prompt\", or when asked to rewrite or condense a prompt or an issue for an agent."
---

Rewrite the operator's draft prompt the way a senior practitioner would brief a colleague. An expert term helps when it points the agent at a known method, failure mode, or standard. A term that changes nothing the agent does is noise: leave it out. Don't do the task itself.

1. **Field.** Name the field and the expert who does this work (SRE, DBA, accessibility engineer, compiler engineer…). If the task spans two fields, name both.
2. **Ground it.** If the draft names code, files, a repo, an error, or a URL, read just enough to use the project's real names (files, symbols, commands) next to the expert terms. Never invent a name, number, or version. Put a `<placeholder>` where a fact is missing.
3. **Translate.** Replace each vague phrase with the precise term ("the page loads slowly" → "p95 time to first byte regressed"; "keep these two in sync" → "derive one from the other"; "it breaks sometimes" → "intermittent failure, suspect a race"). Name the method or standard when it changes what gets built or how it is checked (bisect, characterization test, idempotency key, WCAG 2.2 AA).
4. **Make it checkable.** State the deliverable and a done check in the expert's measurable terms. Name an anti-pattern only when an expert would see it as the obvious trap for this task.
5. **Stay faithful.** Keep the operator's goal, scope, and constraints. Add no requirements they did not ask for. Keep it about as long as the draft: a brief, not a spec.
6. **Ambiguity.** If the draft could mean two different problems, write it for the likely one and add a line asking the agent to confirm. If the choice changes the whole prompt, ask the operator instead.

Example. Draft: "the app is slow when lots of users use it, fix it". Rewrite:

```
Diagnose the latency regression in <service> under concurrent load. Reproduce with a load test at <N> RPS, profile it, and fix the measured bottleneck (usual suspects: N+1 queries, lock contention, connection-pool exhaustion). Don't optimize anything the profile doesn't implicate. Done when p95 latency at <N> RPS is under <target> ms, with before and after numbers.
```

Output:

- The rewritten prompt in one fenced code block, ready to paste: imperative voice, goal first.
- Below it, each expert term you used with its meaning in one plain sentence, so the operator can check it fits.
