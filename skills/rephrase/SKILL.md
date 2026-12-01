---
name: rephrase
description: "Rewrite a draft prompt for an AI agent in the words an expert in its field would use. Use for /rephrase, or when asked to rewrite or condense a prompt or an issue for an agent."
---

Rewrite the operator's draft prompt the way a senior practitioner in its field would write it. Don't do the task itself.

1. Name the field and the expert who does this work professionally (SRE, DBA, accessibility engineer, compiler engineer…).
2. If the draft names code, files or a repo, read them, and use the project's own names for things alongside the expert terms.
3. Replace each vague phrase with the precise term for it ("the page loads slowly" → "p95 time to first byte"; "keep these two in sync" → "derive one from the other"). Name the method or standard the expert would use when it changes what gets built.
4. Keep the operator's goal, scope and constraints. Add no requirements they did not ask for. If the draft has no done check, add one that follows from its goal.
5. If the draft could mean two different problems, write it for the likely one and add a line asking the agent to confirm. If the choice changes the whole prompt, ask the operator instead.

Output:

- The rewritten prompt in one fenced code block, ready to paste. About as long as the draft, not a spec.
- Below it, each expert term you used, with its meaning in one plain sentence.
