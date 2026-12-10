# PR, merge, and pre-PR review contract

`bstack` adopts `poteto-mode`'s squash-merge PR workflow and briefing-style PR body (`## Why`, `## What changed`, `## Scope`, `## Tradeoffs`, `## Blast Radius`, `## Verification`) plus `ADR:` and `Breaking:` metadata lines, stops after posting the PR URL instead of auto-babysitting, and enforces a hard ban on auto-merge. Pre-PR gating uses a repo-local `pr-gate` hook requiring a v2 `code-review-stamp` from `bstack-code-review` (two-axis Standards/Spec review) that binds `HEAD`, the base commit, their merge-base, a hash of the exact reviewed diff, and the git configuration inputs that influence repository and base resolution. The PR body carries the printed `bstack-review-receipt`, and CI recomputes that receipt from the trusted base checkout so a diff altered after review cannot reuse the original receipt. The checker also requires the locally resolved base to match `git ls-remote origin <base>` and denies when the remote cannot be consulted or disagrees, so a stale or forged local remote-tracking ref cannot satisfy the stamp. `no-comments` is not bundled or gated.

## Considered Options

- **Merge commit only with per-commit CI lint**: requires every intermediate branch commit to pass Conventional Commits checks and conflicts with `poteto-mode`'s squash-oriented PR body and stacked-PR flow.
- **Auto-babysit after `gh pr create`**: stalls multi-PR or stacked work waiting on CI; kept opt-in via `pstack`'s `babysit` playbook.
- **Gate `no-comments` alongside `code-review`**: adds friction for routine chores while `poteto-mode` already prompts for comment cleanup before review.
- **Keep a HEAD-only stamp**: proves only that a commit was claimed as reviewed, not which diff was reviewed; it is trivially forgeable and cannot detect a base move or post-review branch rewrite.

## Consequences

CI `conventions` on new repos gates the head branch name and the ASCII-only Conventional Commit PR title rather than every intermediate commit, `release/vX.Y` hotfixes return to `main` via `cherry-pick`, and existing repos that specify merge-commit-only in their `AGENTS.md` override this default cleanly. Any commit, amend, rebase, merge-base movement, explicit base mismatch, or post-review change to repository/base resolution configuration invalidates the local review stamp, so `/bstack-code-review` must run again before `/bstack-open-pr`. The remote receipt independently binds the exact head, base, merge-base, and diff.
