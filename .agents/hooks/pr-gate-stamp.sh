#!/bin/bash
set -u

base_ref=${1:-}
if [ -z "$base_ref" ]; then
  echo "pr-gate: usage: pr-gate-stamp.sh <base-ref>" >&2
  exit 1
fi

GIT_DIR=$(git rev-parse --git-dir 2>/dev/null) || {
  echo "pr-gate: not inside a git worktree — cannot write code-review stamp." >&2
  exit 1
}
base=$(git rev-parse --verify "${base_ref}^{commit}" 2>/dev/null) || {
  echo "pr-gate: cannot resolve base ref '$base_ref'." >&2
  exit 1
}
head=$(git rev-parse --verify HEAD 2>/dev/null) || {
  echo "pr-gate: cannot resolve HEAD." >&2
  exit 1
}
merge_base=$(git merge-base "$base" "$head" 2>/dev/null) || {
  echo "pr-gate: cannot compute merge-base of $base_ref and HEAD." >&2
  exit 1
}

hash=$(python3 - "$merge_base" "$head" <<'PY'
import hashlib, subprocess, sys
merge_base, head = sys.argv[1:3]

def canonical_diff_digest(raw):
    fields = raw.split(b"\0")
    if fields and fields[-1] == b"":
        fields.pop()
    if len(fields) % 2:
        raise ValueError("malformed raw diff")
    records = []
    for index in range(0, len(fields), 2):
        records.append(fields[index] + b"\0" + fields[index + 1] + b"\0")
    return hashlib.sha256(b"".join(sorted(records))).hexdigest(), records

result = subprocess.run(
    ["git", "diff-tree", "-r", "--full-index", "--no-renames", "--ignore-submodules=none", "-z", "--raw", merge_base, head],
    stdout=subprocess.PIPE,
    stderr=subprocess.PIPE,
)
if result.returncode != 0:
    raise SystemExit(1)
try:
    digest, records = canonical_diff_digest(result.stdout)
except ValueError:
    raise SystemExit(1)
if not records:
    raise SystemExit(1)
print(digest)
PY
) || {
  echo "pr-gate: refusing to stamp an empty diff, or python3/git diff-tree failed." >&2
  exit 1
}

stamp="$GIT_DIR/code-review-stamp"
tmp=$(mktemp "${stamp}.XXXXXX") || {
  echo "pr-gate: cannot create a temporary stamp file." >&2
  exit 1
}
python3 - "$tmp" "$base" "$head" "$merge_base" "$hash" <<'PY' || {
import json, sys
path, base, head, merge_base, digest = sys.argv[1:6]
with open(path, "w") as handle:
    json.dump({
        "version": 1,
        "base": base,
        "head": head,
        "merge_base": merge_base,
        "diff_sha256": digest,
    }, handle, separators=(",", ":"))
    handle.write("\n")
PY
  rm -f "$tmp"
  echo "pr-gate: python3 failed while writing the stamp." >&2
  exit 1
}
mv -f "$tmp" "$stamp" || {
  rm -f "$tmp"
  echo "pr-gate: cannot install the stamp." >&2
  exit 1
}

printf 'bstack-review-receipt: v1 head=%s merge_base=%s diff_sha256=%s\n' "$head" "$merge_base" "$hash"
