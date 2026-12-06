# Agent brief — bstack

Short map for coding agents working on `bstack` itself.

## What this is

Global, repo-agnostic AI engineering overlay built on top of `pstack`, packaged in dual format (standard Agent Skills `skills/` + Antigravity `plugin.json`).

## Single sources of truth

| Concern | Authority | Notes |
|---------|-----------|-------|
| Domain glossary | [`CONTEXT.md`](CONTEXT.md) | Canonical terms only — no implementation |
| Active decisions (ADR) | [`docs/adr/`](docs/adr/) | Active decisions only (git keeps history); ADR changes (create/rewrite/delete) require human approval |
| Plugin manifest | [`plugin.json`](plugin.json) | Antigravity bundle metadata; no unknown top-level fields |
| Skills | [`skills/`](skills/) | `bstack`, `bstack-code-review`, `bstack-open-pr`, `bstack-init-repo`, `fine-tune-bstack` |

## Hard boundaries

1. **Global stays repo-agnostic** — Never edit skills in `bstack` to fit one target repository. Repository-specific rules belong in that repository via `fine-tune-bstack` ([ADR 0001](docs/adr/0001-global-engine-repo-local-gates.md)).
2. **Fail-closed on `pstack`** — `bstack`, `bstack-init-repo`, and `fine-tune-bstack` require `pstack` and must stop with install instructions if it is absent ([ADR 0002](docs/adr/0002-dual-format-opt-in-activation.md)).
3. **Never auto-merge** — No skill here may merge a PR automatically ([ADR 0003](docs/adr/0003-pr-merge-and-review-contract.md)).
4. **No always-on `rules/AGENTS.md`** — Keep `bstack` opt-in across all harnesses ([ADR 0002](docs/adr/0002-dual-format-opt-in-activation.md)).
