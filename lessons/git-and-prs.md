# Git and pull requests

## Commits

- Add no Claude attribution (`Co-Authored-By: Claude` or other) to commit messages or PR bodies.

## Pushing

- Before pushing, check whether the repo is public.
- In a public repo, never name a private repo, branch, file or symbol in commit messages, PR bodies or issues. Describe the case in generic terms, so no work details leak.
- Before pushing to an existing branch, check that its PR is not merged. If it is, push the commit on a new branch from main: commits on a merged branch never land.
- If you pushed to a merged PR's branch, move the commit to a new branch from main, then ask before deleting the old branch: deletion can't be undone.

## Pull requests and stacks

- Assign every PR you open to me: `gh pr create --assignee @me`. After `gh stack submit`, run `gh pr edit <number> --add-assignee @me` for each new PR. Assigned PRs show in my queue.
- Add screenshots to every PR with a UI change: reviewers don't run the UI.
- Commit each review fix as a new commit on the branch of the PR that got the comment, so the reviewer sees only the fix.
- Amend or squash only when I ask: rewriting hides what changed since review.
- After the fix, rebase the branches above it and push them with `--force-with-lease`, so upper PRs get the fix and the lease keeps others' pushes.
