---
name: formal-verification
description: >-
  Model-check a design with TLA+ and TLC under a memory cap. Write a small model of the code, check every reachable state, and report counterexamples in the code's own words. Use for races, retries, timeouts, locks, leases, queues, state machines, distributed protocols, "model-check this", "prove this invariant", or "can these steps happen in a bad order?".
---

# Formal verification

Goal: find out whether steps that interleave (workers, retries, lost messages, crashes) can break a promise the code makes. TLC checks every reachable state of a small model. It says nothing about per-input correctness of one function: use property tests or a code verifier for that.

## Run

`<dir>/scripts/tlc.sh [-config X.cfg] Spec.tla`, where `<dir>` is this skill's folder. Plain `java` or `tlc` has no memory cap and writes `states/` into the working tree. The wrapper caps memory at half the available RAM (`TLC_MEM_MB` overrides it, `TLC_WORKERS` sets workers, default min(cores, 4)); past the cap TLC spills to disk and runs slower.

Exit: 0 pass, 10 assumption, 11 deadlock, 12 invariant, 13 liveness, 150/151 spec/config parse error, 137 killed at the cap (raise `TLC_MEM_MB` or shrink the model), other: read the output.

## Modeling

- Take the promise from the code: the one whose break hurts users most and that tests rarely reach. Ask only what the code can't show.
- One model step is one atomic step in the code. A read and a later write are two actions unless a lock or transaction joins them; merging them hides the races you are looking for.
- Model the failures the code must survive: lost messages, timeouts, crashes, retries.
- Use the code's names and comment each action with its `file:function`, so a reader can check the model against the code.
- Start small (2–3 workers, 3 retries) and grow after a pass: the state count grows exponentially with each bound.
- Put `TypeOK` first: it catches modeling mistakes. Check invariants before liveness (`PROPERTY`, which needs fairness in `Spec`): liveness costs the most memory.
- Too slow or near the cap: shrink constants, add `CONSTRAINT` or `SYMMETRY` (safety only), or split the property. `-simulate num=10000 -depth 50` samples behaviors in little memory but proves nothing.

## Done when

- The property was seen failing: a constant in a second `.cfg` breaks the model the way the code could break (drop the guard, split the atomic step), and TLC exits 12 or 13. A check never seen failing proves nothing.
- Every violation is judged against the code: retell the trace as numbered steps in the code's words and replay each step in the code. A step the code can't take is a model error: fix the model and say what was wrong. Otherwise it is a bug: report the trace and the harm in one sentence. The counterexample is the finding, so don't weaken the property or the model to get a pass, and change product code only when asked.
- The report gives the property, bounds, assumptions, distinct state count, and what the model leaves out. A pass covers the model at those bounds, not the system.

## Keeping a model

When the model should outlive the task, keep the `.tla` and `.cfg` files next to the code, with a header: the run command, each action's `file:function`, the bounds, and the sync commit (the last commit at which the model was confirmed to match the code). The next change to that code can then tell whether the model is stale.

When covered code changed since the sync commit, diff it, including moved code and new writers of the guarded state. Update the model from the code before rerunning, not from the result, and change a property only with evidence that the promise changed on purpose. Rerun, mutation-check a pass, replay a failure. Report each check as in sync, updated, bug, or blocked, and move the sync commit only after confirming. Model updates go in their own commit.

## Example

`cd <dir>/example && ../scripts/tlc.sh Claim.tla` exits 0: an atomic compare-and-set claim, 3 distinct states. `../scripts/tlc.sh -config ClaimBroken.cfg Claim.tla` splits the claim and exits 12 on `AtMostOneOwner`:

1. Worker 2 reads that the job is free.
2. Worker 1 reads that the job is free.
3. Worker 1 writes itself as owner.
4. Worker 2 overwrites the owner from its stale read. Both report success.
