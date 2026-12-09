---
name: issue-intake
description: Pick up my Linear or GitHub issues that have no PR. For each, create a <prefix>-<slug> worktree, open a coding-agent session via herdr-core that gets a verdict-mode verdict, and on fix implements it with lean-mode, reviews it with review-mode, then opens a draft PR. Use on "issue intake", "pick up my issues". Safe to rerun.
---

Never delete or close anything. Use `herdr-core`, never the `herdr` CLI. `<dir>` is the folder that holds this file; `intake` = `<dir>/scripts/intake.sh`.

## 0. Parameters

From the arguments as `key=value`, else the default. Ask once, all together, for a required value that is missing.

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

Examples: `/issue-intake team=Platform repo=acme/app verdict-only=needs-human review=none`, `/issue-intake repo=owner/name status=in-progress`.

GitHub Issues has no workflow state, so `status` there is a label filter on open issues.

## Tracker operations

Every step below calls these by name.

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

## Session state

`intake` keeps each session's state in `<worktree>/.issue-intake/`, which git ignores: `config.json` (what you wrote at launch), `state` (where the session is), `msg-<k>.md` (each message sent), and what the session writes: `verdict.md`, `step-<k>` markers, `question`, `problems`. Read them to explain a session; never edit them by hand.

## 1. Collect

- **list**.
- `<repo-dir>`: a `cwd` from `herdr-core ls --json` whose `git -C <cwd> remote get-url origin` contains `<repo>`, or, when the remote names another owner or name (a renamed or transferred repo), whose `gh repo view --json nameWithOwner` run in `<cwd>` returns `<repo>`; else the current directory if it matches; take `git -C <cwd> rev-parse --path-format=absolute --git-common-dir`, minus `/.git`. None: ask me for the path.
- `<base>`: `git -C <repo-dir> symbolic-ref --short refs/remotes/origin/HEAD`, minus `origin/`; else `main`.

## 2. Name

- Prefix by **type**, ignoring case: `Bug` → `fix`, `Feature`/`Improvement`/`enhancement` → `feat`, `Performance`/`perf` → `perf`, `Refactor` → `refactor`, `Docs`/`documentation` → `docs`, `Chore` → `chore`. None: pick from the title. The prefix stays fixed for the branch, commit, and PR title, even if the verdict's `type` differs.
- Slug: 2–4 kebab-case words from the title.
- Branch `<prefix>/<slug>`, worktree `~/.herdr/worktrees/<repo name>/<prefix>-<slug>`.
- `<name>` = **name**.

## 3. Skip

- **fetch**, then **has PR**: "PR".
- `herdr-core ls --all --json --label <dedup label>` lists a terminal: "session".
- `git -C <repo-dir> worktree list` has a worktree or branch whose name contains the slug, the issue's **name**, or its ID: "worktree <name>", unless I say use it. A name that shares only some of the slug's words: "maybe started".
- Planned branch or path exists: "name taken".

## 4. Plan

Table: ID, title, branch, mode, action or skip reason. List "maybe started" issues as skipped; at confirm I can say use them. Mode `verdict only` if the issue has a `verdict-only` label, else `fix`. At most `max` new sessions. Wait for my confirm.


## 5. Apply

`<run>` = `run-$(date +%Y%m%d-%H%M)`, set once per run. Keep up to `parallel` of this run's sessions active (started and not ended). A session whose `next` says `working: CI running` is not active: it uses no memory. An `intake` exit of 2 means "stop the batch": start nothing new, drive the active sessions to an end, then report. Give every `intake` call a Bash timeout of 10 min.

Loop until no issue is left to start and no session is active:

