# agent-skills

My user-scope agent skills, shared by Claude Code and pi.

- `AGENTS.md`: global instructions and the lesson index. Pi reads it through a link at `~/.pi/agent/AGENTS.md`; Claude Code imports it from `~/.claude/CLAUDE.md`.
- `lessons/`: one rule file per topic, saved when I correct an agent. Rules that name anything from work go in `*.local.md`, which git ignores.
- `skills/`: one folder per skill (`SKILL.md` plus any supporting files). Pi reads `~/.agents/skills/` directly.
- `sync-skills.sh`: links `AGENTS.md` into pi, links each skill into `~/.claude/skills/`, and removes pi links that would load a skill twice.
- `claude-skip.txt`: skills kept out of Claude Code (pi-only skills, built-in name clashes). Pi still loads them.

## Skills

| Skill | Does |
| --- | --- |
| `issue-intake` | Picks up my Linear or GitHub issues with no PR and runs one agent session per issue through the flow below. |
| `rephrase` | Restates a prompt or issue in its own words, in expert terms, with a done check. |
| `verdict-mode` | Decides fix, don't fix, already fixed, in progress, or needs info, with a repro or trace, and recommends the smallest fix. |
| `feature-mode` | Shapes a new feature before code: trace, settle forks, pick one of two shapes, and cut it into slices with checks. |
| `lean-mode` | Implements with shape first, smallest diff, a scripted slop check, and proof from a real run. |
| `review-mode` | Rigorous review of a diff, PR, or stack: adversaries must prove each finding by a run. Reports, never fixes. |
| `pstack-herdr` | Runs pstack seats as agents in herdr-core terminals. |
| `formal-verification` | Model-checks a design with TLA+ and TLC under a memory cap. Inspired by pstack's create- and maintain-formal-verification-skill. |

## Issue flow

```
issue-intake → verdict-mode ─ not fix → stop
                          └─ fix → lean-mode → review-mode (fix, rerun ≤ 3) → draft PR
```

Each step hands the next a compact artifact instead of a re-derivation: the verdict block (goal, plan, done check, tier, safety fact), which lean-mode takes as its frame and review-mode as its intent. One session runs the whole chain, so the fix reuses the code the verdict already read. Skills load only when the flow reaches them: a "don't fix" never loads lean-mode or review-mode.

The bar is pstack's (cursor/plugins): a verdict backed by a repro or trace, root-cause fixes, findings proven by a run, proof from the real thing. Its multi-model panels and delegation run only where a tier calls for them.

## Feature flow

```
feature-mode ─ don't build / already exists → stop
             └─ build → you approve the shape → lean-mode, one slice per commit → review-mode
```

The feature block carries the shape, the rejected shape, what to delete, and slices that each end in a check. lean-mode builds it slice by slice without re-deriving the design.

## Set up a new machine

```sh
git clone git@github.com:CaoKha/agent-skills.git ~/.agents
~/.agents/sync-skills.sh
echo '@~/.agents/AGENTS.md' >> ~/.claude/CLAUDE.md
```

If `~/.agents` already exists, move it aside first, clone, then copy back any skills you want to keep.

formal-verification needs Java and the TLA+ tools jar. Without nix, install them with mise:

```sh
mise use -g java@temurin-21
mkdir -p ~/.local/share/tlaplus
gh release download -R tlaplus/tlaplus -p tla2tools.jar -D ~/.local/share/tlaplus  # latest stable release
```

`tlc.sh` finds the jar there (under `$XDG_DATA_HOME/tlaplus/` when that is set). Set `TLA2TOOLS_JAR` only for a jar elsewhere. `tests/run.sh` skips the TLC test until Java and a jar are found.

lean-mode, review-mode and feature-mode check third-party framework and library APIs against the docs for the version the repo pins, through the [Context7](https://github.com/upstash/context7) MCP when it is connected. Without it they fall back to the installed package's docs, types or source.

Claude Code: run `npx ctx7 setup --claude` (needs Node.js 22.13 or newer) and pick MCP mode. It signs you in with OAuth and creates an API key. `npx ctx7 remove` undoes it.

Pi (MCP support needs 0.99.0 or newer):

```sh
pi update
pi mcp add context7 --url https://mcp.context7.com/mcp --exposure direct
pi mcp login context7
pi mcp list
```

Don't use `npx ctx7 setup --pi`: it writes a `context7-mcp` skill into `~/.agents/skills` and adds a rule to `~/.pi/agent/AGENTS.md`, which links to this repo's `AGENTS.md`.

Codex: add this to `~/.codex/config.toml` (`$CODEX_HOME/config.toml` when it is set), then start a new session:

```toml
[mcp_servers.context7]
url = "https://mcp.context7.com/mcp"
http_headers = { "Authorization" = "Bearer <api-key>" }
```

Other clients: point them at `https://mcp.context7.com/mcp` with the header `Authorization: Bearer <api-key>` (free key at context7.com/dashboard).

issue-intake's control flow is code: `skills/issue-intake/scripts/intake.sh` runs each session as a state machine (verdict, overlap, fix, verify, CI, CI fix), and the agent only picks issues, relays my answers, and reports. Its messages are templates in `scripts/messages/`.

## Day to day

- Add or edit a skill in `~/.agents/skills/<name>/SKILL.md`, then run `sync-skills.sh`.
- After changing a script or a message template, run `tests/run.sh`. Each test runs the real script against throwaway git repos with fake `gh` and `herdr-core`.
- After editing verdict-mode or lean-mode's tier table, run `evals/verdict/run.sh`. It runs real `claude -p` sessions on seven seeded issues with known verdicts (fix, don't fix, already fixed, needs info twice, in progress, and a money fix that must be tier L) and prints a score. Add a case when a session gets a verdict wrong.
- After editing lean-mode or a language skill, run `evals/lean/run.sh`. It gives real `claude -p` sessions eight TypeScript tasks and four Rust tasks (`rs_` prefix) that each invite one kind of slop (hand-rolled formatting or sums, a flag instead of a variant, a cast or unwrap instead of a parse, a sentinel instead of `Option`, a restated union, an alias left after a rename) and scores each run on tests, typecheck or clippy, slop-check and the task's checks. When you see new slop, add a task for it to `evals/lean/tasks.sh`, with a clean and a sloppy solution in `tests/lean-checks.test.sh`.
- After editing review-mode or its adversary guide, run `evals/review/run.sh`. It reviews three branches with real `claude -p` sessions: two with a known bug (an off-by-one, a swallowed error) that must be found in the right file, and a clean one that must get zero findings. `tests/review-cases.test.sh` proves each bug reproduces and the clean branch is right.
- Before adding or cutting a step of the issue flow, run `skills/issue-intake/scripts/intake.sh stats` over 20 or more issues: CI passing first time, review results, PRs a reviewer sent back, and the problems sessions reported. Change what the numbers point at, not what feels slow.
- On other machines: `git -C ~/.agents pull && ~/.agents/sync-skills.sh`.
- Restart Claude Code and pi to pick up new skills.
