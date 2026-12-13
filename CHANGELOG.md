# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a
Changelog](https://keepachangelog.com/en/2.0.0/), and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- The desktop profile installs Android Studio and Flutter on AMD64 hosts, and
  Cursor on every desktop host. ARM64 hosts must pass
  `--skip-tags not-supported-on-arm64`.
- The first desktop apply downloads several gigabytes for each login user,
  and every later apply re-downloads the Cursor package.
- Every Linux host gets the Bun runtime, with `bun` and `bunx` on the PATH.
- `claude_code_config` imports the skill-factory skills into each login
  user's `sm` store, deploying none.
- Every Linux host gets the uv Python manager, with `uv` and `uvx` on the PATH.
- Every Linux host gets ShellCheck, with `shellcheck` on the PATH.
- Hosts in `claude_opinionated` get a skill-factory clone in
  `~/Documents/Cline/skill-factory` for each login user.
- `python3 -m scripts.init_dev` prepares a fresh clone for development on a
  provisioned VM.
- A pre-commit git hook rejects commits whose Python scripts fail ruff.
- A pre-commit git hook and `scripts/fast-gates.sh` reject GitHub Actions
  references not pinned to a commit SHA.
- `create-vm.yml -e swap_size_gb=<GB>` gives a Linux VM a swap file of that
  size; Docker and Windows VMs refuse it.
- `enable-swapfile.yml` opts an existing Linux VM into a swap file.

### Changed

- `configure-profile.yml` fails at preflight when `login_users` is undefined
  or empty.
- Roles that configure per-user state fail when `login_user_names` is
  undefined or empty.
- `perform-updates.yml` reports every tool that failed, and keeps updating the
  other tools when one upstream source is unavailable.
- `perform-updates.yml` refuses to run with `--check`, naming the reason.
- Tracked tools are declared in `playbooks/update-versions/vars/tools.yml`;
  adding a tool is one entry, and a malformed one fails at play start.
- The `rtk`, `beads_go`, `beads_rust` and `beads_viewer` roles fail when their
  version pin is not `MAJOR.MINOR.PATCH` with an optional leading `v`.
- The `bun` and `opencode` roles fail when the installed binary's `--version`
  output is not a version number, naming the binary to remove.
- The `bun` and `opencode` roles fail on a pre-release version pin, such as
  `bun-v1.2.3-canary`.
- **Breaking:** The `skill_manager` role disables `sm` skill auto-adopt and
  replaces each login user's `sm` config. Run `sm import` to adopt skills.
- **Breaking:** Only hosts in `claude_opinionated` get the ai-agent-workspace
  clone. Add a host to `claude_opinionated` to keep it.
- **Breaking:** The `nodejs` role installs Node.js 26. Existing hosts upgrade
  only after removing `/usr/local/bin/node` and re-running the role.
- **Breaking:** The `opencode` role installs OpenCode 2. Existing hosts upgrade
  only after removing `/usr/local/bin/opencode` and re-running the role.
- **Breaking:** The `android_studio` role reads its checksum pin from
  `android_cmdlinetools_sha1`. Rename host overrides of `android_cmdlinetools_sha256`.
- `scripts/fast-gates.sh` runs every fast gate that CI runs, the pre-commit
  hooks on all files included, and fails when a gate escapes discovery.
- `scripts/fast-gates.sh` reformats files in place when a hook fixes them, and
  needs the network on its first run.
- **Breaking:** `scripts/fast-gates.sh` needs the repository's `.venv/bin` on
  `PATH`, plus direnv and git. Put `.venv/bin` first on `PATH` before running it.
- **Breaking:** `scripts/ci-local.sh` is now `scripts/fast-gates.sh`; update
  scripts and aliases that call it.
- Molecule CI runs every scenario weekly and on each change, except changes
  that touch only files on its skip list.

### Removed

- `podman` role default `login_user_names: []` — callers must supply at least
  one user name.
- `query-versions.yml`. Run `perform-updates.yml` and read `git diff`: it
  reports the same drift, having already applied it.
- **Breaking:** `claude_code_config` links no ai-agent-workspace skill into
  `~/.claude/skills`. Unlink existing ones: `find ~/.claude/skills -maxdepth 1
  -lname '*/ai-agent-workspace/skills/*' -delete`.
- **Breaking:** The `nodejs` role links no `corepack` command. Install it with
  `npm install --global corepack`.

### Fixed

- `perform-updates.yml` fails, naming the file and pin, when a pin is missing
  or duplicated.
- `perform-updates.yml` fails, naming the repository and tag, when a tool's
  latest GitHub release lacks the asset that tool installs.
- `perform-updates.yml` fails, naming the tool, when a tool's fetch leaves the
  value an earlier tool fetched.
- The `rtk`, `beads_go`, `beads_rust` and `beads_viewer` roles upgrade an
  installed binary to the pinned version.
- The `bun` and `opencode` roles upgrade an installed version whose number
  merely contains the pin, such as `1.2.30` for pin `1.2.3`.
- The `android_studio` role downloads the SDK command-line tools again,
  verified by the SHA-1 that Google publishes.
- `perform-updates.yml` updates the `android_studio` pins again, reading them
  from Google's Android SDK repository index.
- `destroy-vm.yml` keeps the remaining hosts in `claude_opinionated`.

[Unreleased]: https://github.com/wonderbird/ansible-all-my-things/commits/main
