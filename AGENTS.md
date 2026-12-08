# Personal instructions

Shared by every agent (Claude Code, pi). Adds to org policy and repo instructions. Never overrides them.

## Lessons

- Public lessons: `~/.agents/lessons/<topic>.md` (this repo, public).
- Private lessons: `~/.claude/lessons/<topic>.md` (this machine only). Anything that names work: org, repo, package, path, symbol, email.
- Read only the file that matches the task.
- When I correct my preferences or workflow: save the rule to the narrowest file, public or private, add it to the index, tell me "lesson saved: <file>".

## Skills

- In `~/.agents/skills/<name>/SKILL.md`. Run `~/.agents/sync-skills.sh` after adding one.
- Propose a skill when a lesson is a repeatable multi-step procedure.

## Index

Public, `~/.agents/lessons/`:

- `checks-and-tests.md`: when to run checks and tests; no CI watching after a push.
- `communication.md`: teaching style, tone, and conciseness in conversation.
- `git-stacks.md`: fixing review comments in a stack, restacking, pushing to merged branches.
- `model-choice.md`: which models to use for subagents.
- `pull-requests.md`: PR and commit message style, no Claude attribution, screenshots, assignee, no private repo details.
- `web-code-taste.md`: code taste rules for writing or reviewing web/ui code.
- `writing-lessons.md`: how to write lessons.
- `writing-skills.md`: how to write skill descriptions and bodies; nothing from work in this repo.

Private, `~/.claude/lessons/`:

- `code.md`: code rules for the work monorepo, for workers and reviews.
- `git-signing.md`: which signing key and email to commit with, per repo owner.
