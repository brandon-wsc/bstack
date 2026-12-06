# Repo-local `pr-gate` hook templates

Write these files into the target repository and `chmod +x .agents/hooks/pr-gate.sh .agents/hooks/pr-gate-check.sh`.

## `.agents/hooks/pr-gate.sh`

Supports Antigravity (`PreToolUse`), Devin (`PreToolUse`), and Cursor (`beforeShellExecution`). Rewrites `gh pr create` to run through `pr-gate-check.sh` inside the active worktree's shell so worktree `HEAD` is resolved accurately.

```bash
#!/bin/bash
set -u

input=$(cat)

GH_PR_CREATE_INVOCATION_RE='(^|[;&|`$(])[[:space:]]*gh[[:space:]]+pr[[:space:]]+create([^[:alnum:]_-]|$)'
WRAP_TO='\1 bash "$(git rev-parse --show-toplevel)/.agents/hooks/pr-gate-check.sh" gh pr create\2'

antigravity_event=$(printf '%s' "$input" | jq -r '.hookEventName // empty' 2>/dev/null)
devin_event=$(printf '%s' "$input" | jq -r '.hook_event_name // empty' 2>/dev/null)

if [ -n "$antigravity_event" ]; then
  [ "$antigravity_event" = "PreToolUse" ] || exit 0
  harness="antigravity"
  cmd=$(printf '%s' "$input" | jq -r '.toolCall.args.CommandLine // empty')
elif [ -n "$devin_event" ]; then
  [ "$devin_event" = "PreToolUse" ] || exit 0
  harness="devin"
  cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
else
  harness="cursor"
  cmd=$(printf '%s' "$input" | jq -r '.command // empty' 2>/dev/null)
fi

[ -n "$cmd" ] || exit 0
printf '%s' "$cmd" | grep -qE "$GH_PR_CREATE_INVOCATION_RE" || exit 0

rewrite_command() {
  printf '%s' "$cmd" | sed -E "s#$GH_PR_CREATE_INVOCATION_RE#$WRAP_TO#g"
}

case "$harness" in
  antigravity)
    jq -n --arg c "$(rewrite_command)" \
      '{decision: "ask", reason: "PR gate: verifying code-review stamp before gh pr create", overwrite: {CommandLine: $c}}'
    ;;
  devin)
    jq -n --arg c "$(rewrite_command)" \
      '{hookSpecificOutput: {hookEventName: "PreToolUse", updatedInput: {command: $c}}}'
    ;;
  cursor)
    cd "${DEVIN_PROJECT_DIR:-.}" || exit 0
    reason=$(bash .agents/hooks/pr-gate-check.sh 2>&1) || {
      jq -n --arg r "$reason" \
        '{permission: "deny", agent_message: $r, user_message: "Blocked: run /bstack-code-review on the branch diff before creating the PR."}'
      exit 0
    }
    echo '{"permission": "allow"}'
    ;;
esac

exit 0
```

## `.agents/hooks/pr-gate-check.sh`

Strictly verifies `code-review-stamp == HEAD` in the worktree where `gh pr create` executes.

```bash
#!/bin/bash
set -u

GIT_DIR=$(git rev-parse --git-dir 2>/dev/null) || {
  echo "pr-gate: not inside a git worktree — cannot verify code-review stamp." >&2
  exit 1
}
HEAD=$(git rev-parse HEAD 2>/dev/null) || {
  echo "pr-gate: cannot resolve HEAD — cannot verify code-review stamp." >&2
  exit 1
}

stamp="$GIT_DIR/code-review-stamp"
if [ ! -f "$stamp" ]; then
  echo "pr-gate: code-review has not run on this branch — run /bstack-code-review." >&2
  exit 1
fi
if [ "$(cat "$stamp")" != "$HEAD" ]; then
  echo "pr-gate: code-review stamped $(cat "$stamp"), which is not HEAD ($HEAD) — re-run /bstack-code-review." >&2
  exit 1
fi

[ $# -eq 0 ] || exec "$@"
```

## Harness wiring

### `.agents/hooks.json` (Antigravity)

```json
{
  "pr-gate": {
    "PreToolUse": [
      {
        "matcher": "run_command",
        "hooks": [
          {
            "type": "command",
            "command": "./hooks/pr-gate.sh",
            "timeout": 10
          }
        ]
      }
    ]
  }
}
```

### `.devin/hooks.v1.json` (Devin)

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "exec",
        "hooks": [
          {
            "type": "command",
            "command": ".agents/hooks/pr-gate.sh",
            "timeout": 10
          }
        ]
      }
    ]
  }
}
```

### `.cursor/hooks.json` (Cursor)

```json
{
  "version": 1,
  "hooks": {
    "beforeShellExecution": [
      {
        "command": ".agents/hooks/pr-gate.sh"
      }
    ]
  }
}
```
