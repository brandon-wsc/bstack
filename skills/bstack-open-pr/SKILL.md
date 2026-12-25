---
name: bstack-open-pr
description: "Open a PR following bstack conventions: confirm Conventional Branch off latest base, run /bstack-code-review to stamp the reviewed HEAD and diff, push, and create the PR with an ASCII-only Conventional Commit title, poteto-mode briefing body, and ADR/Breaking footer. Babysits CI and review threads in drive mode until green and merge-ready; never auto-merges."
---

# bstack open PR

Walks the pre-PR sequence, satisfies any repo-local `pr-gate` hook (diff-bound `code-review-stamp`), creates the PR, and babysits CI and review threads in `drive` mode until green and merge-ready.

## Sequence

### 1. Confirm branch and base

Resolve `<base>` from the repo's `AGENTS.md` / `docs/EXECUTION.md` (default `main`; `release/vX.Y` for release-line hotfixes).

Run `git fetch origin <base>` and `git log origin/<base>..HEAD --oneline`:
- Current branch must not be `main`, `master`, or `dev`.
- Head branch must match Conventional Branch: `(feat|feature|fix|bugfix|hotfix|release|chore)/` followed by lowercase alphanumeric segments separated by hyphens or dots.
- Diff against `origin/<base>` must be non-empty.

### 2. Run two-axis review and stamp the reviewed diff

Run `/bstack-code-review` on the full branch diff (`origin/<base>...HEAD`).
- Fix any blocking findings, commit, and re-run `/bstack-code-review` so the review covers the final `HEAD` and exact branch diff.
- Push the branch with `git push -u origin HEAD` before stamping when the upstream is not already final. Setting upstream changes resolution inputs, and the stamp deliberately binds those inputs.
- Run `.agents/hooks/pr-gate-stamp.sh` only after the upstream and remote resolution configuration is final, then copy the printed `bstack-review-receipt` line unchanged into `## Verification` in the PR body.
- If the review triggers `adversarial review triggered — run /interrogate`, consider running `/interrogate` and noting its result in the PR thread (advisory; does not block stamping).

Any commit, amend, or rebase after stamping invalidates `code-review-stamp` — re-run `/bstack-code-review` before step 4.

### 3. Confirm live-surface evidence

If the diff touches HTTP endpoints, UI, CLI, or worker behavior, ensure you have **Live-Surface Evidence** from a real run started in this session (e.g. the repo's `verify-<app>` self-harness or local demo) to include under `## Verification`.

### 4. Push and open the PR

Push the branch if needed (`git push -u origin HEAD`, normally a no-op after step 2) and create the PR via `env -u GH_REPO -u GH_HOST -u GIT_DIR -u GIT_WORK_TREE -u GH_CONFIG_DIR -u GIT_REPLACE_REF_BASE gh pr create` so ambient gh and git environment variables cannot retarget the create or blind the stamp with replaced objects. Pass `--base <base>` explicitly. Use `--body-file` for the body because the gate rejects shell expansion in the create argv. In repositories with `pr-gate`, do not use a harness built-in PR tool because the shell hook cannot observe it:

- **Base**: `<base>` (default `main`).
- **Title**: Conventional Commits `type(scope): summary`, ≤72 chars, **ASCII-only** (put CJK/emoji in the body).
- **Ready**: open as ready, never draft, unless the user asked for a draft.
- **Body**: follow `poteto-mode`'s concise briefing format (omit empty sections, keep under ~40 lines since squash merge uses it as the commit body) plus the two metadata lines at the bottom:

```markdown
## Why
<1–3 short sentences: problem and approach>

## What changed
- <1–3 short bullets; name real symbols/paths only when carrying the change>

## Scope
- <what it covers and what it deliberately leaves out>

## Tradeoffs
- <rejected alternatives a reviewer would ask about; omit if none>

## Blast Radius
<1–2 sentences: what it touches and why safe or risky>

## Verification
- <real command / verify-<app> run and observed outcome>
- <exact bstack-review-receipt line printed by pr-gate-stamp.sh, when the repo uses pr-gate>

ADR: <link or N/A>
Breaking: <yes/no>
```

If the repo's `AGENTS.md` defines a different PR template or merge policy, follow the repo's rule.

### 5. Babysit PR to green and merge-ready

After `gh pr create` succeeds, do not stop at the URL. Immediately run post-PR `babysit` (`drive` mode):
- Watch CI in the background (`gh pr checks <pr> --watch`) instead of blocking on manual polling loops.
- Check mergeability and review threads, and triage automated review comments on their merits.
- Fix real CI or review failures; whenever `HEAD` changes, commit, push, re-run `/bstack-code-review` and `.agents/hooks/pr-gate-stamp.sh <base>` (when the repo uses `pr-gate`), and update the PR body (including the fresh `bstack-review-receipt` line) before watching the new CI run.
- Repeat until all checks are green and the PR is mergeable, then stop and hand back the PR URL to the owner.
- **Never auto-merge.** Never run `Autopilot-full` or `gh pr merge`; merging is always the owner's job.

## When `pr-gate` blocks `gh pr create`

If `.agents/hooks/pr-gate-check.sh` rejects the command with a missing, malformed, or stale `code-review` stamp, re-run `/bstack-code-review` in the active worktree so the stamp matches `HEAD` and the exact branch diff, then retry the sanitized `env -u GH_REPO -u GH_HOST -u GIT_DIR -u GIT_WORK_TREE -u GH_CONFIG_DIR -u GIT_REPLACE_REF_BASE gh pr create` command. If the checker reports that the local base ref disagrees with the `origin` remote, run `git fetch origin` first and re-run `/bstack-code-review` so the stamp binds the remote base.
