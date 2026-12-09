---
name: review-mode
description: 'Review a diff, PR, or stack. Rerun bug findings, check structure and safety facts, rate merge risk, and audit comments. Reports only. Use for /review-mode, "review mode", "review this PR/stack", or adversarial review.'
---

# Review mode

Report verified failures and what makes the change safe to merge. Open each cited `file:line` and mark unsupported claims `hypothesis`. Keep the user's tree read-only and post nothing to trackers. Record `git status --short` before review and remove only caches your checks created. `<dir>` holds this file.

## 1. Frame

- Scope: what the caller names, else the branch diff from its merge base with the default branch, including working and untracked files. A branch without a PR uses `HEAD` as its head, with intent from the verdict or commits.
- For a PR or stack, run `<dir>/scripts/stack.sh <top-pr>` for parent and head SHAs bottom-up. Scope each PR to `git diff <parent-sha>...<head-sha>` and its own description. Use `adversary-tree.sh <path> <head-sha>` for its tree.
- State intent from the request, commits, and each behavior promised in the PR description. Name the facts that make the change safe. With a verdict block, use its `want` and `done` for intent and its `safety` as the first fact.
- Rate each PR using the table. With a verdict block, take the higher of its `tier` and the actual diff's tier because the fix can outgrow the plan.

| Tier | When | Adversaries |
| --- | --- | --- |
| S | tier S in the table of `<dir>/../lean-mode/SKILL.md` | you, if you did not write or edit the change in this session; else one fresh agent |
| M | everything else | one fresh agent |
| L | a tier L trigger in the table of `<dir>/../lean-mode/SKILL.md`, or the user asks for multi-model | three fresh agents, models picked in section 2 |

## 2. Break

- Isolate repros: give each adversary its own tree with `<dir>/scripts/adversary-tree.sh <path> [<head-sha>]`: a PR's recorded head SHA, or no ref to copy uncommitted and untracked changes.
- Discover agents with `command -v claude codex pi`. Put your agent first. With all three installed, use their defaults. With two, use both defaults and the next model of your family. With only yours, use its family list. Take the first model for S/M and three for L.
- Family lists, in order:
  - Claude Code: `opus` at effort `xhigh`, `high`, `medium`.
  - Codex: `gpt-6.2-sol` at reasoning effort `xhigh`, `high`, `medium`.
  - pi: `opencode-go/deepseek-v4.1-flash`, `opencode-go/gpt-6-luna:xhigh`, `opencode-go/gpt-6-luna:max`.
- Run `<dir>/../lean-mode/scripts/free-mb.sh`. With tests, each adversary needs about 1.5 GB. Leave 2048 MB headroom: start at most (free MB − 2048) / 1536 at once, with a minimum of one. Start the rest as slots free and note it under **Dropped**. Recheck before the rejection judge. Below 3.5 GB, wait for a running adversary to finish.
- Start agents that fit together in the background. For your own agent, use the subagent tool. pi uses `subagent` with `agent: adversary` and explicit `model`. Claude Code uses Agent with `model` and `effort` for family models. For Codex use `codex exec`.
- For other agents use `claude -p`, `codex exec`, or `pi -p`. Omit model flags for defaults. For family models use `claude --model <m> --effort <e>`, `codex exec -m <m> -c model_reasoning_effort=<e>`, or `pi --provider opencode-go --model <m>`. Replace a failed launch with the next family model and note it under **Dropped**.
- Open each brief with `Read <dir>/adversary.md before anything else.` Give refs, PR number if any, intent, safety facts, and tree path. Use pointers so the reviewer reads the source directly. For S when reviewing yourself, follow the same adversary guide.

## 3. Verify

- Drop candidates missing `run` or `got`. Rerun every remaining command yourself and keep it only when the failure breaks intent on a reachable input (one that a caller, fixture, stored data, or a stated requirement can produce), or shows an unrequested behavior change (same input, different result at base and head). Give a one-line reason for each drop. Merge findings with one root cause and retain verified findings across all adversaries.
- Put `model only`, `not run`, failures on unreachable inputs or inputs outside the stated intent, and conflicts where required behavior breaks a safety or verdict claim under **Questions**.
- For a safety fact below level 4, try a cheap real-code script before marking it `unproven`.
- Preserve kept repros before removing the trees: copy them to `$TMPDIR/review-<reviewed-sha>/` and point `run` there. Remove your trees with `git worktree remove --force <path>`.

### Merge risk

Rate risk independently of findings. Take the highest rating per axis from any adversary. Lower a rating only with contradicting `file:line` evidence under **Cleared**. For self-review use the scale in `adversary.md`.

