# Git stacks

- Commit each review fix as a new commit on the branch of the PR that got the comment, so the reviewer sees only the fix.
- Amend or squash only when I ask: rewriting hides what changed since review.
- After the fix, rebase the branches above it and push them with `--force-with-lease`, so upper PRs get the fix and the lease keeps others' pushes.
