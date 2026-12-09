{{approval_line}}
{{overlap_note}}
3. Open a draft PR for the verdict in .issue-intake/verdict.md. Done when fix and regression test are committed{{review_done}}, repo checks pass, and the draft is open.

- Reuse an existing fix commit on this branch or implement with lean-mode and the repo's AGENTS.md or CLAUDE.md. Use {{stack_base}} as diff base for the slop check. {{lean_note}}Commit as `{{prefix}}(<scope>): <subject>`. Scope is the top-level module or folder (omit for several). Use an imperative subject under 60 characters.
{{review_item}}
- Push after the repo's test, lint, and typecheck commands pass. Name failures that also occur on {{stack_base}} in the PR body.
- Open with `gh pr create --draft --assignee @me --base {{pr_base}}`. {{pr_note}}Use the commit title format (`{{prefix}}(<scope>): <subject>`). Keep the body short enough to scan, omitting empty sections: `## Why` (now, want, cause), `## What changed`, `## Verification` (trimmed failing-before and passing-after repro), `## Merge risk` (last `risk:` block verbatim), `## Review` (runs, fixed and open findings, upheld rejections, questions), then `{{closes}}`. Leave CI polling to the driver.

The driver reports this step stuck after 90 min and checks the PR against your marker.

End by writing `<PR URL> <short HEAD SHA> {{outcome}}` to .issue-intake/step-3 as one line. Print it last as STEP 3 DONE: <the same line>
{{ask_rule}}
