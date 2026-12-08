# Git stacks

- In a refactor-only stack, fix only review comments about regressions the stack caused. Reply to the rest and defer them to a follow-up.
- Commit each fix as a new commit on the layer it belongs to, so I can review it; amend or squash only when I ask. Then rebase the branches above and force-push with lease.
- Adaptations a restack forces on upper layers are their own commits on those layers, not folded into conflict resolutions.
- Before pushing to an existing branch, check its PR is not merged. If it is, push the commit on a new branch from main instead.
- If you pushed to a merged PR's branch, move the commit to a new branch and reset or delete the old branch.
