# bstack

Personal AI engineering practice overlay built on top of `pstack`, paired with a repo-adaptation workflow that turns conventions into mechanical gates.

## Language

**Overlay**:
The global, repo-agnostic skill layer that sits on top of `pstack` and defines cross-repo engineering defaults. Never edited to fit a single repository.
_Avoid_: preset, global config, pstack fork

**Structural Gate**:
A mechanical check committed inside a target repository — CI workflow, git hook, lint rule, or schema check — that enforces a convention without relying on prompt memory.
_Avoid_: soft rule, prompt reminder

**Self-Harness**:
A repository-local verification skill that drives the real application surface the way a user or caller does and captures observable evidence.
_Avoid_: unit suite, test helper

**Stamp**:
A diff-bound receipt written to a worktree's git directory recording the reviewed HEAD, base, merge-base, diff hash, and repository/base resolution inputs required before a PR may be opened.
_Avoid_: approval, marker, lock

**Review Receipt**:
The deterministic `bstack-review-receipt` line copied into a PR body and checked remotely against the PR's exact head, base, merge-base, and diff hash. It proves consistency between the receipt and diff, not cryptographically that a human-quality review happened.
_Avoid_: signature, attestation, merge approval

**Two-Axis Review**:
A diff review split into two independent, unmerged passes — Standards (repository rules and smell baseline) and Spec (requirements and scope) — so neither axis masks findings in the other.
_Avoid_: general review, combined review

**Live-Surface Evidence**:
Observable output from running the real application surface (HTTP, UI, CLI, or worker) started during verification, rather than unit tests or compilation alone.
_Avoid_: green build, unit pass
