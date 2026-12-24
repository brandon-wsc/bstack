# Repo-local docs and CI templates

Adapt these templates to the target repository's stack and existing conventions. Never overwrite repo-specific rules already in place.

## `AGENTS.md` (SSOT skeleton)

```markdown
# Agent brief — <Repo Name>

Short map for coding agents. Prefer these sources over inventing parallel docs or shapes. Do not copy these rules into `.cursor/rules` or `CLAUDE.md`.

## What this is

<1–2 sentences: product purpose and runtime architecture.>

## Single sources of truth

| Concern | Authority | Notes |
|---------|-----------|-------|
| Domain glossary | [`CONTEXT.md`](CONTEXT.md) | Terms only — no implementation |
| Active decisions (ADR) | [`docs/adr/`](docs/adr/) | Active decisions only (git keeps history); ADR changes (create/rewrite/delete) require human approval |
| Test policy | [`docs/TESTING.md`](docs/TESTING.md) | Risk/path-tiered gates; no live external calls in CI |

## Hard boundaries

1. **<Boundary 1>** — <exact invariant and ADR link>.

## Branching & PRs

- Integration branch: `main` (on-demand `release/vX.Y`; hotfixes cherry-picked back to `main`).
- Squash merge PRs; ASCII-only Conventional Commit PR titles (`type(scope): summary`, ≤72 chars).
- Run `/bstack-open-pr` (includes `/bstack-code-review` diff-bound stamp). Never auto-merge.

## Quick commands

```bash
# Fill in exact test / lint / typecheck / dev commands
```
```

## `.github/pull_request_template.md`

```markdown
## Why

<!-- 1-3 short sentences: problem and approach. -->

## What changed

<!-- 1-3 short bullets; name real symbols/paths only when carrying the change. -->

## Scope

<!-- What this covers and what it deliberately leaves out. -->

## Tradeoffs

<!-- Rejected alternatives a reviewer would ask about; delete this section if none. -->

## Blast Radius

<!-- 1-2 sentences: what this touches and why safe or risky. -->

## Verification

<!-- Real command / verify-<app> output proving the change works. -->
<!-- Repos with pr-gate: paste the exact bstack-review-receipt line printed by .agents/hooks/pr-gate-stamp.sh. -->

ADR: <!-- link or N/A -->
Breaking: <!-- yes/no -->
```

## `.github/workflows/ci.yml` (Core `conventions`, `pr_gate`, and `secrets` jobs)

Squash-merge default: gates head branch name and ASCII-only Conventional Commit PR title (intermediate branch commits are not blocked).

```yaml
name: CI

on:
  push:
    branches: [main, "release/**"]
  pull_request:
    types: [opened, synchronize, reopened, edited]

concurrency:
  group: ci-${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true

jobs:
  conventions:
    name: Branch + PR title conventions
    runs-on: ubuntu-latest
    if: github.event_name == 'pull_request'
    steps:
      - name: Head branch is Conventional Branch
        env:
          HEAD_REF: ${{ github.head_ref }}
        run: |
          branch=$HEAD_REF
          if printf '%s' "$branch" | grep -qxE 'main|master|dev|develop'; then
            exit 0
          fi
          if ! printf '%s' "$branch" | grep -qE '^(feat|feature|bugfix|fix|hotfix|release|chore)/[a-z0-9]+([.-][a-z0-9]+)*$'; then
            echo "::error::branch '$branch' must use lowercase alphanumeric segments separated by hyphens or dots"
            exit 1
          fi
      - name: PR title is Conventional Commit, ASCII-only, <=72 chars
        env:
          PR_TITLE: ${{ github.event.pull_request.title }}
        run: |
          if ! printf '%s' "$PR_TITLE" | grep -qE '^(feat|fix|refactor|docs|chore|test|ci|perf)\([a-z0-9._/-]+\)!?: [a-z0-9].{0,70}$'; then
            echo "::error::PR title must match type(scope): summary (<=72 chars)"
            exit 1
          fi
          if [ "${#PR_TITLE}" -gt 72 ]; then
            echo "::error::PR title must be <=72 chars (got ${#PR_TITLE})"
            exit 1
          fi
          if printf '%s' "$PR_TITLE" | LC_ALL=C grep -q '[^ -~]'; then
            echo "::error::PR title must be ASCII-only (put CJK/emoji in the body)"
            exit 1
          fi

  pr_gate:
    name: pr-gate payload matrix
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Run pr-gate payload matrix
        run: scripts/test-pr-gate.sh

  secrets:
    name: gitleaks
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - uses: gitleaks/gitleaks-action@v2
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
```

## `.github/workflows/review-receipt.yml` (trusted receipt check)

This workflow is separate because `pull_request` workflows are attacker-controlled when the PR modifies the workflow file. `pull_request_target` loads the workflow definition from the base repository, and the job checks out the trusted base before running the receipt checker. It never checks out or executes pull-request code. The `edited` event revalidates mutable PR bodies. When the receipt is a required merge gate, branch protection must also require branches to be up to date before merging, or the repository must use a merge queue with equivalent revalidation, because base-branch movement does not itself emit a pull-request event.

