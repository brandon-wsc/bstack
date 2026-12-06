# Global engine vs repo-local structural gates

`bstack` ships as a global, repo-agnostic overlay that is never mutated for an individual repository. Repository-specific rules and mechanical enforcement (`AGENTS.md`, `pr-gate` hooks, CI gates, and a `verify-<app>` self-harness) live inside each target repository and are scaffolded or upgraded via `fine-tune-bstack` in an additive PR, with precedence strictly ordered as `repo AGENTS.md > bstack > pstack`.

## Considered Options

- **Mutate global `bstack` per repo**: pollutes other repositories and breaks portability across machines.
- **Copy all skills (`code-review`, `open-pr`) into every repo**: creates drift across repositories whenever practices evolve.

## Consequences

Global skills (`bstack`, `bstack-code-review`, `bstack-open-pr`) must read target-repo metadata (`AGENTS.md`, default branch, spec sources) dynamically rather than hardcoding repo assumptions, while `fine-tune-bstack` never overwrites existing repository conventions.
