#!/bin/bash
set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
failures=0

pass() {
  printf 'PASS %s\n' "$1"
}

fail() {
  printf 'FAIL %s\n' "$1"
  failures=$((failures + 1))
}

ok() {
  if [ "$1" -eq 0 ]; then
    pass "$2"
  else
    fail "$2"
  fi
}

FIXTURE="$TMP/repo"
git init -q -b main "$FIXTURE"
git -C "$FIXTURE" config user.email test@example.com
git -C "$FIXTURE" config user.name Test
printf 'one\n' > "$FIXTURE/file.txt"
git -C "$FIXTURE" add file.txt
git -C "$FIXTURE" commit -qm initial
git -C "$FIXTURE" switch -qc feat/test
printf 'two\n' >> "$FIXTURE/file.txt"
git -C "$FIXTURE" add file.txt
git -C "$FIXTURE" commit -qm change
mkdir -p "$FIXTURE/.agents/hooks"
cp "$ROOT"/.agents/hooks/pr-gate*.sh "$FIXTURE/.agents/hooks/" 2>/dev/null || true
chmod +x "$FIXTURE"/.agents/hooks/pr-gate*.sh 2>/dev/null || true

BASE=$(git -C "$FIXTURE" rev-parse main)
HEAD=$(git -C "$FIXTURE" rev-parse HEAD)
MERGE_BASE=$(git -C "$FIXTURE" merge-base main HEAD)

diff_hash() {
  git -C "$FIXTURE" diff --no-color --no-ext-diff --full-index "$MERGE_BASE" "$HEAD" |
    python3 -c 'import hashlib,sys; print(hashlib.sha256(sys.stdin.buffer.read()).hexdigest())'
}

stamp_json() {
  local hash=$1
  python3 - "$BASE" "$HEAD" "$MERGE_BASE" "$hash" <<'PY'
import json, sys
print(json.dumps({
    "version": 1,
    "base": sys.argv[1],
    "head": sys.argv[2],
    "merge_base": sys.argv[3],
    "diff_sha256": sys.argv[4],
}, separators=(",", ":")))
PY
}

write_stamp() {
  stamp_json "$1" > "$FIXTURE/.git/code-review-stamp"
}

run_check() {
  (cd "$FIXTURE" && bash .agents/hooks/pr-gate-check.sh) >$TMP/pr-gate-check.out 2>$TMP/pr-gate-check.err
}

expect_check_fail() {
  run_check
  rc=$?
  [ "$rc" -ne 0 ]
  ok $? "$1"
}

expect_check_pass() {
  run_check
  rc=$?
  [ "$rc" -eq 0 ]
  ok $? "$1"
}

payload_for() {
  python3 - "$1" "$2" "$3" <<'PY'
import json, sys
harness, command, cwd = sys.argv[1:4]
if harness == "cursor":
    payload = {"hook_event_name": "beforeShellExecution", "command": command, "cwd": cwd, "workspace_roots": [cwd]}
elif harness == "devin":
    payload = {"hook_event_name": "PreToolUse", "tool_input": {"command": command, "workdir": cwd}, "cwd": cwd}
else:
    payload = {"hookEventName": "PreToolUse", "cwd": cwd, "toolCall": {"name": "run_command", "args": {"CommandLine": command}}}
print(json.dumps(payload), end="")
PY
}

classify_outcome() {
  python3 -c 'import json, sys
raw = sys.stdin.read()
if not raw.strip():
    print("allowed")
    raise SystemExit
try:
    data = json.loads(raw)
except Exception:
    print("invalid")
    raise SystemExit
decision = str(data.get("decision", "")).lower()
permission = str(data.get("permission", "")).lower()
if decision in {"block", "deny"} or permission == "deny":
    print("protected")
    raise SystemExit
rewritten = ""
specific = data.get("hookSpecificOutput") or {}
rewritten += str((specific.get("updatedInput") or {}).get("command", ""))
rewritten += str((data.get("overwrite") or {}).get("CommandLine", ""))
if "pr-gate-check.sh" in rewritten:
    print("protected")
elif decision in {"allow", "approve", "auto_approve"} or permission == "allow":
    print("allowed")
else:
    print("invalid")'
}

run_hook() {
  local harness=$1 command=$2 cwd=$3
  payload_for "$harness" "$command" "$cwd" | bash "$ROOT/.agents/hooks/pr-gate.sh" 2>$TMP/pr-gate-hook.err | classify_outcome
}

expect_hook_protected() {
  outcome=$(run_hook "$1" "$2" "$3")
  [ "$outcome" = protected ]
  ok $? "$4"
}

expect_hook_usable() {
  outcome=$(run_hook "$1" "$2" "$3")
  [ "$outcome" = allowed ] || [ "$outcome" = protected ]
  ok $? "$4"
}

expect_hook_allowed() {
  outcome=$(run_hook "$1" "$2" "$3")
  [ "$outcome" = allowed ]
  ok $? "$4"
}

rm -f "$FIXTURE/.git/code-review-stamp"
expect_check_fail "missing stamp is rejected"

git -C "$FIXTURE" rev-parse HEAD > "$FIXTURE/.git/code-review-stamp"
expect_check_fail "legacy HEAD-only stamp is rejected"

write_stamp 0000000000000000000000000000000000000000000000000000000000000000
expect_check_fail "wrong diff hash is rejected"

