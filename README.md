# bstack

Personal AI engineering practice overlay built on top of [`pstack`](https://github.com/cursor/plugins/tree/main/pstack).

`bstack` keeps your cross-repo engineering preferences in one global, repo-agnostic bundle, and pairs them with `/fine-tune-bstack` to install **structural gates** (`AGENTS.md`, CI checks, `pr-gate` hooks, and a `verify-<app>` self-harness) into any target repository.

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
| `/bstack-code-review` | Matt Pocock two-axis parallel review (**Standards + Fowler smells** vs **Spec**) with strict `HEAD` stamping and semantic high-risk `/interrogate` trigger. |
| `/bstack-open-pr` | Branch check → `/bstack-code-review` stamp → `gh pr create` with ASCII-only Conventional Commit title, `poteto-mode` briefing body, and `ADR:`/`Breaking:` footer. Posts URL and stops; never auto-merges. |
| `/fine-tune-bstack` | Audits the current repo and opens an additive `chore/fine-tune-bstack` PR with repo-local structural gates (`AGENTS.md`, `pr-gate` hook, CI gates, and `pstack`'s `/create-verification-skill`). Never mutates global `bstack`. |

## Quick Start in a New Repo

1. Install `pstack` (and run `/setup-pstack`) and `bstack`.
2. In your repository, run `/fine-tune-bstack` to scaffold or upgrade repo-local structural gates.
3. For feature/fix work, start tasks with `/bstack`.
4. Before opening a PR, run `/bstack-open-pr`.