```yaml
name: Review Receipt

on:
  pull_request_target:
    types: [opened, synchronize, reopened, edited]

permissions:
  contents: read
  pull-requests: read

concurrency:
  group: review-receipt-${{ github.event.pull_request.number }}
  cancel-in-progress: true

jobs:
  review_receipt:
    name: Review receipt matches diff
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          ref: ${{ github.event.pull_request.base.sha }}
          fetch-depth: 0
      - name: Verify review receipt
        env:
          PR_NUMBER: ${{ github.event.pull_request.number }}
          BASE_SHA: ${{ github.event.pull_request.base.sha }}
          HEAD_SHA: ${{ github.event.pull_request.head.sha }}
          PR_BODY: ${{ github.event.pull_request.body }}
        run: |
          printf '%s' "$PR_BODY" > "$RUNNER_TEMP/pr-body"
          git fetch origin "refs/pull/$PR_NUMBER/head:refs/remotes/pull/$PR_NUMBER"
          actual_head=$(git rev-parse "refs/remotes/pull/$PR_NUMBER")
          if [ "$actual_head" != "$HEAD_SHA" ]; then
            echo "::error::pull request head moved during verification"
            exit 1
          fi
          python3 scripts/check-review-receipt.py --repo . --base "$BASE_SHA" --head "refs/remotes/pull/$PR_NUMBER" --body-file "$RUNNER_TEMP/pr-body"
```

## `renovate.json` (optional dependency updater)

Use this root file when the repository has the Renovate GitHub App installed. `config:best-practices` includes a 3-day `minimumReleaseAge` for npm packages, the dependency dashboard, and weekly lockfile maintenance. The `packageRules` block enforces the same 3-day `minimumReleaseAge` for npm, PyPI, and crates.io with `internalChecksFilter: "strict"`, so the template does not rely on the preset's scope alone. Set the matching cooldown in package-manager config as well (pnpm `minimumReleaseAge: 4320` in `pnpm-workspace.yaml`, npm `min-release-age=3` in `.npmrc`, uv `exclude-newer = "3 days"` in `pyproject.toml`). `branchPrefix` keeps Renovate branches inside bstack's `chore/` prefix, `semanticCommits` gives PR titles Conventional Commit prefixes, and `automerge: false` preserves the never-auto-merge boundary.

```json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": ["config:best-practices"],
  "branchPrefix": "chore/",
  "semanticCommits": "enabled",
  "automerge": false,
  "packageRules": [
    {
      "matchDatasources": ["npm", "pypi", "crate"],
      "minimumReleaseAge": "3 days",
      "internalChecksFilter": "strict"
    }
  ]
}
```

A Renovate PR is not merge-ready until an agent checks out the bot branch, runs `/bstack-code-review`, runs `.agents/hooks/pr-gate-stamp.sh <base>`, and appends the printed `bstack-review-receipt` line to the PR body. If Renovate's title exceeds the 72-character limit, shorten it while keeping the Conventional Commit prefix. Never exempt bot PRs from the receipt check; merging stays with the owner.

## Optional stack gates (wire when selected)

- **Dependency cooldown and supply chain**: write the cooldown in package-manager config (pnpm `minimumReleaseAge: 4320` in `pnpm-workspace.yaml`; npm `min-release-age=3` in `.npmrc`; uv `exclude-newer = "3 days"` under `[tool.uv]` in `pyproject.toml`) and use `pnpm install --frozen-lockfile` in CI. Prefer the newest stable version that has cleared the cooldown. Do not copy stale version pins from snippets. Security fixes may bypass the cooldown through a package exclusion or the updater's security-update path. Never weaken a stricter existing cooldown; change it only with explicit owner approval. For automated updates, install the Renovate GitHub App and copy the `renovate.json` template above when no dependency bot is configured.
- **Contract-drift gate**: small script checking `git diff --name-only <base> <head>` — if any contract/API/schema/migration path changed without a `docs/adr/` or contract-doc touch, fail unless PR carries the `contract-exempt` label.
- **Complexity / risk gate**:
  - TS/JS: ESLint `complexity: ["error", { max: 6, variant: "modified" }]` on `src/` + optional per-function CRAP script (`comp^2 * (1 - cov)^3 + comp <= 30`).
  - Python: `ruff` (incl. `C901`) + strict `basedpyright` + path-tiered `pytest --cov=<module> --cov-fail-under=<floor>`.
- **Boundary lint**: encode each Hard Boundary from `AGENTS.md` as a custom ESLint rule, Semgrep rule, or import-graph script.
- **Advisory LLM `audit-gate`**: non-blocking workflow auditing new `catch`/`except` blocks for swallowed errors (`audit-exempt` label opts out).