if [ -f "$FIXTURE/.agents/hooks/pr-gate-stamp.sh" ]; then
  stamp_output=$(cd "$FIXTURE" && bash .agents/hooks/pr-gate-stamp.sh main 2>$TMP/pr-gate-stamp.err)
  rc=$?
  [ "$rc" -eq 0 ]
  ok $? "stamp helper writes a stamp"
  if [ "$rc" -eq 0 ]; then
    expected_hash=$(diff_hash)
    python3 - "$FIXTURE/.git/code-review-stamp" "$BASE" "$HEAD" "$MERGE_BASE" "$expected_hash" <<'PY' >/dev/null
import json, sys
path, base, head, merge_base, expected_hash = sys.argv[1:6]
data = json.load(open(path))
assert data["version"] == 1
assert data["base"] == base
assert data["head"] == head
assert data["merge_base"] == merge_base
assert data["diff_sha256"] == expected_hash
PY
    ok $? "stamp binds head, merge base, and diff hash"
    printf '%s\n' "$stamp_output" | grep -q "^bstack-review-receipt: v1 head=$HEAD merge_base=$MERGE_BASE diff_sha256=$expected_hash$"
    ok $? "stamp helper prints a review receipt"
    expect_check_pass "valid stamp is accepted"
  fi
else
  fail "stamp helper exists"
fi

write_stamp "$(diff_hash)"
printf 'three\n' >> "$FIXTURE/file.txt"
git -C "$FIXTURE" add file.txt
git -C "$FIXTURE" commit -qm later
expect_check_fail "a commit after stamping is rejected"
git -C "$FIXTURE" reset -q --hard HEAD~1

rm -f "$FIXTURE/.git/code-review-stamp"
for harness in cursor devin antigravity; do
  while IFS= read -r command; do
    expect_hook_protected "$harness" "$command" "$FIXTURE" "$harness intercepts: $command"
  done <<'MATRIX'
gh pr create --fill
/usr/bin/gh pr create --fill
command gh pr create --fill
"gh" pr create --fill
bash -c 'gh pr create --fill'
env -u GH_TOKEN gh pr create --fill
gh api -X POST repos/o/r/pulls -f title=x
MATRIX
  expect_hook_allowed "$harness" "git status" "$FIXTURE" "$harness allows non-PR shell commands"
done

if [ -f "$FIXTURE/.agents/hooks/pr-gate-stamp.sh" ]; then
  (cd "$FIXTURE" && bash .agents/hooks/pr-gate-stamp.sh main >/dev/null) 2>/dev/null || true
  for harness in cursor devin antigravity; do
    expect_hook_usable "$harness" "gh pr create --fill" "$FIXTURE" "$harness accepts a valid stamp in payload cwd"
  done
fi

if [ -f "$ROOT/scripts/check-review-receipt.py" ]; then
  if [ -f "$FIXTURE/.agents/hooks/pr-gate-stamp.sh" ]; then
    receipt=$(cd "$FIXTURE" && bash .agents/hooks/pr-gate-stamp.sh main 2>/dev/null)
    printf '%s\n' "$receipt" > "$TMP/pr-body"
    python3 "$ROOT/scripts/check-review-receipt.py" --repo "$FIXTURE" --base main --head HEAD --body-file "$TMP/pr-body" >/dev/null 2>&1
    ok $? "review receipt checker accepts a matching receipt"
    printf 'no receipt\n' > "$TMP/pr-body"
    python3 "$ROOT/scripts/check-review-receipt.py" --repo "$FIXTURE" --base main --head HEAD --body-file "$TMP/pr-body" >/dev/null 2>&1
    [ $? -ne 0 ]
    ok $? "review receipt checker rejects a missing receipt"
  fi
else
  fail "review receipt checker exists"
fi

python3 - "$ROOT" <<'PY' >/dev/null
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
devin = json.loads((root / ".devin/hooks.v1.json").read_text())
assert "hooks" not in devin
assert "PreToolUse" in devin
cursor = json.loads((root / ".cursor/hooks.json").read_text())
hook = cursor["hooks"]["beforeShellExecution"][0]
assert hook.get("failClosed") is True
agents = json.loads((root / ".agents/hooks.json").read_text())
command = agents["pr-gate"]["PreToolUse"][0]["hooks"][0]["command"]
assert command == "./hooks/pr-gate.sh"
PY
ok $? "harness wiring is loadable and fail-closed"

python3 - "$ROOT" <<'PY' >/dev/null
import pathlib, sys
root = pathlib.Path(sys.argv[1])
for path in [root / ".github/workflows/ci.yml", root / "skills/fine-tune-bstack/references/ci-and-templates.md"]:
    text = path.read_text()
    assert "HEAD_REF: ${{ github.head_ref }}" in text
    assert "branch='${{ github.head_ref }}'" not in text
    assert "scripts/test-pr-gate.sh" in text
    assert "check-review-receipt.py" in text
PY
ok $? "CI templates avoid branch interpolation and run gate checks"

python3 - "$ROOT" <<'PY' >/dev/null
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
template = (root / "skills/fine-tune-bstack/references/pr-gate.md").read_text()
for name in ["pr-gate.sh", "pr-gate-check.sh", "pr-gate-stamp.sh"]:
    actual = (root / ".agents/hooks" / name).read_text()
    marker = f"## `.agents/hooks/{name}`"
    assert marker in template
    section = template.split(marker, 1)[1]
    match = re.search(r"```bash\n(.*?)\n```", section, re.S)
    assert match, name
    assert match.group(1) + "\n" == actual, name
PY
ok $? "installed hooks match the fine-tune templates"

[ -f "$ROOT/LICENSE" ]
ok $? "license file exists"

printf 'pr-gate test failures: %s\n' "$failures"
[ "$failures" -eq 0 ]
