---
name: bstack-code-review
description: "Repo-agnostic Matt Pocock two-axis code review (Standards + Fowler smell baseline vs Spec) via two parallel read-only subagents. Stamps the reviewed HEAD and diff on branch-diff mode to satisfy repo-local pr-gate hooks, and flags high-risk diffs for advisory /interrogate."
---

# bstack code review

Review a diff on two independent axes — **Standards** and **Spec** — using two parallel read-only subagents so neither axis pollutes the other. Report both axes separately without merging or reranking.

## Scope

Default: branch diff against the repo's integration branch (`git diff <base>...HEAD`, three-dot merge-base to `HEAD`).

Resolve `<base>` in order:
1. Integration branch named in the repo's `AGENTS.md` or `docs/EXECUTION.md` (e.g. `origin/dev`), or `origin/release/vX.Y` when on a release-line hotfix.
2. Otherwise `origin/main` (fallback `origin/master`).

A caller may pass another fixed point (`<point>...HEAD`) for an ad-hoc review. Ad-hoc mode reports findings and **never stamps**, since `pr-gate` only accepts a full branch-diff review.

## Steps

### 1. Pin the diff

Run `git fetch origin` for `<base>`, then `git log <base>..HEAD --oneline` and `git diff <base>...HEAD`. Confirm `<base>` resolves (`git rev-parse <base>`) and the diff is non-empty. Fail early here if the ref is invalid or the diff is empty.

### 2. Find the spec

Resolve in order (stop at the first hit):
1. `Closes #N` or `#N` in commit subjects or branch slug → `gh issue view N`.
2. An ADR in `docs/adr/` referenced by the branch/commits or touched by the diff.
3. Relevant section of `docs/PRD.md`, `docs/STATUS.md`, or `docs/ROADMAP.md`.
4. The task brief given by the caller.

If no spec exists, skip the Spec subagent and note that in the report.

### 3. Gather standards sources

Collect paths that exist in the repo: root `AGENTS.md`, any nested `AGENTS.md` covering touched files, `CONTEXT.md`, `docs/EXECUTION.md`, `docs/TESTING.md`, and any `docs/adr/` or domain docs touching the changed area.

Always include the **smell baseline** below under two rules:
- **The repo overrides.** A documented repo standard wins; suppress any smell the repo endorses.
- **Always a judgement call.** Each smell is a heuristic, not a hard violation. Skip anything tooling/CI already enforces.

Smell baseline (*what it is* → *how to fix*):
- **Mysterious Name**: a name does not reveal what it does or holds. → rename it; if no honest name comes, the design is murky.
- **Duplicated Code**: the same logic shape in more than one hunk or file. → extract the shared shape and call it from both.
- **Feature Envy**: a method reaches into another object's data more than its own. → move the method onto the data it envies.
- **Data Clumps**: the same fields/params keep travelling together. → bundle them into one type.
- **Primitive Obsession**: a primitive or string standing in for a domain concept. → give the concept its own small type.
- **Repeated Switches**: the same `switch`/`if`-cascade on the same type recurs. → polymorphism or one shared map/table.
- **Shotgun Surgery**: one logical change forces scattered edits across files. → gather what changes together into one module.
- **Divergent Change**: one file is edited for several unrelated reasons. → split so each module changes for one reason.
- **Speculative Generality**: abstraction or params added for needs the spec does not have. → delete it and inline back.
- **Message Chains**: long `a.b().c().d()` navigation the caller should not depend on. → hide the walk behind one method.
- **Middle Man**: a function or class that mostly delegates onward. → remove it and call the target directly.
- **Refused Bequest**: an implementer ignores or overrides most of what it inherits. → drop inheritance and compose.
- **Request-Time Derived State**: a read path recomputes over corpus-scale data whose inputs change only on writes or the clock. → materialize at write/reconcile time so read cost stays bounded.

### 4. Spawn both read-only subagents in parallel

Use a read-only subagent profile (`research` in Antigravity, `subagent_explore` in Devin, or the harness equivalent). Subagents do not inherit repo docs — inline the file paths, diff command, commit list, and smell baseline.

- **Standards prompt**: pass the diff command, commit list, standards-source paths, and full smell baseline. Ask for: *(a) every violation of a documented repo standard (cite file + rule); (b) doc/ADR drift — behavior or contract changes that contradict or leave stale/broken links in `AGENTS.md`, `CONTEXT.md`, or active `docs/adr/` (flag so the owner decides whether to fix code or approve an ADR/doc update); (c) any baseline smell (name it + quote hunk). Documented breaches and unresolved ADR contradictions can be blocking; baseline smells are judgement calls overridden by repo docs. Skip anything tooling enforces. Under 400 words.*
- **Spec prompt** (only if a spec was found): pass the diff command, commit list, and spec content/path. Ask for: *(a) spec requirements missing or partial; (b) behavior not asked for (scope creep); (c) requirements implemented incorrectly. Quote the spec line for each finding. Under 400 words.*

### 5. Aggregate and check high-risk trigger

Present findings under `## Standards` and `## Spec` verbatim or lightly cleaned — **never merge or rerank them**. End with a one-line summary: finding counts per axis and the worst issue on each axis.

A finding that weakens a hard boundary or misses a spec requirement is **blocking** — fix and re-run before stamping.

**Advisory adversarial trigger (never blocks stamp)**: if the diff touches DB migrations/schemas, auth or security boundaries, concurrency or state-machine transitions, or sensitive paths named in `AGENTS.md`, append:

```text
adversarial review triggered — run /interrogate
```

### 6. Stamp the reviewed diff (branch-diff mode only)

Only when reviewing the full branch diff (`<base>...HEAD`) and the report is clean or every finding has been resolved/accepted, stamp through the repo-local helper:

```bash
bash .agents/hooks/pr-gate-stamp.sh <base>
```

The helper writes a JSON stamp binding `HEAD`, the resolved base, their merge-base, a hash of the reviewed diff, and the git configuration inputs that influence repository and base resolution. Save its printed `bstack-review-receipt` line for `/bstack-open-pr`. Any new commit, amend, or rebase invalidates the stamp and requires re-running `/bstack-code-review`.

If neither `.agents/hooks/pr-gate-check.sh` nor `.agents/hooks/pr-gate-stamp.sh` exists, the repository has no pr-gate; skip stamping and say so. If exactly one of them exists, the gate is partial; stop and ask the owner to run `/fine-tune-bstack` to upgrade or repair the legacy gate. Do not write legacy HEAD-only stamps.
