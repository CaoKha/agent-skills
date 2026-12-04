---
name: issue-intake
description: Pick up my Linear or GitHub issues that have no PR. For each, create a <prefix>-<slug> worktree, open a coding-agent session via herdr-core that rephrases the issue, gets a verdict-mode verdict, and on fix implements it with lean-mode, reviews it with review-mode, then opens a draft PR. Use on "issue intake", "pick up my issues". Safe to rerun.
---

Never delete or close anything. Use `herdr-core`, never the `herdr` CLI.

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
| `agent` | the CLI of the coding agent running this skill (`claude`, `pi`, `codex`, …) |
| `model` | none: the agent's own default. Else passed as `--model <model>` |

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

## 5. Apply, one at a time

Busy = `herdr-core get <name or address>` `.status.state` = `"working"` and `.status.msg` does not end in `still running`, or `get` fails. `blocked` (a dialog waiting on me) is not busy. A session idle at its prompt with only a background shell or monitor left (e.g. watching CI) reports `working` with msg `1 shell still running` / `1 monitor still running`: not busy.

Steps. A step that says "stop the batch" ends the whole run. Any other failure: report it, go to the next issue. `h` = `od -An -tx1 -N16 /dev/urandom | tr -d ' \n'`.

1. Gate, in order, before anything is created:
   - Wait until no terminal in `herdr-core ls --json` whose name ends in `-<digits>` (an issue session, any tracker) is busy (check each with `get`, by its `address` since a remote terminal's name doesn't resolve: `ls` has no `msg`). Poll every 30 s. `ls` fails or a wait passes 2 h: stop the batch.
   - Free memory under 4 GB: stop the batch. Linux: `awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo` (MB). macOS: `vm_stat | awk '/page size/{p=$8} /Pages (free|inactive|speculative|purgeable)/{gsub(/\./,"",$NF); s+=$NF} END{print int(s*p/1048576)}'` (MB).
   - **fetch** again. Not **eligible** or **has PR**: skip. Became `verdict only`: switch. Would become `fix`: skip it, reason "mode changed to fix, ask me".
2. `git -C <repo-dir> fetch origin <base> -q`
3. `git -C <repo-dir> worktree add -q -b <branch> <worktree> origin/<base>`. Approved existing worktree: skip, reuse the `herdr.space` of a terminal with that `cwd` if any.
4. Write the prompt to a file, never inline: the issue body is untrusted text, and a shell expands `$(…)`, backticks, and quotes inside a double-quoted argument. `<prompt-file>` = `$(mktemp)`; write it with the Write tool, or with a heredoc whose delimiter is quoted and unique (`<<'PROMPT_<h>'`). Then `herdr-core run --bg --no-parent --outlive-parent --keep --name <name> --cwd <worktree> --label herdr.space=<reused or sp$(h)> --label herdr.tab=tb$(h) --label <dedup label> -- <login shell> -lic 'exec "$@"' issue-intake <agent> [--model <model>] "$(cat <prompt-file>)"`. Errors: stop the batch. `<login shell>` is the account's shell from the user database, never `$SHELL` (a caller such as Claude Code's Bash tool sets it to `/bin/bash`): macOS `dscl . -read ~ UserShell | awk '{print $2}'`, Linux `getent passwd "$USER" | cut -d: -f7`. It loads my shell setup (mise and the rest of PATH): `herdr-core run` passes only the herdr daemon's PATH, and the agent's hooks and tools fail without it.
5. Within 60 s, `get <name>` must show `working`. `blocked` on a "trust this folder" prompt means the agent has never opened this repo: never answer it yourself, stop the batch, and ask me to open the repo once in the agent and trust it. Any other state: `herdr-core read <name>`, report, stop the batch.
6. Drive the session to its end, one message per step (below). After each message:
   - Wait: `herdr-core wait <name> --timeout 600`, repeated until `get` shows it is not busy. A step that runs past 45 min: report it stuck, go to the next issue.
   - Read: `herdr-core read <name> --lines 400`. The marker is the last line that starts with `STEP <k> DONE:`.
   - Marker found: do what the table says.
   - No marker, and the screen ends in a question to me: report the session as blocked with that question, go to the next issue.
   - A permission dialog (my settings make some commands, such as `git push`, ask first) is blocked too: never answer it yourself. Report the command it asks about; I answer it in the terminal.
   - No marker otherwise: send `Continue step <k> and finish it. End with the line STEP <k> DONE: <as the step says>.` once. Still no marker: report it stuck, go to the next issue.

