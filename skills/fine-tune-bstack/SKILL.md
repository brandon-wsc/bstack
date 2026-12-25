---
name: fine-tune-bstack
description: "Audit the current repository and install or upgrade repo-local bstack structural gates (AGENTS.md, pr-gate hooks, CI conventions + gitleaks, stack-specific quality gates, and pstack's verify-<app> self-harness) in an additive chore/fine-tune-bstack PR. Never mutates global bstack."
triggers: [user]
---

# Fine-tune bstack

Adapt the **current repository** to `bstack` practices by installing or upgrading repo-local **Structural Gates** and a **Self-Harness**.

**Hard rule:** Never edit global `bstack` files. Every change goes into the current repository on a fresh `chore/fine-tune-bstack` branch (additive only — never clobber existing repo rules).

## 0. Prerequisites (fail closed)

Check that `pstack` is installed (look for `poteto-mode` and `create-verification-skill` in available skills or `~/.gemini/config/plugins/pstack`, `~/.config/devin/skills/poteto-mode`, `~/.agents/skills/poteto-mode`).

If `pstack` is missing, **stop immediately** and reply with:

> `fine-tune-bstack` requires `pstack` (for `/create-verification-skill` and `/correct`). Install `pstack` first (https://github.com/cursor/plugins/tree/main/pstack), run `/setup-pstack`, then retry `/fine-tune-bstack`.

## 1. Audit the current repository

Inspect the repository before proposing changes:
- **Git & branching**: default branch (`main` vs `dev` → `main`), existing branch protection or release workflows.
- **Stack**: language(s), package manager (`pnpm`, `uv`/`pip`, `cargo`, `go`, etc.), test runner, linter, typechecker.
- **Existing AI / SSOT docs**: `AGENTS.md`, `CONTEXT.md`, `docs/adr/`, `docs/PRD.md`, `docs/TESTING.md`, `.agents/skills/` (check for existing `verify-*` skill).
- **Existing gates**: `.github/workflows/ci.yml`, `.github/pull_request_template.md`, `.agents/hooks/pr-gate.sh`, package-manager cooldown config (`pnpm-workspace.yaml` `minimumReleaseAge`, `.npmrc` `min-release-age`, `pyproject.toml` `exclude-newer`), and updater config (`renovate.json`, `.github/dependabot.yml`). Prefer Renovate for new setup; do not replace an existing bot without owner approval.

Summarize what already exists vs what is missing in a short table.

## 2. Propose Core + Optional gates and confirm

Split the plan into two tiers and ask the user to confirm the Optional items (Core is pre-selected unless already present):

### Core (default on for every repo)
1. **`AGENTS.md` SSOT map** — short pointer table + Hard Boundaries + core commands (preserve any existing repo conventions; do not duplicate into `.cursor/rules` or `CLAUDE.md`).
2. **`docs/adr/`** — active-only ADR directory for architectural/contract decisions (ADR create/rewrite/delete requires human approval).
3. **`.github/pull_request_template.md`** — `poteto-mode` briefing sections + `ADR:` / `Breaking:` footer.
4. **CI `conventions`, `pr_gate`, and `secrets` (`gitleaks`), plus trusted `review-receipt` workflow** — head branch Conventional Branch check, ASCII-only Conventional Commit PR title check (≤72 chars), hook payload matrix, full-history secret scan, and a `pull_request_target` receipt check loaded from the trusted base.
5. **Repo-local `pr-gate` hook** — `.agents/hooks/pr-gate.sh`, `pr-gate-check.sh`, and `pr-gate-stamp.sh` wired into `.agents/hooks.json`, `.cursor/hooks.json`, and `.claude/settings.json` (one `PreToolUse` matcher `^(Bash|exec)$` covering Claude Code and Devin, which imports the same file through `read_config_from.claude`), requiring a stamp bound to `HEAD` and the exact reviewed diff before literal `gh pr create`.

### Optional (recommend based on detected stack)
- **Self-harness (`verify-<app>`)** — invoke `pstack`'s `/create-verification-skill` so agents have a scripted way to drive the real app and capture Live-Surface Evidence.
- **Contract-drift gate** — CI check failing PRs that modify core API/schema/migration paths without updating `docs/adr/` or contract docs (`contract-exempt` label opts out).
- **Complexity / risk gate** — **TS/JS**: ESLint modified complexity ceiling + per-function CRAP gate (no blanket 80% coverage); **Python/multi-tier**: path-tiered coverage floors (`utils ≥85%`, `API ≥70%`, omit thin pages/UI).
- **Mechanical boundary lint** — custom ESLint rule, Semgrep rule, or import boundary script encoding the repo's Hard Boundaries.
- **Supply-chain hardening** — 3-day release cooldown in package-manager config (pnpm `minimumReleaseAge: 4320` in `pnpm-workspace.yaml`, npm `min-release-age=3` in `.npmrc`, uv `exclude-newer = "3 days"` under `[tool.uv]` in `pyproject.toml`), plus `--frozen-lockfile` / `--require-hashes`. Prefer the newest stable version that has cleared the cooldown. Do not copy stale version pins from snippets. Security fixes may bypass the cooldown through a package exclusion or the updater's security-update path. Never weaken an existing cooldown to get an install through; keep a stricter existing value, and change it to the 3-day default only with explicit owner approval.
- **Dependency updater (`renovate.json`)** — write the root template from `references/ci-and-templates.md` and note that the Renovate GitHub App must be installed. Its `chore/` branches, semantic titles, and `automerge: false` fit bstack conventions. A bot PR is not merge-ready until an agent checks out the branch, runs `/bstack-code-review`, runs `.agents/hooks/pr-gate-stamp.sh <base>`, and adds the printed `bstack-review-receipt` line to the PR body. Never exempt bot PRs from the receipt check; merging stays with the owner.
- **Advisory LLM `audit-gate`** — non-blocking PR workflow flagging swallowed errors (`catch`/`except` handlers).

## 3. Apply on an additive branch

1. Cut a fresh branch off the repo's integration branch (`chore/fine-tune-bstack`), using a `git worktree` if another session is active.
2. Load [`references/pr-gate.md`](references/pr-gate.md) and [`references/ci-and-templates.md`](references/ci-and-templates.md) for exact templates. Copy [`references/test-pr-gate.sh`](references/test-pr-gate.sh) and [`references/check-review-receipt.py`](references/check-review-receipt.py) byte-for-byte into `scripts/`.
3. **Never overwrite existing rules**:
   - If `AGENTS.md` exists, add only missing sections and preserve repo overrides (such as `dev → main` or merge-commit-only).
   - If `ci.yml` exists, merge new jobs alongside existing jobs without deleting current checks; add or update `review-receipt.yml` as a separate trusted workflow.
   - Preserve any stricter existing dependency cooldown and any existing dependency bot: never weaken the cooldown or replace the bot without explicit owner approval.
   - Make `.agents/hooks/pr-gate.sh`, `pr-gate-check.sh`, `pr-gate-stamp.sh`, `scripts/test-pr-gate.sh`, and `scripts/check-review-receipt.py` executable (`chmod +x`).
4. If the user opted into the self-harness and no `verify-*` skill exists, run `pstack`'s `/create-verification-skill`.
5. If the dependency updater gate was selected and no dependency bot is configured, write `renovate.json` at the repository root from the template. Do not replace an existing bot without owner approval.

## 4. Verify and hand back

1. Verify every added script/workflow locally where possible (`bash -n .agents/hooks/pr-gate*.sh`, YAML syntax check, `scripts/test-pr-gate.sh`, and a dry run of `pr-gate-check.sh` confirming it fails closed without a stamp).
2. Run `/bstack-code-review` on the branch diff to verify and stamp the reviewed diff.
3. Hand back the branch/PR via `/bstack-open-pr` (or leave ready for the user to review if there is no remote yet). Never auto-merge.
