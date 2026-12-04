---
name: rephrase
description: "Turn a draft prompt into a better one: deeper, not bigger, in the precise terms a domain expert would use, with an independent done check, so the agent that runs it picks the right method and source. Rewrites only, never does the task. Use for /rephrase, \"rephrase this\", \"sharpen this prompt\", \"say it like an expert\", \"improve my prompt\", or when asked to rewrite or condense a prompt or an issue for an agent."
---

Rewrite the operator's draft prompt the way a top practitioner would brief a colleague: the same goal, done more rigorously. Don't do the task inside the rewrite. When the rewrite is one step of a longer prompt, print it and go on to that prompt's next step in the same turn.

1. **Field.** Name the field and the expert who does this work (SRE, DBA, accessibility engineer, compiler engineer…). If the task spans two fields, name both.
2. **Ground it.** If the draft names code, files, a repo, an error, or a URL, read just enough to use the project's real names (files, symbols, commands). Never invent a name, number, or version. Put a `<placeholder>` where a fact is missing.
3. **Deepen.** Answer four questions before writing:
   - What would a top professional do here that the draft doesn't ask for?
   - What is the rawest material they would start from (source, logs, traces, real data, the spec) instead of summaries or someone's description?
   - Which methods and tools would they use?
   - What, other than the agent or the operator, would show the result is right (a test, a spec, a benchmark, a reference implementation, real data)?
4. **Translate.** Replace each vague phrase with the precise term ("the page loads slowly" → "p95 time to first byte regressed"; "keep these two in sync" → "derive one from the other"; "it breaks sometimes" → "intermittent failure, suspect a race"). Keep a term only if it changes what the agent does.
5. **Write the prompt** with the goal first, the raw material to start from, the method, and a done check that uses the independent proof from step 3. Have it tell the agent to prototype any choice an experiment can settle and recommend from what it observed. Leave product and preference choices to the operator.
6. **Deeper, not bigger.** Keep the goal, scope, and constraints. Add rigor to how the goal is reached, never new features or deliverables. Keep it a brief, not a spec.
7. **Ambiguity.** Never add a confirm line for something the draft already states. If the draft could mean two different problems, write it for the likely one and add a line asking the agent to confirm. If the choice changes the whole prompt, ask the operator instead.

Example. Draft: "the app is slow when lots of users use it, fix it". Rewrite:

```
Diagnose the latency regression in <service> under concurrent load. Start from production traces and the slow-query log, not dashboards. Reproduce with a load test at <N> RPS, profile it, and fix the measured bottleneck (usual suspects: N+1 queries, lock contention, connection-pool exhaustion). If more than one fix is plausible, prototype each under the same load test and keep the one the numbers favor. Don't optimize anything the profile doesn't implicate. Done when p95 latency at <N> RPS is under <target> ms in the load test, with before and after numbers.
```

Output:

- The rewritten prompt in one fenced code block, ready to paste, in imperative voice.
- **Deeper:** the four step-3 answers, one line each.
- **Terms:** each expert term you used with its meaning in one plain sentence, so the operator can check it fits.
