#!/usr/bin/env bash
# Single source of truth: ~/.agents/skills (pi reads it natively).
# Links each skill into ~/.claude/skills unless listed in claude-skip.txt,
# and removes pi-side links that would load a skill twice.
set -euo pipefail

SRC="$HOME/.agents/skills"
CLAUDE="$HOME/.claude/skills"
PI="$HOME/.pi/agent/skills"
SKIP="$HOME/.agents/claude-skip.txt"

mkdir -p "$CLAUDE"

# 0. Global instructions: pi reads ~/.pi/agent/AGENTS.md; Claude Code imports it from ~/.claude/CLAUDE.md.
if [ -d "$HOME/.pi/agent" ]; then ln -sfn "$HOME/.agents/AGENTS.md" "$HOME/.pi/agent/AGENTS.md"; fi
grep -qF '@~/.agents/AGENTS.md' "$HOME/.claude/CLAUDE.md" 2>/dev/null ||
  echo "add this line to ~/.claude/CLAUDE.md: @~/.agents/AGENTS.md" >&2

skipped() { [ -f "$SKIP" ] && grep -qxF "$1" <(sed 's/#.*//; s/[[:space:]]*$//' "$SKIP"); }

# 1. Link shared skills into Claude Code.
for dir in "$SRC"/*/; do
  name=$(basename "$dir")
  [ -f "$dir/SKILL.md" ] || continue
  dest="$CLAUDE/$name"
  if skipped "$name"; then continue; fi
  if [ -e "$dest" ] && [ ! -L "$dest" ]; then
    echo "conflict: $dest is a real folder; left alone" >&2
    continue
  fi
  ln -sfn "$SRC/$name" "$dest"
done

# 2. Drop Claude links into ~/.agents/skills that are broken or now skipped.
for link in "$CLAUDE"/*; do
  [ -L "$link" ] || continue
  target=$(readlink "$link")
  case "$target" in "$SRC"/*) ;; *) continue ;; esac
  name=$(basename "$link")
  if [ ! -e "$link" ] || skipped "$name"; then rm "$link"; echo "unlinked: $name"; fi
done

# 3. Drop pi links that duplicate (or point at) shared skills.
for link in "$PI"/*; do
  [ -L "$link" ] || continue
  name=$(basename "$link")
  if [ -e "$SRC/$name" ] || [ ! -e "$link" ]; then rm "$link"; echo "removed pi duplicate: $name"; fi
done

# 4. Report name clashes between pi-only skills and shared ones.
for dir in "$PI"/*/; do
  name=$(basename "$dir")
  [ -e "$SRC/$name" ] && echo "clash: $name exists in both $PI and $SRC" >&2
done
exit 0
