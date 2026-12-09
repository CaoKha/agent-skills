---
name: review-mode
description: 'Rigorous review of a PR, a stack of PRs, a branch, or a diff: fresh agents try to break it, only bug findings proven by a run survive, structure is checked against the lean-mode reviewer, the one fact each change is safe because of gets proven or marked unproven, merge risk gets rated on damage, reach, complexity, and reversibility, and comments get audited. A stack gets a verdict per PR. Reports, never fixes. A condensed merge of pstack interrogate, blast-radius, no-comments, and stack verification. Use for /review-mode, "review mode", "rigorous review", "review this PR/stack", "adversarial review", or "what could this break".'
---

# Review mode

Adversaries try to break the change. A bug finding survives only when a run proves it. Report, don't fix: edit nothing in the user's tree: note `git status --short` before you start and leave it the same at the end (delete caches your runs created). `<dir>` is the folder that holds this file. Do sections 1 to 5 in order.

## 1. Frame

- **Scope.** What the caller names. Otherwise the branch diff from its merge base with the default branch, through the working tree and untracked files. A branch with no PR takes the PR path's rules except `stack.sh`: its head SHA is `HEAD`, and its intent comes from the verdict block or the commits.
- **PR or stack.** Run `<dir>/scripts/stack.sh <top-pr>`. It fetches every head and prints the stack bottom-up, one PR per row with its parent and head SHAs. A single PR is a stack of one. Each PR is its own scope: `git diff <parent-sha>...<head-sha>`, with its own intent from its own description. Review in the PR's own tree (`adversary-tree.sh <path> <head-sha>`), never on the user's checkout.
- **Intent.** Restate in one to three sentences what the change must do, from the user's message, commits, and PR description. Every finding is judged against it and against each behavior the PR description states. Ask only when you can't infer it.
- **Safety facts.** Most risky-looking changes are safe because of one or two facts ("this only drops entries that are already dead"). Name them. If they hold, most risks clear at once.
- With a verdict-mode block in context, take the intent from its `want` and `done`, the first safety fact from its `safety`, and the tier from its `tier` as is. Otherwise use the table below.
- **Tier.** Per PR in a stack.

| Tier | When | Adversaries |
| --- | --- | --- |
| S | ≤ ~100 changed lines, none of the L triggers | you, if you did not write or edit the change in this session; else one fresh agent |
| M | everything else | one fresh agent |
| L | a tier L trigger in the table of `<dir>/../lean-mode/SKILL.md`, or the user asks for multi-model | three fresh agents, models picked in section 2 |

## 2. Break

- Give each adversary its own tree: `<dir>/scripts/adversary-tree.sh <path>` makes a detached worktree with the uncommitted and untracked changes copied in. Repros never touch the user's tree.
- Find the agents: `command -v claude codex pi`. Yours is the one running this skill.
- Pick the models, one adversary each, yours first:
  - All three installed: each agent's default model.
  - Two installed: each one's default model, then the next model of your family list.
  - Only yours: your family list.
- Tier S and M take the first model only. Tier L takes three.
- Family lists, in order:
  - Claude Code: `opus` at effort `xhigh`, `high`, `medium`.
  - Codex: `gpt-6.2-sol` at reasoning effort `xhigh`, `high`, `medium`.
  - pi: `opencode-go/deepseek-v4.1-flash`, `opencode-go/gpt-6-luna:xhigh`, `opencode-go/gpt-6-luna:max`.
- Memory: each adversary takes about 1.5 GB with its test runs. Run `<dir>/scripts/free-mb.sh` and start at most (free MB − 2048) / 1536 adversaries at once, and at least one. Start each of the rest when an earlier one finishes, and say so under **Dropped**. Check again before the rerun's rejection judge; it waits for a running adversary to finish if free memory is under 3.5 GB.
- Spawn the adversaries that fit in one message, in the background, each started in its own tree:
  - On your agent, use its subagent tool. pi: `subagent` with `agent: adversary` and an explicit `model`. Claude Code: the Agent tool, with `model` and `effort` for a family-list model. Codex has none: use `codex exec`.
  - On another agent, run its CLI non-interactively: `claude -p`, `codex exec`, `pi -p`. A default model takes no model flag. A family-list model takes `claude --model <m> --effort <e>`, `codex exec -m <m> -c model_reasoning_effort=<e>`, or `pi --provider opencode-go --model <m>`.
- An agent that fails to start (auth, quota): replace it with the next model of your family list, and say so under **Dropped**.
- Brief, nothing more: first line `Read <dir>/adversary.md before anything else.`, then the scope as refs and the PR number when there is one, the intent, the safety facts, and the worktree path. Don't paste the diff or file contents.
- Tier S without a subagent: follow `adversary.md` yourself.

## 3. Verify

- Drop any finding without a `run` command and its `got` output: it was not proven. Comment flags are a separate list and need no run. A `model only` race and a `not run` tool go under **Questions**.
- Rerun each finding's command yourself. Keep it when the output shows the failure and the failure breaks the intent. Drop the rest with a one-line reason.
- These are questions for the author, not findings: list them under **Questions**. A failure the intent itself asks for that breaks only a stated safety fact or the verdict's claim. A result on an input the intent says nothing about (future-dated data when the intent covers past data, say).
- Merge findings that share a root cause. Keep every verified finding from every adversary: they find different failures, so don't pick one list.
- Before removing adversary worktrees, copy each kept finding's repro files to `$TMPDIR/review-<reviewed-sha>/` and point its `run` line there, so a rerun can execute it.
- Check each safety fact's proof level. Below level 4, try the cheapest script that calls the real code before you mark it `unproven`.

