---
description: Git branching workflow for TrakFin - feature development, testing, and production releases
---

# TrakFin Git Branching Workflow

## Branch Structure

| Branch | Purpose |
|--------|---------|
| `production` | Stable, release-ready code. Only merged from `master` after testing. |
| `master` | Integration branch. Features are merged here after development. |
| `feature/<name>` | Short-lived branches for individual features/fixes. Created from `master`. |

## Workflow Steps

### 1. Start a New Feature

Create a feature branch from `master`:

```bash
git checkout master
git pull origin master
git checkout -b feature/<feature-name>
```

Example:
```bash
git checkout -b feature/dark-mode-improvements
```

### 2. Develop the Feature

Work on the feature branch. Commit often:

```bash
git add -A
git commit -m "feat: description of change"
```

### 3. Merge Feature → Master

Once the feature is complete, merge it into `master`:

```bash
git checkout master
git pull origin master
git merge feature/<feature-name>
git push origin master
```

### 4. Test on Master

// turbo
Run the app from `master` to verify everything works:

```bash
cd /Users/yash/Documents/Projects/TrakFin/voice_expense_app
flutter run -d "iPhone 16 Pro"
```

### 5. Merge Master → Production

After testing passes on `master`, merge into `production`:

```bash
git checkout production
git pull origin production
git merge master
git push origin production
```

### 6. Cleanup

Delete the feature branch after merge:

```bash
git branch -d feature/<feature-name>
```

Switch back to master for next feature:

```bash
git checkout master
```

## Quick Commands

| Action | Command |
|--------|---------|
| See all branches | `git branch -a` |
| See current branch | `git branch --show-current` |
| See branch differences | `git log master..production --oneline` |
| See uncommitted changes | `git status` |
| Discard all changes | `git checkout -- .` |
| Stash changes temporarily | `git stash` |
| Apply stashed changes | `git stash pop` |

## Rules

1. **Never commit directly to `production`** — always merge from `master`.
2. **Always test on `master`** before merging to `production`.
3. **One feature per branch** — keep branches focused and small.
4. **Pull before branching** — always `git pull origin master` before creating a feature branch.
