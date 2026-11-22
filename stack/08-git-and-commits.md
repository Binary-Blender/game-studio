# 08 — Git and commits

## Workflow

| Rule | Why |
|---|---|
| **`main` is the only long-lived branch.** It always passes the check and runs. | Always playable ([00](00-principles.md)). |
| **A solo session commits straight to `main`.** | No ceremony for one writer. |
| **Parallel agents work in worktrees on short branches; the lead merges** ([09](09-the-team.md)). | Agents never trip over each other's files. |
| **One idea per commit.** | If the message needs "and", split it. |
| **Commit only on a green `npm run check`** after any merge too. | A branch that passes alone can fail on `main` ([12](12-lessons.md)). |
| **Stage only the files you changed:** `git add <path>`, never `git add -A` or `.`. | Someone else's half-done work may be in the folder. |
| **Never amend, rebase shared commits, or force-push.** | It rewrites history others have. A mistake gets a new commit. |
| **Push `main` when it's green, then prove it landed.** | A commit that never pushed is lost work that looks done. |
| **Release tags are `<id>/v<version>`**, made by `npm run release` and pushed on purpose ([10](10-release.md)). | Every shipped build traces to one commit. |

```sh
git status                          # only your files?
npm run check                       # must pass
git add <the files you changed>
git commit                          # format below
git push origin main
git ls-remote origin main           # must equal: git rev-parse HEAD
```

## Commit messages

The log is the studio's history. Each commit:

```
A haiku that names
the work in three concrete lines,
not abstractions.

What changed and why, in two to six sentences or bullets: what a player
will notice, what broke and how it's fixed, and the files, ids or names
someone would search for later.

Co-Authored-By: <the model> <its noreply address>
```

- The haiku is the summary: concrete pictures ("The crane arm holds now; / the
  salvage swings to the dock. / The test lifts it twice.").
- No `wip`, `fix`, `updates`. A truly tiny change may be a subject line only.
- End with a `Co-Authored-By:` line for the AI model that wrote it.

## Secrets

- Tokens, passwords and keys **never** go in the repo, a commit message, a log, a
  screenshot or a chat. `npm run check` scans for the common shapes.
- The GitHub token for Binary-Blender repos lives in `K:\git_all_orgs.txt`. Read it
  into a variable, never print it, and never put it in a remote URL.
- If a secret is exposed, the owner revokes and reissues it. Deleting the commit
  isn't enough.

## Files never committed

`.godot/`, `tools/.engine`, `tools/.blender`, `builds/` (exports, releases, frames),
`node_modules/`, `.venv/`, `.env*`, `export_credentials.cfg`. All in `.gitignore`.
Commit the `.import` and `.uid` files Godot makes next to assets and scripts.