### Merge risk

Rate it apart from the findings: a change with no findings can still be risky to merge.

- Per axis (damage, reach, complexity, reversibility), take the highest rating any adversary gave, with its reason. Lower one only by citing the `file:line` that contradicts its reason, and say so under **Cleared**. When you rate it yourself (tier S, no adversary), use the scale in `adversary.md`.
- `unknown` on any axis counts as `high`.
- Overall = the highest of damage, reach, and complexity. `one-way` raises it one level, up to `high`.
- An `unproven` safety fact makes overall `high`: the change is safe because of a fact nobody showed.
- `lower it`: the smallest change to the diff that would drop overall one level (a flag, a split, a test that proves the safety fact, an expand-then-contract migration), or `none`.

### Rerun after fixes

Rerun mode applies when your earlier reply in this session has a `reviewed:` line for this scope. Otherwise do a full review. Don't start over. Rerun each earlier finding's command: it must pass now. Then review only `git diff <reviewed-sha> HEAD` (the SHA from your last reply's `reviewed:` line), yourself, against `adversary.md`. Spawn fresh adversaries again only when a fix changed the shape (a new type, state, or module boundary). Rate merge risk again at the new `HEAD`: a fix that proves a safety fact or applies `lower it` changes it.

When the caller rejects earlier bug findings with reasons, spawn one fresh agent (section 2, first model, its own tree at `HEAD`) to judge them: the brief gives each finding with its `run` command and the rejection reason, and asks for `holds` or `overturned` per item, with the run that shows it. A reason that the failure also happens on the base holds only when the command fails at the merge base too. A reason that it is outside the intent holds only when the intent doesn't cover the failing behavior. An overturned rejection is a finding again. List the rejections that held under **Cleared**.

### Stacks

- Each PR must hold on its own, because it can land without the ones above it. A break in one PR that a later PR fixes is still a finding on the lower PR.
- Attribute each bug finding to the lowest PR that introduces it: rerun its command at that PR's parent SHA. Passing there means this PR introduced it.
- Run the project's build and tests at each head that lacks green CI (`gh pr checks <n>`). A red head is a finding on that PR.
- Once, against the top of the stack: look for breakage that only the combination causes, such as two PRs that each change one side of a contract.
- Verdict per PR: `FAIL` with any verified finding that shows wrong behavior. `PASS+NOTES` when the only findings are test gaps (the code is right but a test wouldn't catch a break), or there are only structure findings, comment flags or questions. Else `PASS`. The verdict covers findings; merge risk is rated per PR beside it. Record the head SHA each verdict covers. After a restack, a verdict still holds only if `git patch-id` of the PR's diff is unchanged.

## 4. Structure

Skip this section when the caller says `bugs only`. Otherwise review the scope against `<dir>/../lean-mode/reviewer.md` in its `structure only` mode, every PR of a stack. Do it yourself when you did not write or edit the change in this session; otherwise spawn one fresh agent as in section 2 (first model, its own tree), with first line `Read <dir>/../lean-mode/reviewer.md before anything else.`, then `structure only`, every PR's scope as refs, the intent, and the tree path. Structure findings need no run. In rerun mode, first check each earlier structure finding at its `file:line`: it stays open until fixed, or until you judge the caller's rejection reason holds. Then review only `git diff <reviewed-sha> HEAD`, as section 3's rerun does.

## 5. Comments

Audit the comments the scope adds or changes yourself; adversaries don't. Keep only: license headers, public API doc comments, behavior forced by code we can't change (vendor, platform, protocol), issue or RFC links for a constraint code can't express, and `prettier-ignore`. Flag everything else.

- A comment explaining our own surprising code: flag the symbol `MUST KILL` with the rename, extract, or type that makes the comment unnecessary.
- `eslint-disable`, `@ts-ignore`, `@ts-expect-error`, `# type: ignore`, `nolint`: look up the rule. If it guards correctness or safety, flag `MUST KILL`. Style-only rules pass.
- `IMPORTANT`, `do not remove`, `fine for now`, long justifications: trace the claim in code. Unproven today means flag it, and offer a type, test, or lint that enforces the claim instead.

## 6. Others' review comments

When asked to triage PR or bot comments, judge each against the current tip, not the commit it was written on: `fix` (correctness, security, privacy, data, auth, billing, migration, race, or shipped behavior, confirmed now), `dismiss` (already fixed at tip, restates an intended change, or noise; give the reason), or `ask` (novel, severe, or ambiguous). When in doubt, ask.

## Token rules

- Pointers over content: refs and paths in briefs, never pasted code.
- Trim every pasted output to the lines that show the failure.
- Adversaries and bug findings: no style, naming, or formatting findings.
- Remove the adversary worktrees at the end (`git worktree remove --force <path>`).

## Reply

No preamble. First line `reviewed: <HEAD SHA>`. A single branch or PR gets no stack table and no Stack section. For a stack, open with a table bottom-up: PR, head SHA, verdict, merge risk, finding count, structure count (not with `bugs only`). Then the sections below per PR, then a **Stack** section for combination findings.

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
- **Questions.** Conflicts between the intent and a safety fact or the verdict, for the author to decide. They don't count in `result`.
- **Cleared.** Risks checked and ruled out, one line each.
- **Comments.** Deletion count and `MUST KILL` flags, one line each.
- **Dropped.** Per adversary, the count and why.
- **Before you merge.** The cheapest test or repro that catches the worst finding, with its path.

Last line: `result: clean` when every count is zero, else `result: <n> findings, <s> structure, <m> comment flags`, or with `bugs only` `result: <n> findings, <m> comment flags`. Callers stop or loop on it.