- `unknown` counts as `high`. Overall is the highest of damage, reach, and complexity. Raise it one level for `one-way`, capped at `high`.
- Any `unproven` safety fact sets overall to `high`.
- For `lower it`, give the smallest diff change that drops overall one level, or `none`.

### Rerun after fixes

When this session has a `reviewed:` line for the same scope, rerun earlier findings and keep any that still fail. Then self-review only `git diff <reviewed-sha> HEAD` against `adversary.md`. Get fresh adversaries again only after a shape change (type, state, or module boundary). Rate risk at the new head.

For rejected bug findings, give one fresh judge (section 2's first model, its own tree at `HEAD`) the findings, commands, and rejection reasons. Require `holds` or `overturned` per item with a supporting run. A base failure must reproduce at the merge base. A scope rejection holds when intent excludes the behavior or no caller, fixture, stored data, or stated requirement can produce the input. Restore overturned findings and record upheld rejections under **Cleared**.

### Stacks

- Judge every PR at its own head because it may land alone. Attribute a failure to the lowest PR that introduces it by rerunning at its parent, where it must pass.
- Run the build and tests at each head without green CI (`gh pr checks <n>`). A red head is a finding on that PR.
- Check the top once for failures caused by combining PRs.
- Record head SHA and verdict per PR. Use `FAIL` for verified wrong behavior, `PASS+NOTES` for test gaps, structure findings, comment flags, or questions only, and `PASS` otherwise. Rate risk separately. After a restack, keep a verdict only if the PR's `git patch-id` matches.

## 4. Structure

Skip with `bugs only`. Review each scope, including every PR in a stack, against `<dir>/../lean-mode/reviewer.md` in `structure only` mode. If you wrote or edited the change this session, use one fresh agent (section 2's first model, its own tree). Start the brief with `Read <dir>/../lean-mode/reviewer.md before anything else.` Give `structure only`, refs, intent, and tree path. No run required. On rerun, check each old finding at its `file:line` and keep it open until fixed or its rejection holds. Then review only the delta from the prior reviewed SHA.

## 5. Comments

Audit added or changed comments yourself. Match surrounding density and idiom. Flag comments that restate the code. If our own code needs explaining, suggest a rename, extraction, or type.

- Check what `eslint-disable`, `@ts-ignore`, `@ts-expect-error`, `# type: ignore`, and `nolint` suppress. Flag suppressions of correctness or safety checks.
- Trace claims such as `IMPORTANT` or `do not remove`. Flag unsupported claims and suggest a type, test, or lint to enforce them.

## 6. Others' review comments

When asked to triage PR or bot comments, judge them at the current tip. Use `fix` for a confirmed defect, `dismiss` with a reason for fixed, intended, or irrelevant items, and `ask` for novel, severe, or unclear items. When in doubt, ask.

## Reply

First line `reviewed: <HEAD SHA>`. A single branch or PR gets no stack table and no Stack section. For a stack, open with a table bottom-up: PR, head SHA, verdict, merge risk, finding count, structure count (not with `bugs only`). Then the sections below per PR, then a **Stack** section for combination findings.

- **Merge risk.** This block, each reason one sentence:

  ```
  risk: <low|medium|high> (damage <rating>, reach <rating>, complexity <rating>, <two-way|one-way>)
  - damage: <reason>
  - reach: <reason>
  - complexity: <reason>
  - reversibility: <reason>
  - lower it: <change, or none>
  ```

- **Intent.** The restatement.
- **Findings.** Most severe first. Each: title, `file:line`, the command, trimmed output, what the intent requires, which adversaries found it. Or `no verified findings`.
- **Structure.** Section 4's findings as `file:line: problem. fix.`, or `no structure findings`. Left out with `bugs only`.
- **Safety facts.** Each with its proof level (1 said, 2 cited `file:line`, 3 walked the failure and it can't reach, 4 ran real code, 5 reproduced in the running app) and the proof, or `unproven`.
- **Questions.** Questions from section 3 for the author. Exclude them from `result`.
- **Cleared.** Risks checked and ruled out, one line each.
- **Comments.** Deletion count and flags, one line each.
- **Dropped.** Per adversary, the count and why.
- **Before you merge.** The cheapest test or repro that catches the worst finding, with its path.

Last line: `result: clean` when every count is zero, else `result: <n> findings, <s> structure, <m> comment flags`, or with `bugs only` `result: <n> findings, <m> comment flags`. Callers stop or loop on it.
