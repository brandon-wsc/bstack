# Dependency cooldown and freshness policy

`bstack` sets a 3-day release cooldown in package-manager config and uses an automated updater on `chore/` branches to keep dependencies recent without taking day-zero releases. pnpm projects write `minimumReleaseAge: 4320` in `pnpm-workspace.yaml`, npm projects write `min-release-age=3` in `.npmrc`, and uv projects write `exclude-newer = "3 days"` under `[tool.uv]` in `pyproject.toml`. Dependency updates arrive through Renovate (`renovate.json` extending `config:best-practices`) on `chore/` branches with semantic commit titles and no auto-merge. Security fixes may bypass the cooldown through a package exclusion or the updater's security-update path. Bot PRs keep the review receipt gate: an agent checks out the branch, runs `/bstack-code-review`, stamps the diff, and appends the receipt to the PR body before the owner merges.

## Considered Options

- **Keep a 7-day cooldown in `.npmrc`**: stricter delay, but current pnpm reads only auth, registry, TLS, proxy, and local-address settings from `.npmrc`, and bstack had no updater to keep dependencies from going stale.
- **Exempt bot PRs from the review receipt gate**: matches the lowest-friction mainstream setup, but lets dependency PRs merge without the diff-bound review stamp that other PRs need.
- **Rely on ad hoc dependency bumps**: avoids updater configuration, but no mechanism proposes the newest version that has cleared the cooldown.

## Consequences

Repositories scaffolded or upgraded after this decision get a 3-day cooldown in package-manager config and a Renovate template on `chore/` branches with no auto-merge. Existing repositories keep their current `.npmrc` until a later `fine-tune-bstack` pass because that workflow is additive only. A bot PR is not merge-ready until an agent runs `/bstack-code-review` and adds the `bstack-review-receipt` line to its body.
