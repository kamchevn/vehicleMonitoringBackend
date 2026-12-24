---
name: git-commit-and-push-branch
description: Review completed repository changes, exclude ignored files, create a descriptive new Git branch, commit the intended changes, and push that branch to the configured GitHub remote. Use after implementation or testing is complete. This skill performs Git version-control operations only; it does not deploy the application.
---

# Git Commit and Push to a New Branch

## Purpose

Safely prepare and publish the intended code changes by:

1. Reviewing the working tree and the repository's `.gitignore`.
2. Selecting only the intended, non-ignored changes.
3. Creating a new branch whose name summarizes the changes.
4. Creating a clear commit.
5. Pushing the new branch to the GitHub repository's configured remote.

Do not merge the branch or deploy the application.

## Non-negotiable rules

1. Never commit files or paths ignored by the repository's `.gitignore` rules.
2. Never commit secrets, credentials, private keys, access tokens, local environment files, generated local state, or other sensitive data—even if `.gitignore` is missing or incorrectly configured.
3. Do not use `git add .`, `git add -A`, or `git add --all` blindly. Review and stage specific intended paths.
4. Do not include unrelated changes or another contributor's work.
5. Do not overwrite, discard, reset, stash, or amend existing user changes without explicit permission.
6. Do not force-push. Never use `--force` or `--force-with-lease` for this workflow.
7. Do not commit directly to the default branch. Always create and push a new branch.
8. Do not change `.gitignore` merely to make a file eligible for commit. Only change ignore rules when that is an explicit part of the requested implementation.
9. Do not bypass Git hooks or repository checks with `--no-verify`.
10. Do not merge, create a pull request, release, publish a package, or deploy unless separately requested.
11. Never claim a commit or push succeeded until the relevant Git command has completed successfully and the resulting repository state has been verified.

## 1. Inspect the repository and Git state

Start from the repository root.

Run and inspect the equivalent of:

```bash
git rev-parse --show-toplevel
git status --short --branch
git branch --show-current
git remote -v
git log -5 --oneline
```

Then inspect:

- The repository's `.gitignore` file and any nested `.gitignore` files relevant to changed paths.
- The current branch and whether it tracks a remote branch.
- The configured GitHub remote, normally `origin`.
- The repository's default branch, using the remote symbolic HEAD when available.
- The full list of modified, added, deleted, renamed, and untracked files.
- Any changes already staged before this task.

Do not print secret values while inspecting configuration files.

If this is not a Git repository, stop and report the issue.

If there is no configured GitHub remote, stop and ask the user to configure the correct remote. Do not invent a remote URL.

## 2. Review all changes before staging

Inspect the actual diffs, not only the filenames.

Use commands such as:

```bash
git diff --stat
git diff
git diff --cached --stat
git diff --cached
git ls-files --others --exclude-standard
```

For untracked files, inspect their contents before staging.

Identify:

- Changes related to the current task.
- Unrelated user changes.
- Files ignored by `.gitignore`.
- Files that may contain credentials or private data.
- Build outputs, dependencies, logs, temporary files, IDE settings, and generated artifacts.
- Files that are already tracked but now match an ignore rule.

### Ignore-rule handling

Use Git's ignore checks to verify each candidate path:

```bash
git check-ignore -v -- path/to/file
```

For a directory, inspect its contents and applicable ignore rules rather than assuming that the entire directory is safe to stage.

Important Git behavior:

- `.gitignore` normally prevents untracked files from being added.
- A file already tracked by Git remains tracked even if it later matches `.gitignore`.
- Do not automatically remove tracked files from the repository or run `git rm --cached` just because they match an ignore rule.
- For this task, do not include a path that matches an ignore rule in the new commit. If such a path is already tracked and modified, leave its changes out of the commit and explain the limitation. Do not discard those changes.
- If an ignored file is already staged, unstage only that path while preserving its working-tree contents. Verify the result afterwards.
- If a staged change belongs to another task or contributor, do not include it. Preserve it and report it.

If the `.gitignore` file is absent, report that fact and apply careful manual exclusion of secrets, local configuration, generated files, and other non-source artifacts. Do not create ignore rules unless requested.

## 3. Select the files to commit

Build an explicit list of files that:

- Belong to the current task or the clearly related completed work.
- Are not ignored by any applicable `.gitignore` rule.
- Do not contain secrets or private local configuration.
- Are not unrelated user or contributor changes.

Include intentional deletions and renames when they are part of the task.

Stage only the reviewed paths. For example:

```bash
git add -- path/to/changed-file.java path/to/test-file.java
```

For an intentional deletion of a tracked file, stage that exact path:

```bash
git add -u -- path/to/deleted-file.java
```

Do not stage broad directories unless every file in them has been inspected and confirmed eligible.

After staging, verify the staged file list and diff:

```bash
git status --short
git diff --cached --name-status
git diff --cached --stat
git diff --cached
```

Confirm that no ignored or sensitive files are staged. If a staged path is ignored, unstage that exact path without deleting its working copy, then verify again.

