#!/bin/bash
set -u

fail() {
  echo "pr-gate: $1" >&2
  exit 1
}

command -v python3 >/dev/null 2>&1 || fail "python3 is required to verify the code-review stamp."

GIT_DIR=$(git rev-parse --git-dir 2>/dev/null) || fail "not inside a git worktree — cannot verify code-review stamp."
HEAD=$(git rev-parse HEAD 2>/dev/null) || fail "cannot resolve HEAD — cannot verify code-review stamp."

stamp="$GIT_DIR/code-review-stamp"
[ -f "$stamp" ] || fail "code-review has not run on this branch — run /bstack-code-review."

python3 - "$stamp" "$HEAD" <<'PY' || exit 1
import hashlib, json, subprocess, sys

stamp_path, head = sys.argv[1:3]

def fail(message):
    print(f"pr-gate: {message}", file=sys.stderr)
    raise SystemExit(1)

try:
    data = json.loads(open(stamp_path).read())
except (OSError, json.JSONDecodeError):
    fail("code-review stamp is malformed — re-run /bstack-code-review.")

if not isinstance(data, dict) or data.get("version") != 1:
    fail("code-review stamp is not a v1 stamp — re-run /bstack-code-review.")

required = ("base", "head", "merge_base", "diff_sha256")
if any(not isinstance(data.get(key), str) or not data.get(key) for key in required):
    fail("code-review stamp is missing required fields — re-run /bstack-code-review.")

if data["head"] != head:
    fail(f"code-review stamped head {data['head']}, which is not HEAD ({head}) — re-run /bstack-code-review.")

def git(*args):
    result = subprocess.run(["git", *args], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if result.returncode != 0:
        fail("cannot recompute the reviewed diff — re-run /bstack-code-review.")
    return result.stdout

merge_base = git("merge-base", data["base"], head).decode().strip()
if merge_base != data["merge_base"]:
    fail(
        f"code-review stamp merge-base {data['merge_base']} does not match "
        f"{data['base']}...HEAD ({merge_base}) — re-run /bstack-code-review."
    )

diff = git("diff", "--no-color", "--no-ext-diff", "--full-index", merge_base, head)
digest = hashlib.sha256(diff).hexdigest()
if digest != data["diff_sha256"]:
    fail("code-review stamp diff hash does not match the current diff — re-run /bstack-code-review.")
PY

[ $# -eq 0 ] || exec "$@"
