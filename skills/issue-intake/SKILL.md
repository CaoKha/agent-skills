---
name: issue-intake
description: Pick up assigned Linear or GitHub issues without a PR. Start or resume herdr-core sessions for verdict, fix, review, and draft PR. Use on "issue intake" or "pick up my issues". Safe to rerun.
---

Use `herdr-core`, never the `herdr` CLI. Never delete or close anything, answer a terminal dialog, or post to an issue tracker. `<dir>` holds this file. `intake` = `<dir>/scripts/intake.sh`.

## Parameters

Read `key=value` arguments. Ask once for all missing required values.

| Key | Default |
| --- | --- |
| `tracker` | `linear` when `team` is given, else `github` |
| `repo` | required: GitHub `owner/name` of the code (and of the issues, for GitHub) |
| `team` | required for Linear: team name |
| `status` | Linear: `In Progress`. GitHub: none, or a label that marks the issue as started |
| `assignee` | `me` (GitHub: `@me`) |
| `verdict-only` | none: comma-separated labels that make an issue `verdict only` |
| `review` | `review-mode`. Another skill name to use that instead, `none` for lean-mode's own gate only |
| `max` | `5` new sessions per run |
| `parallel` | `2` issue sessions working at once, across all runs |
| `agent` | the CLI of the coding agent running this skill (`claude`, `pi`, `codex`, …) |
| `model` | none: the agent's own default |
| `effort` | none: the agent's own default. Set it, not extra wording, to make sessions work harder or cheaper |

## Tracker operations

| Operation | Linear | GitHub |
| --- | --- | --- |
| **list** | `list_issues`: `assignee`, `team`, `state: "started"` (or `<status>` if not a started state), fields `title, description, url, status, labels`. Follow `cursor`. Keep `status` = `<status>`. | `gh issue list -R <repo> --assignee <assignee> --state open --limit 200 --json number,title,body,url,labels,issueType`, plus `--label <status>` when set. |
| **fetch** | `get_issue <ID>`, fields `status, labels, attachments` | `gh issue view <n> -R <repo> --json state,labels,closedByPullRequestsReferences` |
| **eligible** | `status` = `<status>` | `state` = `OPEN`, and has the `<status>` label when set |
| **has PR** | `attachments` has `github.com/.+/pull/` | `closedByPullRequestsReferences` is not empty |
| **type** | the Type label | `issueType.name`, else the labels |
| **ID** | `ABC-123` | `#123` |
| **name** | lowercase ID: `abc-123` | `<repo name>-<n>`, lowercase, other characters → `-`, at most 32 |
| **dedup label** | `linear=<ID>` | `github=<repo>#<n>` |
| **header** | `Linear <ID>: <title>` | `GitHub <repo>#<n>: <title>` |
| **closes** | `Fixes <ID>` | `Fixes #<n>` |

## Plan before launch

- **List** issues. Find `<repo-dir>` from a cwd in `herdr-core ls --json` whose `git -C <cwd> remote get-url origin` contains `<repo>`. For renamed or transferred repositories, match `gh repo view --json nameWithOwner` there. Try the current directory too. Use `git -C <cwd> rev-parse --path-format=absolute --git-common-dir` minus `/.git`. Ask for the path if none match.
- Set `<base>` from `git -C <repo-dir> symbolic-ref --short refs/remotes/origin/HEAD` without `origin/`, or use `main`.
- Prefix by **type** (case-insensitive): Bug → `fix`, Feature/Improvement/enhancement → `feat`, Performance/perf → `perf`, Refactor → `refactor`, Docs/documentation → `docs`, Chore → `chore`. Infer from the title if absent. Keep the prefix through verdict, commit, and PR title.
- Slug the title to 2–4 kebab-case words. Branch `<prefix>/<slug>`, worktree `~/.herdr/worktrees/<repo name>/<prefix>-<slug>`. Use tracker **name** for `<name>`.
- Skip **has PR** after **fetch** (reason "PR"), existing `herdr-core ls --all --json --label <dedup label>` sessions ("session"), and matches in `git -C <repo-dir> worktree list` by slug, tracker name, or ID ("worktree <name>") unless approved for reuse. Skip partial slug matches ("maybe started") and occupied planned names ("name taken").
- Show a table: ID, title, branch, mode, action or skip reason. Mode is `verdict only` for a matching label, else `fix`. Cap new sessions at `max`. Wait for confirmation, including any reuse.

## Launch and drive

