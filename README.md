# agent-skills

My user-scope agent skills, shared by Claude Code and pi.

- `skills/`: one folder per skill (`SKILL.md` plus any supporting files). Pi reads `~/.agents/skills/` directly.
- `sync-skills.sh`: links each skill into `~/.claude/skills/` and removes pi links that would load a skill twice.
- `claude-skip.txt`: skills kept out of Claude Code (pi-only skills, built-in name clashes). Pi still loads them.

## Skills

| Skill | Does |
| --- | --- |
| `issue-intake` | Picks up my Linear or GitHub issues with no PR and runs one agent session per issue through the flow below. |
| `rephrase` | Rewrites a prompt or issue deeper, in expert terms, with an independent done check. |
| `verdict-mode` | Decides fix, don't fix, already fixed, in progress, or needs info, with a repro or trace, and recommends the smallest fix. |
| `lean-mode` | Implements with shape first, smallest diff, a scripted slop check, and proof from a real run. |
| `review-mode` | Rigorous review of a diff, PR, or stack: adversaries must prove each finding by a run. Reports, never fixes. |
| `pstack-herdr` | Runs pstack seats as agents in herdr-core terminals. |

## Issue flow

```
issue-intake → rephrase → verdict-mode ─ not fix → stop
                                     └─ fix → lean-mode → review-mode (fix, rerun ≤ 3) → draft PR
```

Each step hands the next a compact artifact instead of a re-derivation: the rephrased issue, then the verdict block (goal, plan, done check, tier, safety fact), which lean-mode takes as its frame and review-mode as its intent. One session runs the whole chain, so the fix reuses the code the verdict already read. Skills load only when the flow reaches them: a "don't fix" never loads lean-mode or review-mode.

The bar is pstack's (cursor/plugins): a verdict backed by a repro or trace, root-cause fixes, findings proven by a run, proof from the real thing. Its multi-model panels and delegation run only where a tier calls for them.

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
