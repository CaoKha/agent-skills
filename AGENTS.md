# Personal instructions

Shared by every agent (Claude Code, pi). Adds to org policy and repo instructions. Never overrides them.

## Writing

- Write everything (chat, PRs, commits, review replies, lessons) in simple technical English. Be concise. Go straight to the point.

## Lessons

- In `~/.agents/lessons/<topic>.md`. Read only the files that match the task.
- This repo is public. Skills and lessons name nothing from work (org, repo, team, issue ID, label, path, symbol, email, machine): use placeholders (`acme/app`, `ABC-123`) or put the rule in `<topic>.local.md`, which git ignores.
- When I state a rule for the future or correct how you work: save the rule to the narrowest file, add it to the index, tell me "lesson saved: <file>". Disagreeing with a suggestion is not a lesson.

## Skills

- In `~/.agents/skills/<name>/SKILL.md`. Run `~/.agents/sync-skills.sh` after adding one.
- Propose a skill when a lesson is a repeatable multi-step procedure.

## Index

- `git-stacks.md`: fixing review comments in a stack, restacking.
- `verifying-claims.md`: cite proof for claims before replying.
- `prs-and-commits.md`: PRs and commits: assignee, screenshots, no Claude attribution, review threads, public repos, pushing to merged branches.
- `writing-lessons.md`: how to write lessons.
- `writing-skills.md`: how to write skill descriptions and bodies.
