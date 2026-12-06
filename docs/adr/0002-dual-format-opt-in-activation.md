# Dual-format packaging, opt-in activation, and fail-closed pstack dependency

`bstack` uses standard `skills/<name>/SKILL.md` layout at the repo root alongside an Antigravity `plugin.json` manifest, keeps activation opt-in (`/bstack`) instead of shipping an always-on `rules/AGENTS.md`, and fails closed when `pstack` is not installed.

## Considered Options

- **Always-on `rules/AGENTS.md` inside the plugin**: only works in Antigravity, adds token noise to casual chats, and encourages relying on prompt text instead of repo-local structural gates.
- **Warn-and-continue when `pstack` is absent**: silently degrades verification and review rigor on fresh machines instead of prompting immediate `pstack` setup.

## Consequences

Every harness gets identical opt-in behavior from `skills/`, Antigravity users still get one-toggle plugin install, and a missing `pstack` stops execution immediately with explicit setup instructions.
