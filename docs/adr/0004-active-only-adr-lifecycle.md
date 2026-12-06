# Active-only living ADR lifecycle with human approval

`bstack` treats code as the source of truth for *what* a system does and `docs/adr/` as an active-only record of *why* (no `Status` field, no `superseded` archives, and no appended amendment blocks — git keeps history). Refinements rewrite affected sections in place, replaced decisions record the dropped approach under `## Considered Options` in a new sequential ADR before deleting the old file and updating references, obsolete ADRs are pruned, and every ADR create, rewrite, or deletion requires explicit human approval.

## Considered Options

- **Nygard-style immutable / superseded ADRs**: preserves history in the folder, but stale `Proposed`/`superseded` files waste agent tokens and cause agents to reason from outdated or conflicting rules.
- **Unrestricted agent-driven ADR updates**: keeps docs fresh automatically, but risks silent drift where an agent weakens an architectural constraint to match code it wrote.

## Consequences

`bstack` and `bstack-init-repo` enforce the human-approval gate before touching `docs/adr/`, `bstack-code-review`'s Standards axis flags doc/ADR drift so the owner chooses whether to fix code or approve an ADR update, and existing ADRs (`0001`–`0003`) already match the status-free format.
