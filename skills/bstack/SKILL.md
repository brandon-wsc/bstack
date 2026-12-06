---
name: bstack
description: "Brandon's AI engineering overlay on top of pstack. Use for /bstack or when working in Brandon's engineering style: structural gates, contract-first ADRs, squash-PR workflow, Matt Pocock two-axis review, and live-surface verification."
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

### SSOT & contract-first
- Keep a single source of truth (`AGENTS.md` + `.agents/skills/`). Never duplicate repo rules into `.cursor/rules`, `CLAUDE.md`, or parallel docs.
- Before changing behavior or an API/schema contract, check `docs/adr/`, `docs/PRD.md`, or `docs/STATUS.md`.
- Record hard-to-reverse architectural or contract decisions in `docs/adr/NNNN-<slug>.md`. Supersede old ADRs instead of rewriting them.

### Git & branching
- Default model: **feature branch → PR into `main`**, with on-demand `release/vX.Y` branches (`v*` tags trigger CD; hotfixes on `release/vX.Y` return to `main` via `cherry-pick`). Defer to repo `AGENTS.md` if the repo uses another integration branch (such as `dev`).
- Never commit to or push directly to the default branch. One fresh branch + PR per change.
- Use `git worktree` (`../<repo>-<slug>`) for concurrent sessions so branches and working trees never collide.
- **Conventional Branch** prefixes only: `feat/` (or `feature/`), `fix/` (or `bugfix/`), `hotfix/`, `release/`, `chore/`. Never use `docs/`, `ci/`, `test/`, `refactor/`, or `perf/` branch prefixes — those all branch under `chore/`.

### PR, review, and merge
- Route PR creation through `/bstack-open-pr`, which runs `/bstack-code-review` (Matt Pocock two-axis Standards/Spec review + strict `HEAD` stamp) before `gh pr create`.
- Follow `poteto-mode`'s squash-merge workflow and briefing PR body (`## Why`, `## What changed`, `## Scope`, `## Tradeoffs`, `## Blast Radius`, `## Verification`, dropping empty sections), plus:
  - **PR title**: Conventional Commits `type(scope): summary`, ≤72 chars, **ASCII-only** (put CJK/emoji in the body).
  - **Footer**: `ADR: <link or N/A>` and `Breaking: <yes/no>`.
- Follow `poteto-mode`'s stop-after-URL rule: post the PR URL and stop; run `babysit` only when the user asks.
- **Hard ban on auto-merge**: never run `Autopilot-full` or merge a PR automatically. Merging is the owner's job unless the user explicitly asks to merge a specific PR in that turn.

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
- On pnpm projects, keep a 7-day release cooldown (`.npmrc`: `minimum-release-age=10080`) and never weaken it to get an install through.
- Avoid Dependabot auto-PRs targeting `main`; land dependency bumps and CVE fixes through normal `chore/` branches.
