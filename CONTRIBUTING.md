# Branch workflow

Keep `main` stable for releases. Start changes from the latest `develop`.

~~~sh
git switch develop
git pull --ff-only
git switch -c feature/short-description
~~~

Use `fix/short-description` for bug fixes. Commit reviewed files, then run
`git push -u origin HEAD` and `gh pr create --base develop`.
Link any related PR in the other repository. Check the tests and review
the diff before merging. When the integrated changes are ready to release,
open a separate PR with `gh pr create --base main --head develop`.
Keep the develop branch after release and merge with a merge commit to
preserve shared history. Never commit credentials, backups or signing keys.