Set `<run>` once to `run-$(date +%Y%m%d-%H%M)`. Give each `intake` call a 10 min Bash timeout. Keep at most `parallel` active sessions for this run, excluding sessions waiting on CI because they use no agent memory. On intake exit 2, stop launching and drive started sessions to an end.

**Launch** when a slot is open:

1. Set `<deadline>` once per issue to now + 2 h in epoch seconds. Run `intake gate <parallel> <deadline>` to limit busy sessions across runs and leave at least 6 GB free for reviewers. On exit 3, drive active sessions and retry.
2. **Fetch** again after the wait because eligibility can change. Skip if no longer **eligible** or **has PR**. Switch to `verdict only` if newly labeled. Skip a change to `fix` with "mode changed to fix, ask me".
3. With the Write tool, write the unchanged description or body to `<body-file>` = `$TMPDIR/intake-<name>.md`. Keep untrusted tracker text out of shell commands. Write `<config>` = `$TMPDIR/intake-<name>.json` with `repo`, `repo_dir`, `base`, `branch`, `worktree`, `name`, `dedup` (**dedup label**), `id` (**ID**), `header`, `url`, `closes`, `prefix`, `mode` (`fix` or `verdict only`), `review`, `run`.
4. Run `intake launch [--reuse] <config> <body-file> -- <agent> <flags>`. Use `--reuse` only with approval. Claude flags: `--model <m> --effort <e>`. Codex: `-m <m> -c model_reasoning_effort=<e>`. pi: `--model <m> --thinking <e>`. Omit unset flags. On exit 2 with a trust prompt, ask the owner to open and trust the repo in that agent.

**Drive** each unfinished session, including CI waits, with `intake next <worktree> <max>` (`540` when one is active, otherwise `120`).

| Exit | Meaning | Do |
| --- | --- | --- |
| 0 | ended: finished, with its outcome on the last line | nothing more for this session |
| 3 | still working, waiting on CI, or holding for an overlapping fix of this run | go to the next session |
| 4 | stuck: past its time limit, or idle with no marker after one nudge | report it as stuck, with the output |
| 5 | a dialog is waiting in its terminal | report it as blocked. For a permission dialog (my settings ask before some commands, such as `git push`), name the command. Never answer it yourself; I answer it in the terminal |
| 7 | the agent exited | report it, with the output |
| 9 | a question for me: `needs info`, the session asked, or two overlapping PRs to pick from | report it as blocked with the question |
| 1 | failed (a `git` reset, `gh`, or the PR doesn't match what the session claimed) | report it, with the output |

Write the owner's answer verbatim with the Write tool and run `intake answer <worktree> <file>`, then resume driving. A `needs info` answer goes back to the session, which reruns the verdict with it: approve a tier L plan, give the missing fact, or say not to fix. For overlapping PRs, the answer names the branch to stack on.

Read `<worktree>/.issue-intake/` to diagnose sessions. The script owns `config.json`, `state`, and `msg-<k>.md`; the worker writes `verdict.md`, `step-<k>`, `question`, and `problems`. Never edit them by hand: record answers through `intake answer`. The driver uses verdict `files:` to hold for overlapping same-run fixes, stack on one open PR, or note overlaps without a PR. It verifies the draft PR marker, polls CI, sends at most two CI fix rounds, and logs ended or blocked issues to `~/.local/state/issue-intake/outcomes.jsonl`.

Templates in `<dir>/scripts/messages/`: `start.md` (step 2), `reverdict.md` (step 2 again after a `needs info` answer), `fix.md` and its `review.md` bullet (step 3), `cifix.md` (step 4), and the shared `ask-rule.md`. After editing templates, run the repo's `tests/run.sh`.

## Report

Run `intake report <repo-dir> <run>`. For stuck or exited sessions add `herdr-core read <name> --lines 40`. Get the PR's `risk:` line with `gh pr view <PR> --json body`.

- Started: ID, mode, branch, worktree, session name.
- Working: ID.
- Finished: ID, verdict and reason or link. For fixes include review result, merge risk, PR link, CI status, failed checks if any, and fix rounds. Sort fixes by descending risk.
- Stuck, exited, failed: ID, state, last output lines.
- Blocked: ID and question or dialog. Ask for question answers here so `intake answer` records them. The owner handles dialogs in the terminal.
- Skipped: ID and reason.
- Problems: include each `problems` line and issue ID so workflow or environment failures can be addressed.

For 20 or more issues, end with one line from `intake stats` giving the shares of PRs with first-pass CI, clean agent review, and changes requested by a reviewer, plus the median minutes per step.
