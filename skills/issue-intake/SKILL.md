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

- Prefix by **type**, ignoring case: `Bug` → `fix`, `Feature`/`Improvement`/`enhancement` → `feat`, `Refactor` → `refactor`, `Docs`/`documentation` → `docs`, `Chore` → `chore`. None: pick from the title.
- Slug: 2–4 kebab-case words from the title.
- Branch `<prefix>/<slug>`, worktree `~/.herdr/worktrees/<repo name>/<prefix>-<slug>`.
- `<name>` = **name**.

## 3. Skip

- **fetch**, then **has PR**: "PR".
- `herdr-core ls --all --json --label <dedup label>` lists a terminal: "session".
- `git -C <repo-dir> worktree list` has a worktree or branch matching the title: "worktree <name>", unless I say use it. Unsure: "maybe started".
- Planned branch or path exists: "name taken".

## 4. Plan

Table: ID, title, branch, mode, action or skip reason. Mode `verdict only` if the issue has a `verdict-only` label, else `fix`. At most `max` new sessions. Wait for my confirm.

## 5. Apply, one at a time

Busy = `herdr-core get <name>` `.status.state` = `"working"` and `.status.msg` does not end in `still running`, or `get` fails. A session idle at its prompt with only a background shell or monitor left (e.g. watching CI) reports `working` with msg `1 shell still running` / `1 monitor still running`: not busy.

Steps (a failure: report, next issue). `h` = `od -An -tx1 -N16 /dev/urandom | tr -d ' \n'`.

1. `git -C <repo-dir> fetch origin <base> -q`
2. `git -C <repo-dir> worktree add -q -b <branch> <worktree> origin/<base>`. Approved existing worktree: skip, reuse the `herdr.space` of a terminal with that `cwd` if any.
3. Gate, in order:
   - Wait until no terminal in `herdr-core ls --json` whose name ends in `-<digits>` (an issue session, any tracker) is busy (check each with `get`: `ls` has no `msg`). Poll every 30 s. `ls` fails or a wait passes 2 h: stop the batch.
   - Free memory under 4 GB: stop the batch. Linux: `awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo` (MB). macOS: `vm_stat | awk '/page size/{p=$8} /Pages (free|inactive|speculative|purgeable)/{gsub(/\./,"",$NF); s+=$NF} END{print int(s*p/1048576)}'` (MB).
   - **fetch** again. Not **eligible** or **has PR**: skip. Became `verdict only`: switch. Would become `fix`: ask me first.
4. `herdr-core run --bg --no-parent --outlive-parent --keep --name <name> --cwd <worktree> --label herdr.space=<reused or sp$(h)> --label herdr.tab=tb$(h) --label <dedup label> -- <login shell> -lic 'exec "$@"' issue-intake <agent> [--model <model>] "<prompt>"`. Errors: stop the batch. `<login shell>` is the account's shell from the user database, never `$SHELL` (a caller such as Claude Code's Bash tool sets it to `/bin/bash`): macOS `dscl . -read ~ UserShell | awk '{print $2}'`, Linux `getent passwd "$USER" | cut -d: -f7`. It loads my shell setup (mise and the rest of PATH): `herdr-core run` passes only the herdr daemon's PATH, and the agent's hooks and tools fail without it.
5. Not busy within 60 s: `herdr-core read <name>`, report, stop the batch.

Prompt, with `<body>` = the issue's description or body as fetched, cut to its first 4000 characters. Don't rewrite it here: the session rephrases it next to the code.

```
<header>
<url>

<body>

1. Invoke the rephrase skill on this issue, grounded in this repo. If the body is cut or unclear, read the full issue at the URL first. Its prompt is the issue statement for step 2.
2. Invoke the verdict-mode skill on it against origin/<base>.
```

`verdict only` tail:

```
3. Stop after the verdict block. Change no code and post nothing to the issue tracker.
```

`fix` tail. Unless `review` is `none`, `<lean note>` = `Skip lean-mode's reviewer; <review> replaces it. Keep its slop check.` and `<review step>` = `Then invoke the <review> skill on this branch against origin/<base>. Fix every verified finding and accepted comment flag, amend, and rerun it. Stop after a run with no verified finding or blocker, or after 3 runs.` With `review=none`, both are empty and lean-mode's "Check the diff" step is the gate.

```
3. Verdict fix: invoke the lean-mode skill with the verdict block as its frame and fix it on this branch, following the repo's AGENTS.md or CLAUDE.md. <lean note> Commit. <review step> Don't push before the checks and the review are done.
4. Push and open a draft PR. Title `<prefix>(<scope>): <subject>`. Body in simple technical English, under 40 lines, empty sections dropped: `## Why` (the verdict's now, want, and cause), `## What changed`, `## Verification` (the repro failing before and passing after, trimmed), `## Review` (runs, findings fixed, findings still open), then `<closes>`. Don't watch CI: stop once the PR is open.
5. Any other verdict: change nothing, stop.
Post nothing to the issue tracker. Blocked, or verdict needs info: ask me here.
```

## 6. Report

State from `herdr-core get <name>`, answers from `herdr-core read <name> --lines 300`:

- Started: ID, mode, branch, worktree, name.
- Still working: ID.
- Finished (answer has a verdict block): ID, verdict, its reason or link, PR link, review findings still open.
- Blocked or exited: ID, state, screen question or error.
- Skipped: ID, reason.
- Failed: ID, step, error.
