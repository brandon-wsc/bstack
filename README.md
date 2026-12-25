# bstack

Personal AI engineering practice overlay built on top of [`pstack`](https://github.com/cursor/plugins/tree/main/pstack).

`bstack` keeps your cross-repo engineering preferences in one global, repo-agnostic bundle, and pairs them with `/bstack-init-repo` and `/fine-tune-bstack` to install **structural gates** (`AGENTS.md`, CI checks, `pr-gate` hooks, and a `verify-<app>` self-harness) into any target repository.

## Prerequisites

`bstack` depends on **`pstack`** and fails closed when it is not installed. Install `pstack` first and run `/setup-pstack` to configure your model profiles.

## Install

### Agent Skills CLI (Cursor, Devin, Claude Code, Antigravity)

```bash
npx skills add brandon-wsc/bstack
```

### Antigravity Plugin (one-toggle bundle)

Clone or symlink this repo into your Antigravity plugins directory:

```bash
git clone https://github.com/brandon-wsc/bstack.git ~/.gemini/config/plugins/bstack
```

Then enable **bstack** in Antigravity Customizations.

## Included Skills

| Skill | Purpose |
|-------|---------|
| `/bstack` | Core engineering mode overlaying `/poteto-mode` (precedence: `repo AGENTS.md > bstack > pstack`). |
| `/bstack-code-review` | Matt Pocock two-axis parallel review (**Standards + Fowler smells** vs **Spec**) with diff-bound review stamping and semantic high-risk `/interrogate` trigger. |
| `/bstack-open-pr` | Branch check → `/bstack-code-review` stamp → `gh pr create` with ASCII-only Conventional Commit title, `poteto-mode` briefing body, and `ADR:`/`Breaking:` footer. Babysits CI and review threads to green/merge-ready; never auto-merges. |
| `/bstack-init-repo` | Bootstraps a brand-new repository from scratch (`git init -b main`, Core structural gates, initial commit, `gh repo create`, and GitHub squash-only settings). |
| `/fine-tune-bstack` | Audits an existing repo and opens an additive `chore/fine-tune-bstack` PR with repo-local structural gates (`AGENTS.md`, `pr-gate` hook, CI gates, and `pstack`'s `/create-verification-skill`). Never mutates global `bstack`. |

## Harness coverage

`pr-gate` wiring covers Antigravity, Cursor, and Claude Code/Devin through one shared `.claude/settings.json` — its `PreToolUse` matcher `^(Bash|exec)$` fires the gate on Claude Code's `Bash` tool and Devin's `exec` tool, `onFailure: "block"` fails closed when the hook script is missing, crashing, or timing out, and current Devin CLI imports the same file natively through `read_config_from.claude` (the standalone `.devin/hooks.v1.json` wiring is gone; one file serves both harnesses). In this repository, `.claude/skills/*` symlinks bridge the `skills/` sources so Claude Code discovers them locally. The hook is an orchestration guardrail, not a sandbox: shell indirection or a non-gh API client can bypass local command interception, and Claude Code Monitor-issued shell commands escape the local gate and rely on the remote receipt check. It denies configured aliases when their exact expansion creates a pull request or runs arbitrary shell, denies any command that both invokes `gh` and sets `GH_CONFIG_DIR=`/`XDG_CONFIG_HOME=` inline, and fails closed on non-literal `gh` invocations while gh cannot be consulted; unknown `gh` subcommands and extensions are otherwise left to normal `gh` behavior. Its own tools resolve from a fixed directory list rather than the session PATH, it ignores `git replace` objects, and it denies a create whose base disagrees with `git ls-remote origin`. The separate trusted `review-receipt` workflow is the remote consistency check for PRs opened outside or around a wired shell hook; require its `Review receipt matches diff` check in branch protection when it should block merge. Also require branches to be up to date before merging, or use a merge queue with equivalent revalidation, because a base branch can otherwise move after the receipt check passes. The receipt is a deterministic consistency proof, not cryptographic evidence that a review happened: anyone with local shell access can run the stamper. Its security value is that an unstamped diff, a post-review-altered diff, or a mismatching PR base cannot reuse a valid receipt, not that a malicious operator cannot choose to stamp unreviewed work. Within a wired worktree, post-review repository/base resolution changes also invalidate the local stamp.

## License

MIT. See [LICENSE](LICENSE).

## Quick Start in a New Repo

1. Install `pstack` (and run `/setup-pstack`) and `bstack`.
2. For a brand-new repo, run `/bstack-init-repo`; for an existing repo, run `/fine-tune-bstack`.
3. For feature/fix work, start tasks with `/bstack`.
4. Before opening a PR, run `/bstack-open-pr`.
