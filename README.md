# agent-skills

My user-scope agent skills, shared by Claude Code and pi.

- `skills/`: one folder per skill (`SKILL.md` plus any supporting files). Pi reads `~/.agents/skills/` directly.
- `sync-skills.sh`: links each skill into `~/.claude/skills/` and removes pi links that would load a skill twice.
- `claude-skip.txt`: skills kept out of Claude Code (built-in name clashes, GSD-only skills). Pi still loads them.

## Set up a new machine

```sh
git clone git@github.com:CaoKha/agent-skills.git ~/.agents
~/.agents/sync-skills.sh
```

If `~/.agents` already exists, move it aside first, clone, then copy back any skills you want to keep.

## Day to day

- Add or edit a skill in `~/.agents/skills/<name>/SKILL.md`, then run `sync-skills.sh`.
- On other machines: `git -C ~/.agents pull && ~/.agents/sync-skills.sh`.
- Restart Claude Code and pi to pick up new skills.
