{{approval_line}}
{{overlap_note}}
3. Goal: a draft PR that fixes the issue, built from the verdict block in .issue-intake/verdict.md. Done when the fix and its regression test are committed{{review_done}}, the repo's checks pass, and the draft PR is open.

- If this branch already has a commit that fixes the issue, use it. Otherwise fix it with the lean-mode skill, the verdict block as its frame, following the repo's AGENTS.md or CLAUDE.md. Your diff base is {{stack_base}}: pass it to the slop check. {{lean_note}}Commit with the message `{{prefix}}(<scope>): <subject>`: <scope> is the top-level module or folder the change touches (omit `(<scope>)` when it spans several), <subject> is the change in under 60 characters, imperative.
{{review_item}}
- Push only after the repo's checks pass (the test, lint, and typecheck commands named in AGENTS.md, CLAUDE.md, or the package scripts): a pushed branch is what I review. A check that also fails on {{stack_base}} is not yours: name it in the PR body.
- Open a draft PR assigned to me: `gh pr create --draft --assignee @me --base {{pr_base}}`. {{pr_note}}Title `{{prefix}}(<scope>): <subject>`, as in your commit. Body in simple technical English, under 40 lines, empty sections dropped: `## Why` (the now, want, and cause from .issue-intake/verdict.md), `## What changed`, `## Verification` (the repro failing before and passing after, trimmed), `## Merge risk` (the `risk:` block from the last review, as is), `## Review` (runs, findings fixed, findings still open, rejections that held, questions for the reviewer), then `{{closes}}`. Don't watch CI.

You are reported as stuck after 90 min on this step. The PR is checked against this step's last line before the issue counts as done.

End: write `<PR URL> <short HEAD SHA> {{outcome}}` as one line to .issue-intake/step-3, then print it as your last line: STEP 3 DONE: <the same line>
{{ask_rule}}
