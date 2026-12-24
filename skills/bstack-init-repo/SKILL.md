---
name: bstack-init-repo
description: "Initialize a brand-new repository from scratch with bstack structural gates (git init -b main, AGENTS.md, CONTEXT.md, docs/adr, pr-gate hooks, CI conventions + gitleaks, initial commit, gh repo create, and GitHub squash-only repo settings). Never mutates global bstack."
triggers: [user]
---

# bstack init repo

Bootstrap a **brand-new** repository from zero with `bstack`'s structural gates and GitHub settings. For an **existing** repository, use `/fine-tune-bstack` instead.

**Hard rule:** Never edit global `bstack` files. Reuse templates from [`../fine-tune-bstack/references/pr-gate.md`](../fine-tune-bstack/references/pr-gate.md) and [`../fine-tune-bstack/references/ci-and-templates.md`](../fine-tune-bstack/references/ci-and-templates.md) instead of duplicating them.

## 0. Prerequisites (fail closed)

Check that `pstack` is installed (look for `poteto-mode` and `create-verification-skill` in available skills or `~/.gemini/config/plugins/pstack`, `~/.config/devin/skills/poteto-mode`, `~/.agents/skills/poteto-mode`).

If `pstack` is missing, **stop immediately** and reply with:

> `bstack-init-repo` requires `pstack`. Install `pstack` first (https://github.com/cursor/plugins/tree/main/pstack), run `/setup-pstack`, then retry `/bstack-init-repo`.

## 1. Confirm repo parameters

Ask only what the user has not already stated (never guess visibility for a new GitHub repo):
1. **Repo name & local path** (e.g. `~/Projects/<name>`).
2. **GitHub visibility**: `public` or `private` (or local-only for now).
3. **Primary stack**: TS/JS (`pnpm`), Python (`uv`/`pip`), Go, Rust, or generic.
4. **Optional gates** to include now vs defer to `/fine-tune-bstack` later (dependency updater, contract-drift, CRAP/complexity or path-tiered coverage, boundary lint, advisory `audit-gate`).

## 2. Scaffold locally on `main`

1. Create directory and initialize git:
   ```bash
   mkdir -p <path> && git -C <path> init -b main
   ```
2. Write stack hygiene files:
   - Appropriate `.gitignore` for the selected stack.
   - If using `pnpm`, create `pnpm-workspace.yaml` with `minimumReleaseAge: 4320` (3-day release cooldown, in minutes).
   - If using `npm`, create `.npmrc` with `min-release-age=3` (3-day release cooldown, in days).
   - If using `uv`, add `exclude-newer = "3 days"` under `[tool.uv]` in `pyproject.toml`.
   - Record in `AGENTS.md`: prefer the newest stable version that has cleared the cooldown; do not copy stale version pins. Security fixes may bypass the cooldown through a package exclusion or the updater's security-update path.
3. Load [`../fine-tune-bstack/references/pr-gate.md`](../fine-tune-bstack/references/pr-gate.md) and [`../fine-tune-bstack/references/ci-and-templates.md`](../fine-tune-bstack/references/ci-and-templates.md), copy [`../fine-tune-bstack/references/test-pr-gate.sh`](../fine-tune-bstack/references/test-pr-gate.sh) and [`../fine-tune-bstack/references/check-review-receipt.py`](../fine-tune-bstack/references/check-review-receipt.py) byte-for-byte into `scripts/`, and write the Core structural gates:
   - `AGENTS.md` (SSOT map + Hard Boundaries + quick commands)
   - `CONTEXT.md` (empty glossary header ready for domain modeling)
   - `docs/adr/.gitkeep` (only write an initial ADR after the user explicitly approves it)
   - `.github/pull_request_template.md` (`poteto-mode` briefing + `ADR:` / `Breaking:`)
   - `.github/workflows/ci.yml` (`conventions`, `pr_gate`, and `gitleaks`, plus any selected optional stack jobs) and `.github/workflows/review-receipt.yml` (trusted `pull_request_target` receipt check)
   - `.agents/hooks/pr-gate.sh`, `.agents/hooks/pr-gate-check.sh`, `.agents/hooks/pr-gate-stamp.sh`, `scripts/test-pr-gate.sh`, `scripts/check-review-receipt.py` (`chmod +x`), and harness wiring (`.agents/hooks.json`, `.cursor/hooks.json`, `.claude/settings.json`)
4. If the dependency updater gate was selected, write `renovate.json` at the repository root from [`../fine-tune-bstack/references/ci-and-templates.md`](../fine-tune-bstack/references/ci-and-templates.md). Tell the user the Renovate GitHub App must be installed on the repository. A bot PR is not merge-ready until an agent checks out the branch, runs `/bstack-code-review`, runs `.agents/hooks/pr-gate-stamp.sh <base>`, and adds the printed `bstack-review-receipt` line to the PR body. Never exempt bot PRs from the receipt check; merging stays with the owner.

## 3. Verify locally and make the initial commit

1. Run syntax and fail-closed checks on the hook scripts:
   ```bash
   bash -n <path>/.agents/hooks/pr-gate.sh <path>/.agents/hooks/pr-gate-check.sh <path>/.agents/hooks/pr-gate-stamp.sh
   (cd <path> && scripts/test-pr-gate.sh)
   ```
2. Stage and create the initial commit on `main`:
   ```bash
   git -C <path> add .
   git -C <path> commit -m "chore(repo): initialize repository with bstack structural gates"
   ```
3. Verify `pr-gate-check.sh` fails closed before any stamp exists:
   ```bash
   (cd <path> && bash .agents/hooks/pr-gate-check.sh) # expect exit 1: code-review has not run
   ```

## 4. Create GitHub remote and configure merge settings

Skip this step if the user chose local-only.

1. Create the repository and push `main`:
   ```bash
   gh repo create <owner>/<name> --<public|private> --source <path> --remote origin --push
   ```
2. Configure squash-only PR merges using PR title and body (matching ADR 0003) and auto-delete merged branches:
   ```bash
   gh api -X PATCH repos/<owner>/<name> \
     -F allow_squash_merge=true \
     -F allow_merge_commit=false \
     -F allow_rebase_merge=false \
     -F delete_branch_on_merge=true \
     -f squash_merge_commit_title=PR_TITLE \
     -f squash_merge_commit_message=PR_BODY
   ```
   Confirm the returned fields match. Note to the user that `main` branch protection can be turned on once the first PR runs CI, and that `Review receipt matches diff` must be a required check when the receipt is meant to block merge. The same protection must require branches to be up to date before merging, or use a merge queue with equivalent revalidation, because the receipt check does not rerun merely when the base branch moves.

## 5. Hand back

Report:
- Local path, GitHub URL (if created), and verified hook/settings results.
- Remind the user: once the first runnable entry point exists, run `pstack`'s `/create-verification-skill` (or `/fine-tune-bstack`) to add a `verify-<app>` self-harness.
