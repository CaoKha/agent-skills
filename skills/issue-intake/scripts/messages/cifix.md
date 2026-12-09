4. CI failed on {{pr_url}}:
{{failing_checks}}

Read each failure's log: `gh run view <run id> --log-failed`, with the run id from the link, or open the link for other CI. Fix the failures this branch causes, run the repo's checks, commit, and push. A failure that also happens on {{pr_base}}, or that is flaky or from the CI infrastructure, is not yours: change no code for it. Either way, add what you found under ## Review in the PR body (`gh pr edit`).

End: write `pushed <short HEAD SHA>`, or `not ours: <reason>` when you changed nothing, as one line to .issue-intake/step-4, then print it as your last line: STEP 4 DONE: <the same line>
{{ask_rule}}
