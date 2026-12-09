# Pull requests and commits

- Assign every PR you open to me: `gh pr create --assignee @me`. After `gh stack submit`, run `gh pr edit <number> --add-assignee @me` for each new PR. Assigned PRs show in my queue.
- Add screenshots to every PR with a UI change: reviewers don't run the UI.
- Add no Claude attribution (`Co-Authored-By: Claude` or other) to commit messages or PR bodies.
- Before pushing, check whether the repo is public.
- In a public repo, never name a private repo, branch, file or symbol in commit messages, PR bodies or issues. Describe the case in generic terms, so no work details leak.
- Before pushing to an existing branch, check that its PR is not merged. If it is, push the commit on a new branch from main: commits on a merged branch never land.
- If you pushed to a merged PR's branch, move the commit to a new branch from main, then ask before deleting the old branch: deletion can't be undone.