Do not proceed if the staged diff contains unrelated work, secrets, or unexplained changes.

## 4. Determine the new branch name

The branch name must summarize the actual changes being committed, not merely repeat the task name or use a generic name.

Derive it from the staged diff after reviewing the changes.

Use this convention:

```text
<type>/<short-kebab-case-summary>
```

Suggested types:

- `feat/` — new functionality.
- `fix/` — bug fixes.
- `test/` — tests or test infrastructure.
- `refactor/` — internal restructuring without intended behavior changes.
- `docs/` — documentation-only changes.
- `ci/` — CI or workflow configuration.
- `chore/` — maintenance and tooling.

Examples:

```text
ci/add-spring-boot-test-workflow
test/add-order-service-integration-tests
feat/add-vehicle-health-validation
fix/correct-fuel-consumption-calculation
docs/update-backend-setup-guide
```

Naming requirements:

- Use lowercase letters, numbers, and hyphens.
- Use forward slashes only to separate the type from the summary.
- Keep the name concise and specific.
- Do not include spaces, dates, personal names, or credentials.
- Do not invent a feature that is not present in the changes.

Check that the branch name does not already exist locally or on the remote:

```bash
git branch --list "<branch-name>"
git ls-remote --heads origin "<branch-name>"
```

If it already exists, choose a distinct descriptive suffix, such as `-v2` or a more specific summary. Do not switch to or overwrite an existing branch.

## 5. Create the new branch

Determine the correct starting point:

- Normally use the repository's configured default branch, identified from the remote symbolic HEAD or repository configuration.
- If the user or repository instructions specify another base branch, use that branch.
- If the current branch contains uncommitted changes, preserve them while creating the new branch.
- Do not silently base the new branch on an unrelated feature branch.
- Fetch remote references before choosing the base when network access is available.

Create the new branch without discarding the working tree:

```bash
git switch -c "<branch-name>" "<base-branch>"
```

If the base branch cannot be determined confidently, stop and ask rather than guessing.

After switching, verify:

```bash
git branch --show-current
git status --short --branch
```

The current branch must be the newly created branch before committing.

## 6. Commit the reviewed changes

Use a concise commit message that describes the actual staged changes.

Recommended format:

```text
<type>: <short description>
```

Examples:

```text
ci: add Spring Boot test workflow
test: cover order service integration cases
fix: correct vehicle health status calculation
```

Before committing, verify the staged diff one final time:

```bash
git diff --cached --check
git diff --cached --name-status
git diff --cached --stat
```

Then commit:

```bash
git commit -m "<commit-message>"
```

Do not use `--amend` to rewrite an existing commit. If a commit hook fails, investigate and fix the underlying issue; do not bypass the hook.

If Git reports that the author identity is not configured, stop and ask the user to configure their Git name and email. Do not invent an identity.

## 7. Push the new branch to GitHub

Push only the newly created branch to the configured GitHub remote:

```bash
git push -u origin "<branch-name>"
```

Do not push other local branches or tags.

If authentication fails, report the failure and explain that the user needs to configure GitHub authentication. Do not request or print their password, token, or private key.

If the push is rejected because the remote branch already exists or has diverged:

- Do not force-push.
- Do not overwrite remote work.
- Inspect the remote state and report the conflict.
- Ask for direction if resolving it requires changing or replacing existing remote history.

If the network is unavailable, report that the commit was created locally but the push was not completed.

## 8. Verify the final state

After a successful push, verify:

```bash
git status --short --branch
git branch --show-current
git log -1 --oneline
git ls-remote --heads origin "<branch-name>"
```

Confirm:

- The current branch is the newly created branch.
- The commit exists locally.
- The remote contains the new branch.
- The upstream is set to the corresponding remote branch.
- No ignored or sensitive files were committed.
- Any unrelated or excluded user changes remain intact.

A clean working tree is desirable, but do not claim it is clean if unrelated or excluded changes remain.

## 9. Final report

Use this format:

```text
GIT RESULT: SUCCESS | PARTIAL | BLOCKED | FAILED

Repository:
Remote:
Base branch:
New branch:
Commit:
Commit message:

Files:
- Included:
- Excluded by .gitignore:
- Excluded as sensitive:
- Left untouched as unrelated/pre-existing:

Checks:
- Diff reviewed: PASS/FAIL
- Ignore rules checked: PASS/FAIL
- Staged changes verified: PASS/FAIL
- Commit created: PASS/FAIL
- Branch pushed to GitHub: PASS/FAIL
- Remote branch verified: PASS/FAIL

Working tree:
- Clean / Remaining changes (describe briefly)

Deployment:
- NOT PERFORMED
```

Use `SUCCESS` only when the commit and remote push are both verified. Use `PARTIAL` when the commit exists locally but the push did not complete. Use `BLOCKED` when a required decision or configuration is missing. Use `FAILED` when an operation failed and no successful commit/push outcome was achieved.

Never invent branch names, commit hashes, file counts, or successful push results.
