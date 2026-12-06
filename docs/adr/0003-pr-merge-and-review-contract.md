# PR, merge, and pre-PR review contract

`bstack` adopts `poteto-mode`'s squash-merge PR workflow and briefing-style PR body (`## Why`, `## What changed`, `## Scope`, `## Tradeoffs`, `## Blast Radius`, `## Verification`) plus `ADR:` and `Breaking:` metadata lines, stops after posting the PR URL instead of auto-babysitting, and enforces a hard ban on auto-merge. Pre-PR gating uses a repo-local `pr-gate` hook requiring a strict `HEAD`-matching `code-review-stamp` from `bstack-code-review` (two-axis Standards/Spec review), without bundling or gating `no-comments`.

## Considered Options

- **Merge commit only with per-commit CI lint**: requires every intermediate branch commit to pass Conventional Commits checks and conflicts with `poteto-mode`'s squash-oriented PR body and stacked-PR flow.
- **Auto-babysit after `gh pr create`**: stalls multi-PR or stacked work waiting on CI; kept opt-in via `pstack`'s `babysit` playbook.
- **Gate `no-comments` alongside `code-review`**: adds friction for routine chores while `poteto-mode` already prompts for comment cleanup before review.

## Consequences

CI `conventions` on new repos gates the head branch name and the ASCII-only Conventional Commit PR title rather than every intermediate commit, `release/vX.Y` hotfixes return to `main` via `cherry-pick`, and existing repos that specify merge-commit-only in their `AGENTS.md` override this default cleanly.