1. **Start** the next issue while fewer than `parallel` sessions are active and the batch has not stopped:
   1. Gate. Set `<deadline>` = now + 2 h in epoch seconds, once per issue. Then `intake gate <parallel> <deadline>`. It passes when fewer than `parallel` issue sessions (from any run) are busy and free memory is at least 6 GB, which leaves room for their review agents. Exit 3: drive the active sessions (step 2), then call it again.
   2. **fetch** again. Not **eligible**, or **has PR**: skip it. Became `verdict only`: switch to it. Would become `fix`: skip it with reason "mode changed to fix, ask me".
   3. With the Write tool, never through the shell (the issue body is untrusted text), write `<body-file>` = `$TMPDIR/intake-<name>.md`, the issue's description or body as fetched, unchanged, and `<config>` = `$TMPDIR/intake-<name>.json`, one JSON object: `repo`, `repo_dir`, `base`, `branch`, `worktree`, `name`, `dedup` (the **dedup label**), `id` (**ID**), `header`, `url`, `closes`, `prefix`, `mode` (`fix` or `verdict only`), `review`, `run`.
   4. `intake launch [--reuse] <config> <body-file> -- <agent> <flags>`, with `<flags>` from `model` and `effort`: Claude `--model <m> --effort <e>`, Codex `-m <m> -c model_reasoning_effort=<e>`, pi `--model <m> --thinking <e>`; leave out what is unset. Pass `--reuse` for an existing worktree I approved. Exit 2 with a "trust this folder" prompt on screen means the agent has never opened this repo: never answer that prompt yourself; ask me to open the repo once in the agent and trust it.
2. **Drive** each active session in turn with `intake next <worktree> <max>`, `<max>` = `540` with one active session, else `120`. It moves the session as far as it can, then says why it stopped:

| Exit | Meaning | Do |
| --- | --- | --- |
| 0 | ended: finished, with its outcome on the last line | nothing more for this session |
| 3 | still working, waiting on CI, or holding for an overlapping fix of this run | go to the next session |
| 4 | stuck: past its time limit, or idle with no marker after one nudge | report it as stuck, with the output |
| 5 | a dialog is waiting in its terminal | report it as blocked. For a permission dialog (my settings ask before some commands, such as `git push`), name the command. Never answer it yourself; I answer it in the terminal |
| 7 | the agent exited | report it, with the output |
| 9 | a question for me: `needs info`, the session asked, or two overlapping PRs to pick from | report it as blocked with the question |
| 1 | failed (a `git` reset, `gh`, or the PR doesn't match what the session claimed) | report it, with the output |

When I answer a question, write my answer word for word to a file with the Write tool, run `intake answer <worktree> <file>`, and drive the session again. A `needs info` answer approves the fix; for overlapping PRs, the answer is the branch to stack on.

What `next` does, so you can explain a session: after the verdict it compares the verdict's `files:` with the other issue-intake worktrees of the repo. It holds behind an overlapping fix still running in this run, stacks on one overlapping open PR, and notes an overlapping fix that has no PR yet. It then sends step 3, checks the PR against the session's marker instead of trusting it, waits on CI, and sends CI failures back as step 4, at most twice. It logs every ended or blocked issue to `~/.local/state/issue-intake/outcomes.jsonl`.

The messages are in `<dir>/scripts/messages/`: `start.md` (step 2, the verdict), `fix.md` (step 3, fix to draft PR) with `review.md` (its review bullet), `cifix.md` (step 4), and `ask-rule.md`, which ends each one. `intake` fills them; change a message there, then run `~/.agents/tests/run.sh`.

## 6. Report

`intake report <repo-dir> <run>` prints one JSON line per session of this run: its state, verdict and reason, PR, review result, CI, question, and problems. Add `herdr-core read <name> --lines 40` for stuck and exited sessions, and the `risk:` line from each PR body (`gh pr view <PR> --json body`).

- Started: ID, mode, branch, worktree, name.
- Still working: ID.
- Finished: ID, verdict with its reason or link, and for a fix the review's result line, the overall merge risk, the PR link, and CI (pass, failing with the checks, or pending, and the fix rounds it took). Order finished fixes by merge risk, highest first.
- Stuck, exited, or failed: ID, state, the output's last lines.
- Blocked: ID, the question or dialog. Ask me to answer here, not in the session's terminal, so `intake answer` records it.
- Skipped: ID, reason.
- Problems: every line of each session's `problems`, with its ID. They point at what to fix in this flow or the machine.

End with one line from `intake stats` when it has 20 issues or more: the share of PRs whose CI passed first time, that the review left clean, and that a reviewer sent back. These say which parts of the flow pay off.
