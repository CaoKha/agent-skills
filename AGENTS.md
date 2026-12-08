# Personal instructions

Shared by every agent (Claude Code, pi). Adds to org policy and repo instructions. Never overrides them.

## Writing

- Write everything (chat, PRs, commits, review replies, lessons) in simple technical English. Be concise. Go straight to the point.

## Lessons

- In `~/.agents/lessons/<topic>.md`. Read only the files that match the task.
- This repo is public. Skills and lessons name nothing from work (org, repo, team, issue ID, label, path, symbol, email, machine): use placeholders (`acme/app`, `ABC-123`) or put the rule in `<topic>.local.md`, which git ignores.
- When I correct my preferences or workflow: save the rule to the narrowest file, add it to the index, tell me "lesson saved: <file>".

## Skills

- In `~/.agents/skills/<name>/SKILL.md`. Run `~/.agents/sync-skills.sh` after adding one.
- Propose a skill when a lesson is a repeatable multi-step procedure.

## Index

- `checks-and-tests.md`: when to run checks and tests; no CI watching after a push.
- `code.md`: code rules for any language, for writing, worker specs and reviews.
- `code.local.md`: work monorepo rules and names; read with `code.md`.
- `git-signing.local.md`: which signing key and email to commit with, per repo owner.
- `git-stacks.md`: fixing review comments in a stack, restacking, pushing to merged branches.
- `model-choice.md`: which models to use for subagents.
- `pull-requests.md`: PRs and commits: screenshots, assignee, no Claude attribution, review threads, public repos.
- `web-code-taste.md`: React, Tailwind and TanStack web code; read with `code.md`.
- `writing-lessons.md`: how to write lessons.
- `writing-skills.md`: how to write skill descriptions and bodies.
