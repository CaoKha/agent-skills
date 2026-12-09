4. CI failed on {{pr_url}}:
{{failing_checks}}

Read the failed logs with `gh run view <run id> --log-failed` or open the linked logs. Fix branch-caused failures, run repo checks, commit, and push. Leave code alone for base ({{pr_base}}), flaky, or infrastructure failures. Record the result under ## Review in the PR body (`gh pr edit`).

End by writing `pushed <short HEAD SHA>` after pushing a fix, or `not ours: <reason>` when you changed nothing, to .issue-intake/step-4 as one line. Print it last as STEP 4 DONE: <the same line>
{{ask_rule}}