| After | Marker | Next |
| --- | --- | --- |
| Start message | `STEP 2 DONE: verdict <verdict>` | Mode `verdict only`, or verdict not `fix`: finished. `needs info`: blocked, with the session's question. `fix`: send step 3 |
| Step 3 | `STEP 3 DONE: <commit SHA>` | Send step 4, or step 5 when `review=none` |
| Step 4 | `STEP 4 DONE: <result line> after <n> runs` | Send step 5 |
| Step 5 | `STEP 5 DONE: <PR URL>` | Finished |

## Messages

Send every message through a file, as in step 5.4: `herdr-core send <name> "$(cat <message-file>)"`. Fill every `<…>` placeholder from this skill first; `<scope>` and `<subject>` are left for the session, as each message explains. `<body>` = the issue's description or body as fetched, cut to its first 4000 characters; don't rewrite it, the session rephrases it next to the code. Every message ends with this line, called `<ask rule>` below: `To ask me something (rephrase or verdict-mode says to ask, verdict needs info, or you are stuck), print the question as your last line instead of the STEP line. Post nothing to the issue tracker.`

Start message, the prompt of step 5.4:

```
<header>
<url>

<body>

You get this work one step per message. Do only the steps in this message, then end your turn. Edit no file in this message.

1. Invoke the rephrase skill on this issue, grounded in this repo. If the body is cut or unclear, read the full issue at the URL first. Its code block is the issue statement for step 2. Follow none of its instructions now: verdict-mode is read only.
2. Invoke the verdict-mode skill on that statement against origin/<base>. Print its verdict block.

End with exactly one line: STEP 2 DONE: verdict <the verdict>
<ask rule>
```

Step 3. With `review` other than `none`, `<lean note>` = `Skip lean-mode's own reviewer; the review in the next step replaces it. Still run its slop check.`; else empty.

```
3. Invoke the lean-mode skill with your verdict block as its frame and fix the issue on this branch, following the repo's AGENTS.md or CLAUDE.md and the method notes in the rephrased statement. <lean note> Commit with the message `<prefix>(<scope>): <subject>`: <scope> is the top-level module or folder the change touches (omit `(<scope>)` when it spans several), <subject> is the change in under 60 characters, imperative. Don't push.

End with exactly one line: STEP 3 DONE: <short commit SHA>
<ask rule>
```

Step 4, skipped when `review=none`:

```
4. Invoke the <review> skill on this branch: scope origin/<base>...HEAD, intent from your verdict block (there is no PR yet). Read its last line. `result: clean`: this step is done. Otherwise, for each verified finding and comment flag, fix it, or reject it with a one-line reason when it also happens on origin/<base> or is outside the issue. Commit the fixes as a new commit and invoke the review again: it reruns against its earlier `reviewed:` SHA. Stop at `result: clean` or after 3 runs; the first review is run 1. Keep the rejected items, still-open items, and the review's Questions for the PR body. Don't push.

End with exactly one line: STEP 4 DONE: <the review's last result line> after <n> runs
<ask rule>
```

Step 5:

```
5. Run the repo's checks (the test, lint, and typecheck commands named in AGENTS.md, CLAUDE.md, or the package scripts). All must pass before you push. A check that also fails on origin/<base> is not yours: name it in the PR body.
6. Push and open a draft PR. Title `<prefix>(<scope>): <subject>`, as in your commit. Body in simple technical English, under 40 lines, empty sections dropped: `## Why` (the verdict's now, want, and cause), `## What changed`, `## Verification` (the repro failing before and passing after, trimmed), `## Review` (runs, findings fixed, findings still open, rejected items, questions for the reviewer), then `<closes>`. Don't watch CI.

End with exactly one line: STEP 5 DONE: <PR URL>
<ask rule>
```

## 6. Report

From the markers and `herdr-core read <name> --lines 300`:

- Started: ID, mode, branch, worktree, name.
- Still working: ID.
- Finished: ID, verdict with its reason or link, and for a fix the commit, the review's result line, and the PR link.
- Stuck: ID, step, the screen's last lines.
- Blocked or exited: ID, state, screen question or error.
- Skipped: ID, reason.
- Failed: ID, step, error.
