#!/usr/bin/env bash
# Run every fast gate a commit must pass, locally and in CI.
#
# Two runners discover the gates, so no file lists them by hand:
# - pre-commit runs the lint hooks of .pre-commit-config.yaml on every tracked
#   file, also on changes that are not staged: ruff on the Python scripts, and
#   zizmor, which enforces the GitHub Actions pinning policy of ADR-007. A
#   hook that fixes a file, such as ruff-format, rewrites it in place and
#   fails; review and stage the fix.
#   zizmor checks the `# vX.Y.Z` comment of a pin only with a GitHub token in
#   GH_TOKEN. Without one, the script takes the token of a logged-in gh, or
#   warns that the check is skipped.
# - pytest: pytest.ini makes a plain run collect every test under scripts/,
#   and the tests in scripts/gate-discovery/ run each version-update harness
#   and the syntax check of the version-update playbook. Tests also fail when
#   a harness or a test file escapes discovery, or when a workflow step runs a
#   gate itself instead of through this script.
# The Fast Gates workflow (.github/workflows/fast-gates.yml) runs this script
# and names no gate of its own.
#
# CI also runs a check this script does not: the init_dev acceptance test. It
# takes minutes, downloads packages and collections, and writes to the
# developer's pip and pre-commit download caches, so a per-commit gate would
# be slow and would change the machine. Run it by name before pushing a
# change to init_dev; the init_dev README shows the command.
#
# No gate runs the version-update playbook against real upstreams, so a
# commit can pass every gate and still fail against one.
#
# Needs python3 with the packages of requirements.txt (put the repository's
# .venv/bin on PATH), and direnv and git, which the init_dev tests run. The
# first pre-commit run downloads the hooks, so it needs the network.
#
# Usage, from the repository root:
#   ./scripts/fast-gates.sh
#   git rebase -i --exec './scripts/fast-gates.sh' <base>   # every commit
#
# ANSIBLE_PLAYBOOK may name an ansible-playbook outside PATH (a scratch venv).
set -euo pipefail

cd "$(dirname "$0")/.."

# Check every tool first: pytest would otherwise stop on an import error or a
# missing executable that does not say how to fix it.
if ! python3 -c 'import pre_commit, pytest, yaml' 2>/dev/null; then
  echo "fast-gates: python3 lacks pre-commit, pytest or PyYAML. Put the" \
       "repository's .venv/bin on PATH, or run:" \
       "python3 -m pip install -r requirements.txt" >&2
  exit 1
fi
for tool in direnv git; do
  if ! command -v "$tool" >/dev/null; then
    echo "fast-gates: $tool is missing; the init_dev tests run it. Install it" \
         "as scripts/init_dev/ci_prerequisites.yml does." >&2
    exit 1
  fi
done

# Only zizmor needs the token, so only pre-commit gets one taken from gh.
token="${GH_TOKEN:-}"
if [ -z "$token" ] && command -v gh >/dev/null; then
  token=$(gh auth token 2>/dev/null) || token=""
fi
if [ -z "$token" ]; then
  echo "fast-gates: WARNING: no GitHub token, so zizmor skips the check of" \
       "the version comments of action pins. Set GH_TOKEN, or run" \
       "gh auth login." >&2
fi

echo "== python3 -m pre_commit run --all-files"
# zizmor rejects an empty GH_TOKEN, so pass the variable only with a value.
env -u GH_TOKEN ${token:+"GH_TOKEN=$token"} \
  python3 -m pre_commit run --all-files --show-diff-on-failure
echo "== python3 -m pytest"
python3 -m pytest
echo "== fast-gates: all gates passed"
