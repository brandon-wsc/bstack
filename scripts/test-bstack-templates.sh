#!/bin/bash
set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)
python3 - "$ROOT" <<'PY'
import json
import os
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
failures = []

def check(condition, message):
    if not condition:
        failures.append(message)

def read(path):
    return (root / path).read_text()

def fenced_after(text, marker, language):
    start = text.index(marker)
    match = re.search(rf'```{re.escape(language)}\n(.*?)\n```', text[start:], re.S)
    if not match:
        raise AssertionError(f'missing fenced block after {marker}')
    return match.group(1) + '\n'

pr_gate_template = read('skills/fine-tune-bstack/references/pr-gate.md')
for name in ['pr-gate.sh', 'pr-gate-check.sh', 'pr-gate-stamp.sh']:
    actual = read(f'.agents/hooks/{name}')
    embedded = fenced_after(pr_gate_template, f'## `.agents/hooks/{name}`', 'bash')
    check(embedded == actual, f'{name} template is not byte-identical')

for name in ['test-pr-gate.sh', 'check-review-receipt.py']:
    actual = read(f'scripts/{name}')
    reference = read(f'skills/fine-tune-bstack/references/{name}')
    check(reference == actual, f'{name} reference is not byte-identical')

for name in ['pr-gate.sh', 'pr-gate-check.sh', 'pr-gate-stamp.sh', 'test-pr-gate.sh', 'check-review-receipt.py']:
    path = root / ('.agents/hooks/' + name if name.startswith('pr-gate') else 'scripts/' + name)
    check(os.access(path, os.X_OK), f'{name} is not executable')

agents_template = json.loads(fenced_after(pr_gate_template, '### `.agents/hooks.json` (Antigravity)', 'json'))
cursor_template = json.loads(fenced_after(pr_gate_template, '### `.cursor/hooks.json` (Cursor)', 'json'))
check(agents_template == json.loads(read('.agents/hooks.json')), 'Antigravity wiring template drifted')
check(cursor_template == json.loads(read('.cursor/hooks.json')), 'Cursor wiring template drifted')
agents_command = agents_template['pr-gate']['PreToolUse'][0]['hooks'][0]['command']
check('.agents/hooks/pr-gate.sh' in agents_command and './hooks/pr-gate.sh' in agents_command, 'Antigravity wiring is not cwd tolerant')
check('pr-gate: hook script is missing or not executable.' in agents_command, 'Antigravity wiring does not deny when missing')
check(cursor_template['hooks']['beforeShellExecution'][0].get('failClosed') is True, 'Cursor wiring is not failClosed')
claude_template = json.loads(fenced_after(pr_gate_template, '### `.claude/settings.json`', 'json'))
check(claude_template == json.loads(read('.claude/settings.json')), 'Claude Code wiring template drifted')
claude_matcher = claude_template['hooks']['PreToolUse'][0]['matcher']
check(claude_matcher == '^(Bash|exec)$', 'Claude Code wiring does not cover Bash and exec shell tools')
claude_handler = claude_template['hooks']['PreToolUse'][0]['hooks'][0]
check(claude_handler.get('command') == 'bash', 'Claude Code wiring does not invoke the gate through bash')
check('${CLAUDE_PROJECT_DIR}/.agents/hooks/pr-gate.sh' in claude_handler.get('args', []), 'Claude Code wiring is not pinned to CLAUDE_PROJECT_DIR')
check(claude_handler.get('onFailure') == 'block', 'Claude Code wiring is not fail-closed')
check('async' not in claude_handler, 'Claude Code wiring must not run async (async hooks cannot block)')
for skill_dir in sorted((root / 'skills').iterdir()):
    if not skill_dir.is_dir():
        continue
    link = root / '.claude' / 'skills' / skill_dir.name
    check(link.is_symlink() and os.readlink(link) == f'../../skills/{skill_dir.name}', f'{skill_dir.name} is not bridged into .claude/skills')
check('.claude/settings.local.json' in read('.gitignore'), '.gitignore does not exclude the local Claude settings override')

fine_tune = read('skills/fine-tune-bstack/SKILL.md')
init_repo = read('skills/bstack-init-repo/SKILL.md')
for skill_name, text in [('fine-tune-bstack', fine_tune), ('bstack-init-repo', init_repo)]:
    check('test-pr-gate.sh' in text, f'{skill_name} does not install the pr-gate test reference')
    check('check-review-receipt.py' in text, f'{skill_name} does not install the receipt checker reference')
    check('byte-for-byte' in text, f'{skill_name} does not require byte-for-byte gate script copies')
    check('.claude/settings.json' in text, f'{skill_name} does not install the Claude Code hook wiring')

