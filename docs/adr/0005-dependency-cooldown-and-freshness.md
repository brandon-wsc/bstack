# Dependency cooldown and freshness policy

`bstack` sets a 3-day release cooldown in package-manager config and uses an automated updater on `chore/` branches to keep dependencies recent without taking day-zero releases. pnpm projects write `minimumReleaseAge: 4320` in `pnpm-workspace.yaml`, npm projects write `min-release-age=3` in `.npmrc`, and uv projects write `exclude-newer = "3 days"` under `[tool.uv]` in `pyproject.toml`. Agents prefer the newest stable version that has cleared the cooldown and do not copy stale version pins from snippets. With the dependency updater gate selected, Renovate (`renovate.json` extending `config:best-practices`) proposes updates on `chore/` branches with semantic commit titles and no auto-merge. Security fixes may bypass the cooldown through a package exclusion or the updater's security-update path. Bot PRs keep the review receipt gate: an agent checks out the bot branch, runs `/bstack-code-review`, runs `.agents/hooks/pr-gate-stamp.sh <base>`, and appends the printed `bstack-review-receipt` line to the PR body before the owner merges.

## Considered Options

- **Keep a 7-day cooldown in `.npmrc`**: stricter delay, but current pnpm reads only auth, registry, TLS, proxy, and local-address settings from `.npmrc`, and bstack had no updater to keep dependencies from going stale.
- **Exempt bot PRs from the review receipt gate**: matches the lowest-friction mainstream setup, but lets dependency PRs merge without the diff-bound review stamp that other PRs need.
- **Rely on ad hoc dependency bumps**: avoids updater configuration, but no mechanism proposes the newest version that has cleared the cooldown.

## Consequences

Repositories scaffolded after this decision get a 3-day cooldown in package-manager config. Existing repositories keep any stricter cooldown (for example a 7-day `.npmrc` setting) until the owner explicitly approves a migration, because `fine-tune-bstack` is additive only and the cooldown must not be weakened silently. When the dependency updater gate is selected and no dependency bot is configured, the scaffold or upgrade adds a Renovate template on `chore/` branches with no auto-merge. A bot PR is not merge-ready until an agent checks out the branch, runs `/bstack-code-review`, runs `.agents/hooks/pr-gate-stamp.sh <base>`, and adds the `bstack-review-receipt` line to its body.
