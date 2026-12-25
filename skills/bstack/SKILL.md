---
name: bstack
description: "Brandon's AI engineering overlay on top of pstack. Use for /bstack or when working in Brandon's engineering style: structural gates, living docs & active-only ADRs, squash-PR workflow, Matt Pocock two-axis review, and live-surface verification."
triggers: [user]
---

# bstack

Personal AI engineering overlay built on top of `pstack`. Global and repo-agnostic — never edit `bstack` to fit one repository.

## 0. Prerequisites (fail closed)

Check that `pstack` is installed before doing any work (look for the `poteto-mode` skill in your available skills list, or in `~/.gemini/config/plugins/pstack`, `~/.config/devin/skills/poteto-mode`, or `~/.agents/skills/poteto-mode`).

If `pstack` is missing, **stop immediately** and reply with:

> `bstack` requires `pstack`. Install `pstack` first (https://github.com/cursor/plugins/tree/main/pstack), run `/setup-pstack`, then retry `/bstack`.

Do not degrade silently.

## 1. Precedence

When rules conflict, resolve in strict order:

```text
target repo AGENTS.md (and its linked docs) > bstack > pstack
```

Always read the target repo's root `AGENTS.md` (and any nested `AGENTS.md` along the path you touch) before writing code. Load `poteto-mode` as the base workflow engine, then apply the overlays below.

## 2. Overlays on `poteto-mode`

### SSOT, living docs & active-only ADRs
- Keep a single source of truth (`AGENTS.md` + `.agents/skills/`). Never duplicate repo rules into `.cursor/rules`, `CLAUDE.md`, or parallel docs.
- Code is the SSOT for *what* the system does; `docs/adr/` records *why* (only when hard to reverse, surprising without context, and a real trade-off). Before changing behavior or an API/schema contract, check `docs/adr/`, `docs/PRD.md`, or `docs/STATUS.md`.
- Keep living docs (`AGENTS.md`, `CONTEXT.md`, `docs/adr/`) aligned with current behavior in the same PR. Treat `docs/adr/` as active decisions only (no `Status` field, no `superseded` archives, no appended amendment blocks — git holds history):
  - **Refinement**: rewrite affected sections in place.
  - **Replaced decision**: write a new `docs/adr/NNNN-<slug>.md` (next sequential number), record the dropped approach and reason under `## Considered Options`, delete the old ADR, and update links referencing it.
  - **Obsolete or below the bar**: prune the ADR.
- **Human approval required for ADR changes**: propose every ADR create, rewrite, or deletion to the user first and wait for explicit approval before editing `docs/adr/`. When code or a task conflicts with an active ADR, surface the contradiction and ask whether to fix the code or update the ADR.

### Git & branching
- Default model: **feature branch → PR into `main`**, with on-demand `release/vX.Y` branches (`v*` tags trigger CD; hotfixes on `release/vX.Y` return to `main` via `cherry-pick`). Defer to repo `AGENTS.md` if the repo uses another integration branch (such as `dev`).
- Never commit to or push directly to the default branch. One fresh branch + PR per change.
- Use `git worktree` (`../<repo>-<slug>`) for concurrent sessions so branches and working trees never collide.
- **Conventional Branch** prefixes only: `feat/` (or `feature/`), `fix/` (or `bugfix/`), `hotfix/`, `release/`, `chore/`. Never use `docs/`, `ci/`, `test/`, `refactor/`, or `perf/` branch prefixes — those all branch under `chore/`.

### PR, review, and merge
- Route PR creation through `/bstack-open-pr`, which runs `/bstack-code-review` (Matt Pocock two-axis Standards/Spec review + diff-bound stamp) before `gh pr create`.
- Follow `poteto-mode`'s squash-merge workflow and briefing PR body (`## Why`, `## What changed`, `## Scope`, `## Tradeoffs`, `## Blast Radius`, `## Verification`, dropping empty sections), plus:
  - **PR title**: Conventional Commits `type(scope): summary`, ≤72 chars, **ASCII-only** (put CJK/emoji in the body).
  - **Footer**: `ADR: <link or N/A>` and `Breaking: <yes/no>`.
- **Default post-PR `babysit` (`drive` mode)**: after `gh pr create` succeeds, do not stop at the URL. Immediately watch CI (`gh pr checks <pr> --watch` in background), check mergeability and review threads, and fix real failures following `/bstack-open-pr` step 5 (whenever `HEAD` changes: commit, push, re-run `/bstack-code-review` and `.agents/hooks/pr-gate-stamp.sh <base>` when the repo uses `pr-gate`, and update the PR body with the fresh `bstack-review-receipt`). Repeat until all checks are green and mergeable, then hand back to the owner to merge.
- **Autopilot routing**:
  - Bare `autopilot` on an open PR → `babysit` (`drive` mode) to green and merge-ready.
  - `autopilot` on a multi-PR queue or stack → `Autopilot-stack` (stop at verified/green, never merge).
  - Antigravity native tool equivalents for `pstack` playbooks: `run_subagent` → `invoke_subagent`, heartbeat/`/loop` → `schedule`, PR polling → background `gh pr checks <pr> --watch`.
- **Hard ban on auto-merge**: never run `Autopilot-full` or `gh pr merge` automatically. Merging is the owner's job unless the user explicitly asks to merge a specific PR in that turn.

### Verification & testing
- Reject repo-wide coverage percentage floors (no blanket 80%). Prefer per-function risk/complexity gates (CRAP / cyclomatic complexity) or path-tiered coverage floors.
- Assert observable behavior and structured envelopes, not internal implementation details.
- Never hit live external HTTP APIs or live LLMs in CI.
- **Live-Surface Evidence**: any change touching an HTTP endpoint, UI, CLI, or worker surface must include real run output in `## Verification` (from the repo's `verify-<app>` self-harness or local demo started during this run). Green unit tests alone are not proof.

### Structural gates over prompt text
- When an agent repeats a mistake or a constraint matters, encode it mechanically (type, lint, schema CHECK, hook, or CI gate) via `pstack`'s `/correct` or `/fine-tune-bstack` instead of adding prose reminders.
- If the current repo lacks structural gates or a `verify-<app>` self-harness, suggest running `/fine-tune-bstack`.

### Supply chain
- Pin lockfiles strictly (`--frozen-lockfile`, `--require-hashes`).
- Keep a 3-day release cooldown in package-manager config and never weaken it to get an install through: pnpm `minimumReleaseAge: 4320` (minutes) in `pnpm-workspace.yaml`, npm `min-release-age=3` (days) in `.npmrc`, uv `exclude-newer = "3 days"` under `[tool.uv]` in `pyproject.toml`. Existing repositories keep any stricter cooldown (for example a 7-day `.npmrc` setting) until explicit owner approval of a migration.
- Prefer the newest stable version that has cleared the cooldown. Do not copy stale version pins from snippets. Let Renovate (`renovate.json` from the `fine-tune-bstack` template, with the Renovate GitHub App installed) propose updates on `chore/` branches with semantic commits and no auto-merge. Do not replace an existing dependency bot without owner approval. Security fixes may bypass the cooldown through a package exclusion or the updater's security-update path.
- A bot PR is not merge-ready until an agent checks out its branch, runs `/bstack-code-review`, runs `.agents/hooks/pr-gate-stamp.sh <base>`, and appends the printed `bstack-review-receipt` line to the PR body. Never exempt bot PRs from the receipt check; merging stays with the owner.