for label, path in [('repository CI', '.github/workflows/ci.yml'), ('CI template', 'skills/fine-tune-bstack/references/ci-and-templates.md')]:
    text = read(path)
    check('HEAD_REF: ${{ github.head_ref }}' in text, f'{label} does not pass head_ref through env')
    check("branch='${{ github.head_ref }}'" not in text and 'branch="${{ github.head_ref }}"' not in text, f'{label} interpolates head_ref into shell')
    check('scripts/test-pr-gate.sh' in text, f'{label} does not run the pr-gate matrix')
    if label == 'repository CI':
        check('scripts/test-bstack-templates.sh' in text, 'repository CI does not check template propagation')

ci_template_text = read('skills/fine-tune-bstack/references/ci-and-templates.md')
renovate_template = json.loads(fenced_after(ci_template_text, '## `renovate.json` (optional dependency updater)', 'json'))
check('config:best-practices' in renovate_template.get('extends', []), 'renovate template does not extend config:best-practices')
check(renovate_template.get('branchPrefix') == 'chore/', 'renovate template does not use chore/ branches')
check(renovate_template.get('semanticCommits') == 'enabled', 'renovate template does not enable semantic commits')
check(renovate_template.get('automerge') is False, 'renovate template does not disable automerge')
check(any(rule.get('minimumReleaseAge') == '3 days' for rule in renovate_template.get('packageRules', [])), 'renovate template does not enforce the 3-day cooldown')

bstack_skill = read('skills/bstack/SKILL.md')
required_policy = [
    'minimumReleaseAge: 4320',
    'min-release-age=3',
    'exclude-newer = "3 days"',
    'newest stable version',
    'stale version pins',
    'bypass the cooldown',
    'bstack-review-receipt',
    'bstack-code-review',
    'pr-gate-stamp.sh',
    'Never exempt bot PRs',
    'merging stays with the owner',
]
policy_surfaces = [
    ('bstack skill', bstack_skill, required_policy),
    ('fine-tune-bstack skill', fine_tune, required_policy),
    ('bstack-init-repo skill', init_repo, required_policy),
    ('CI template', ci_template_text, required_policy),
]
for label, text, required in policy_surfaces:
    check('minimum-release-age=10080' not in text, f'{label} still carries the old 7-day .npmrc cooldown')
    for token in required:
        check(token in text, f'{label} is missing {token!r}')
for label, text in [('bstack skill', bstack_skill), ('fine-tune-bstack skill', fine_tune), ('CI template', ci_template_text)]:
    check('stricter' in text and 'owner approval' in text, f'{label} lacks the preserve-or-approve guard for existing cooldowns and bots')
check('Preserve any stricter existing dependency cooldown' in fine_tune, 'fine-tune-bstack never-overwrite list omits dependency cooldowns and bots')

receipt_template = fenced_after(ci_template_text, '## `.github/workflows/review-receipt.yml` (trusted receipt check)', 'yaml')
receipt_workflow = read('.github/workflows/review-receipt.yml')
check(receipt_template == receipt_workflow, 'review-receipt workflow template drifted')
for label, text in [('repository receipt workflow', receipt_workflow), ('receipt workflow template', receipt_template)]:
    check('pull_request_target:' in text, f'{label} does not use pull_request_target')
    check('edited' in text, f'{label} does not revalidate edited PR bodies')
    check('scripts/check-review-receipt.py' in text, f'{label} does not run the review receipt check')
    check('ref: ${{ github.event.pull_request.base.sha }}' in text, f'{label} does not checkout the trusted base for receipt verification')
    check('github.event.pull_request.head.sha' in text, f'{label} does not pin the event head sha')
    check('github.event.pull_request.body' in text, f'{label} does not read the PR body through env')

review_skill = read('skills/bstack-code-review/SKILL.md')
open_pr_skill = read('skills/bstack-open-pr/SKILL.md')
check('bash .agents/hooks/pr-gate-stamp.sh <base>' in review_skill, 'code-review skill does not stamp through the helper')
check('never stamps' in review_skill, 'code-review skill does not forbid ad-hoc stamping')
check('bstack-review-receipt' in open_pr_skill, 'open-pr skill does not propagate the review receipt')
check('Never auto-merge' in open_pr_skill or 'never auto-merge' in open_pr_skill, 'open-pr skill lost the no-merge boundary')

readme = read('README.md')
check('## Harness coverage' in readme, 'README does not document harness coverage')
check('Claude Code' in readme and '.claude/settings.json' in readme, 'README does not document Claude Code wiring')
check('does not currently install' not in readme, 'README still claims Claude Code wiring is missing')
check('## License' in readme, 'README does not name the license')
check((root / 'LICENSE').is_file() and 'MIT License' in read('LICENSE'), 'MIT LICENSE is missing')

if failures:
    for failure in failures:
        print(f'FAIL {failure}')
    print(f'bstack template test failures: {len(failures)}')
    raise SystemExit(1)
print('PASS bstack templates and propagation are consistent')
PY
