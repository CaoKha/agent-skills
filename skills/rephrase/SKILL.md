---
name: rephrase
description: "Restate a draft prompt or issue in your own words: the operator's goal and the problem behind it, in the terms a domain expert would use, with a done check. Rewrites only, never does the task. Use for /rephrase, \"rephrase this\", \"in your own words\", \"sharpen this prompt\", or when asked to rewrite a prompt or an issue for an agent."
---

Restate in your own words what the operator's goal is and what problem they're trying to solve, in the precise terms a domain expert would use. Don't do the task.

- Swap each vague phrase for the precise term ("it breaks sometimes" → "intermittent failure"). Keep a term only if it changes what the agent does; drop titles and personas.
- Use the real names from the code, files, or error the draft mentions. Never invent one; write `<placeholder>` for a missing fact.
- Keep the goal and scope. Add no features.
- End with a done check that something other than the agent can confirm (a test, a spec, real data).
- If the draft could mean two problems, write it for the likely one and add a line asking to confirm. Never add a confirm line for something the draft states.

Print the restatement in one fenced code block. When the rephrase is one step of a longer prompt, go on to that prompt's next step in the same turn.
