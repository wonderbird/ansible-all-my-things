# Technical Debt Register

This document collects known technical debt and accepted risks in the project.
Each entry records the context, the risk, and why it was accepted or deferred.

New entries are appended as they are identified, typically during code reviews.
Resolved entries are deleted from this file entirely rather than kept with a
`Resolved` status — git history is the record of what was once tracked and how
it was resolved.

## Entry format

Each entry uses the following fields:

- **ID** — sequential identifier, e.g. `TD-001`
- **Title** — short description
- **Category** — `Accepted Risk` or `Technical Debt`
- **Severity** — `Critical`, `High`, `Medium`, or `Low`
- **Affected file(s)** — file references
- **Description** — what the issue is and why it matters
- **Mitigation** — controls that reduce the risk today
- **Status** — `Open` or `Wont-fix`. Resolved entries are deleted from this
  file entirely, not marked `Resolved` — git history is the record.
- **Date added**

---

## TD-002 — Playbooks contain direct tasks instead of only orchestrating roles

- **Category:** Technical Debt
- **Severity:** High
- **Affected file(s):**
  - [playbooks/setup-basics.yml](../../playbooks/setup-basics.yml)
  - [playbooks/setup-desktop-apps.yml](../../playbooks/setup-desktop-apps.yml)
  - [playbooks/setup-desktop.yml](../../playbooks/setup-desktop.yml)
  - [playbooks/setup-homebrew.yml](../../playbooks/setup-homebrew.yml)
  - [playbooks/setup-keyring.yml](../../playbooks/setup-keyring.yml)
  - [playbooks/setup-users.yml](../../playbooks/setup-users.yml)
  - [playbooks/tasks/setup-chromium.yml](../../playbooks/tasks/setup-chromium.yml)
  - [playbooks/tasks/setup-vscode.yml](../../playbooks/tasks/setup-vscode.yml)
  - [playbooks/tasks/setup-git.yml](../../playbooks/tasks/setup-git.yml)
- **Date added:** 2026-03-12

### TD-002: Description

Constitution Principle II (Role-First Organisation) requires that everything a
fresh host must get to be correct lives in a role; a playbook may hold tasks,
handlers or templates only for precondition assertions, procedures and
user-environment transfer. The six playbooks listed above and the three task
files they share pre-date the ratification of the constitution (2026-03-11)
and configure managed hosts directly. The `reboot-if-required.yml` import in
`setup-basics.yml` is a one-shot action and stays allowed.

When the constitution was ratified, no refactoring migration was performed. New
work continued to follow the pre-existing pattern: commit `85acad9` added the
`.bash_profile must exist` task directly to `playbooks/setup-users.yml` — the
first post-ratification addition that violates Principle II. Every subsequent
task added directly to a playbook will compound this debt.

### TD-002: Mitigation

The playbooks are functional and tested. The debt does not affect correctness
today; it affects modularity, reusability, and independent testability of
capabilities. No new playbook-level tasks should be added until the affected
playbook is refactored into a role.

### TD-002: Status

Open — to be addressed as part of a dedicated refactoring effort. Each playbook
should be migrated to a corresponding role in `roles/` one at a time, following
the testing procedure in `CONTRIBUTING.md`.

---

## TD-003 — Unpinned package versions across installation roles

- **Category:** Accepted Risk
- **Severity:** Low
- **Affected file(s):**
  - [roles/google_chrome/tasks/main.yml](../../roles/google_chrome/tasks/main.yml)
  - [roles/cursor_ide/tasks/main.yml](../../roles/cursor_ide/tasks/main.yml)
  - [roles/claude_code/tasks/main.yml](../../roles/claude_code/tasks/main.yml)
  - [roles/android_studio/tasks/main.yml](../../roles/android_studio/tasks/main.yml)
- **Date added:** 2026-03-13

### TD-003: Description

All four installation roles install the latest available version of their
respective package (`google-chrome-stable`, Cursor IDE, Claude Code,
`android-studio`) rather than a pinned, reproducible version. A package update
that introduces a breaking change or regression will be silently applied on the
next playbook run, and a re-run on the same machine will install a different
version than the original run.

This violates strict package-level idempotency: running the playbook twice
against the same machine at different points in time may produce different
installed versions.

The `android_studio` role uses `community.general.snap` which provides
native idempotency: a second run against the same machine reports `ok` (never
`changed`) when the snap is already installed at any revision. However, fresh
machines provisioned at different times may receive different snap revisions,
as snap version pinning is not supported by this role. Additionally, snapd
automatically refreshes installed snaps in the background, so the installed
Android Studio version can change on any machine at any time without a
playbook run.

### TD-003: Mitigation

Developer workstation tooling is expected to track the latest stable release.
The risk of a breaking update is low and recovery is fast (re-run with the
previous version pinned or wait for a patch release). Pinning would require
a maintenance process to update pinned versions regularly, which is not
justified for this use case.

### TD-003: Status

Open — accepted risk for developer workstation tooling.

---

## TD-004 — setup-vscode.yml uses outdated apt source and shell patterns

- **Category:** Technical Debt
- **Severity:** Medium
- **Affected file(s):**
  - [playbooks/tasks/setup-vscode.yml](../../playbooks/tasks/setup-vscode.yml)
- **Date added:** 2026-03-14

### TD-004: Description

`setup-vscode.yml` predates the patterns established in `roles/google_chrome`
and has several issues:

- Uses `apt_repository` (writes a deprecated one-liner `.list` file) instead
  of `ansible.builtin.deb822_repository`. The VS Code installer then renames
  the file to `.sources` — the role relies on this installer side-effect rather
  than managing the format directly.
- The `shell` task that converts the GPG key has no `changed_when: false`,
  causing it to report "changed" on every run where the guard condition is true.
- A standalone `apt: update_cache: yes` task always reports "changed",
  violating idempotency on consecutive runs.
- Uses bare module names (`stat`, `get_url`, `shell`, `copy`, `apt`) instead
  of FQCN (`ansible.builtin.*`), which is required by current Ansible best
  practices and linting.
- Installs `apt-transport-https`, a legacy transitional package that has been
  a no-op since Ubuntu 18.04 (apt has built-in HTTPS support). The
  `roles/google_chrome` role does not install this package; `setup-vscode.yml`
  should follow the same approach when migrated to a role.

### TD-004: Mitigation

The playbook is functional. The idempotency issues only manifest before VS Code
is installed (first run). Subsequent runs are unaffected by the `update_cache`
issue because the stat guard skips the problematic tasks.

### TD-004: Status

Open — to be addressed when `setup-vscode.yml` is migrated to a role (see TD-002).

---

## TD-005 — cursor_ide role uses bare module names and downloads on every run

- **Category:** Technical Debt
- **Severity:** Medium
- **Affected file(s):**
  - [roles/cursor_ide/tasks/main.yml](../../roles/cursor_ide/tasks/main.yml)
- **Date added:** 2026-03-14

### TD-005: Description

The `cursor_ide` role has two issues:

- Uses bare module names (`get_url`, `apt`, `file`, `copy`, `debug`,
  `set_fact`, `blockinfile`) instead of FQCN (`ansible.builtin.*`).
- `get_url` downloads `cursor.deb` on every playbook run with no idempotency
  guard. The subsequent `apt: deb:` install is idempotent, but the network
  download is not — it hits the Cursor API endpoint unnecessarily on every run.

The desktop play of `playbooks/configure-profile-roles.yml` applies this role,
so the unguarded download costs roughly 197 MB on every desktop apply.

### TD-005: Mitigation

The role is functional. The redundant download is a minor inefficiency rather
than a correctness issue. FQCN is a style concern with no runtime impact.

### TD-005: Status

Open — address FQCN and download guard in a dedicated refactor.

---

## TD-006 — No ansible-lint configured

- **Category:** Technical Debt
- **Severity:** Medium
- **Affected file(s):** entire repository
- **Date added:** 2026-03-14

### TD-006: Description

The project has no `ansible-lint` setup. Several issues found during manual
review of `setup-vscode.yml` and `roles/cursor_ide` (bare module names,
missing `changed_when`, deprecated modules, spurious "changed" on idempotent
runs) would have been caught automatically by `ansible-lint` at commit time.

Without linting, code quality regressions in new roles and playbooks are only
caught during manual review or test runs.

### TD-006: Mitigation

None currently. Issues are caught through manual review only.

### TD-006: Ideas for solution

- Add `ansible-lint` to the Python `requirements.txt`.
- Add a `.ansible-lint` config file with a suitable profile (`basic` to start,
  tightening over time).
- Wire it into a pre-commit hook or a CI step so it runs automatically on
  every commit.

### TD-006: Status

Open — introducing ansible-lint will initially produce findings against existing
playbooks. Recommended approach: start with the `basic` profile and suppress
existing violations with `# noqa` annotations or profile relaxation until they
are fixed as part of TD-002, TD-004, and TD-005.

---

## TD-007 — No integrity check on the Google signing key download

- **Category:** Accepted Risk
- **Severity:** Medium
- **Affected file(s):** [roles/google_chrome/tasks/main.yml](../../roles/google_chrome/tasks/main.yml)
- **Date added:** 2026-03-14

### TD-007: Description

The Google apt signing key is fetched from
`https://dl-ssl.google.com/linux/linux_signing_key.pub`
via `ansible.builtin.get_url` without a `checksum:` parameter. This key is
installed into the system-wide apt keyring and subsequently authenticates all
packages delivered from the Google apt repository. A compromise of Google's CDN
or a TLS bypass could deliver a tampered key, enabling installation of malicious
packages on every future `apt` run.

This is the same class of risk as an unverified installer script running under
the user's account, but the artifact differs: that risk concerned an executable
script; this entry concerns a GPG public key that controls apt package trust.
The blast radius and resolution path are independent.

### TD-007: Mitigation

HTTPS transport provides the primary protection: the TLS connection to
`dl-ssl.google.com` prevents in-transit modification and authenticates the
server's identity. This is the same trust model used by the official Chrome
installation instructions published by Google.

Additionally, the key is only downloaded once — the `.sources` file footprint
guard (`when: not google_chrome_sources_file.stat.exists`) prevents
re-downloading on subsequent runs.

### TD-007: Ideas for solution

- Add a `checksum:` parameter to the `get_url` task once Google publishes a
  stable checksum for the signing key file.
- Alternatively, verify the GPG key fingerprint after import using
  `gpg --fingerprint` and fail the play if it does not match the expected value.

### TD-007: Status

Open — accepted risk. Revisit if Google publishes a checksum for the signing
key, or if a key fingerprint verification step is added to the role.

---

## TD-008 — Chromium backup has no guard for a missing profile directory

- **Category:** Technical Debt
- **Severity:** Low
- **Affected file(s):** [playbooks/backup/chromium-settings.yml](../../playbooks/backup/chromium-settings.yml)
- **Date added:** 2026-03-27

### TD-008: Description

`playbooks/backup/chromium-settings.yml` passes the Chromium profile path
directly to `include_tasks: backup.yml` without first checking whether the
directory exists. If Chromium is not installed (or its snap profile directory
is absent), the `archive` module receives a non-existent path and the play
fails instead of skipping gracefully.

This gap was discovered during the implementation of the Google Chrome backup
(`playbooks/backup/google-chrome-settings.yml`), which adds a `stat` guard and
a `debug` notification as the correct pattern. The Chromium playbook was not
fixed in the same change to keep the changeset focused.

### TD-008: Mitigation

Chromium is always installed on the target desktop host (`hobbiton`), so the
missing directory condition does not arise in practice today. The risk is
limited to hypothetical runs against a host where Chromium has been removed.

### TD-008: Ideas for solution

Apply the same `stat` + `when:` + `debug` pattern used in
`google-chrome-settings.yml`:

```yaml
- name: Check if Chromium profile exists
  stat:
    path: "/home/{{ backup_user }}/snap/chromium/common/chromium/Default"
  register: chromium_profile

- name: Notify that no Chromium profile was found
  debug:
    msg: "No Chromium profile found — skipping backup."
  when: not chromium_profile.stat.exists

- include_tasks: backup.yml
  when: chromium_profile.stat.exists
  vars:
    ...
```

### TD-008: Status

Open — to be fixed in a dedicated commit or as part of a future backup
hardening pass.

---

## TD-009 — Google publishes SHA-1 for cmdline-tools, not SHA-256

- **Category:** Accepted Risk
- **Severity:** Medium
- **Affected file(s):**
  - [roles/android_studio/defaults/main.yml](../../../roles/android_studio/defaults/main.yml)
  - [roles/android_studio/tasks/main.yml](../../../roles/android_studio/tasks/main.yml)
  - [playbooks/update-versions/tasks/parse-android-index.yml](../../../playbooks/update-versions/tasks/parse-android-index.yml)
- **Date added:** 2026-04-03

### TD-009: Description

Google's Android SDK repository index
(`https://dl.google.com/android/repository/repository2-3.xml`) is the only
place Google publishes a digest for the cmdline-tools ZIP, and it publishes
a SHA-1 only. The Android Studio download page names neither the build nor
a digest. SHA-1 is cryptographically broken for collision resistance: a
motivated attacker who can influence Google's CDN could in theory produce a
malicious ZIP with the same SHA-1 checksum as the legitimate one.

The `android_studio` role uses `checksum: "sha1:…"` in the `get_url` task,
matching the only checksum Google publishes. There is no SHA-256
alternative available from the trusted source.

### TD-009: Mitigation

HTTPS transport to `dl.google.com` provides the primary protection against
in-transit substitution. The SHA-1 checksum guards against storage
corruption only. This is the same HTTPS-transport-only trust model accepted
for TD-007 (Google's Chrome signing key).

The risk is further constrained by the developer-workstation threat model:
exploiting a SHA-1 collision against Google's CDN is a nation-state-level
capability and outside the realistic threat model for a personal workstation
provisioning tool.

### TD-009: Ideas for solution

- Monitor whether Google publishes a SHA-256 checksum for future
  cmdline-tools builds and switch to it when available.
- Computing our own SHA-256 was rejected; see
  [roles/android_studio/DESIGN.md](../../../roles/android_studio/DESIGN.md).

### TD-009: Status

Open — accepted risk. Revisit when Google publishes SHA-256 checksums for
cmdline-tools downloads.

---

## TD-010 — `destination_beneath_home` used as arcroot anchor, not destination

- **Category:** Technical Debt
- **Severity:** Low
- **Affected file(s):**
  - [playbooks/backup/claude-settings.yml](../../playbooks/backup/claude-settings.yml)
  - [playbooks/restore/claude-settings.yml](../../playbooks/restore/claude-settings.yml)
  - [playbooks/restore/restore.yml](../../playbooks/restore/restore.yml)
- **Date added:** 2026-06-01

### TD-010: Description

`playbooks/restore/claude-settings.yml` passes `destination_beneath_home: '.claude/projects'`
to `restore.yml`. A developer reading this expects restored files to land under
`~/.claude/projects/`; they actually land under `~/.claude/`. The parameter is
being used as an arcroot anchor — `restore.yml` computes
`dest = dirname(destination_beneath_home)` — not as a literal destination path.

Root cause: narrowing the backup path to `~/.claude/projects` and
`~/.claude/keybindings.json` shifts the tar arcroot from `~/` to `~/.claude/`.
Because `restore.yml` derives the restore destination as
`dest = dirname(destination_beneath_home)`, the value `.claude/projects` was
chosen to make `dirname` equal `.claude`, anchoring the extract to the correct
directory. No comment explains this indirection, so the parameter value
misleads any future developer who reads it.

### TD-010: Ideas for solution

Two approaches exist:

- **Option A — Narrow by exclusion:** keep `backup path: ~/.claude` and exclude
  everything except `projects/` and `keybindings.json`. The arcroot stays at
  `~/`, so `destination_beneath_home: .claude` reads correctly as a literal
  destination. Trade-off: a deny-list is fragile — new files added under
  `~/.claude/` are silently included unless the exclusion list is updated.
- **Option B — Explicit dest parameter:** extend `restore.yml` to accept an
  explicit `dest` variable that bypasses the `dirname` computation entirely.
  Callers set the true destination directly; the arcroot hack becomes
  unnecessary.

### TD-010: Status

Open — no correctness impact today; risk is limited to misleading future
developers. Resolve as part of a backup/restore refactor.

---

## TD-011 — Backup scripts lack application installation guard

- **Category:** Technical Debt
- **Severity:** Low
- **Affected file(s):**
  - [playbooks/backup/chromium-settings.yml](../../playbooks/backup/chromium-settings.yml)
  - [playbooks/backup/claude-settings.yml](../../playbooks/backup/claude-settings.yml)
  - [playbooks/backup/cursor-settings.yml](../../playbooks/backup/cursor-settings.yml)
  - [playbooks/backup/google-chrome-settings.yml](../../playbooks/backup/google-chrome-settings.yml)
  - [playbooks/backup/home-folder-files.yml](../../playbooks/backup/home-folder-files.yml)
  - [playbooks/backup/keyring.yml](../../playbooks/backup/keyring.yml)
  - [playbooks/backup/vscode-settings.yml](../../playbooks/backup/vscode-settings.yml)
- **Date added:** 2026-06-03

### TD-011: Description

None of the backup scripts listed above check whether the target application is
installed before attempting to archive its files. If an application is absent
from the host, the `archive` module receives non-existent paths and the play
fails with a tar error instead of skipping gracefully.

`playbooks/backup/rtk-settings.yml` was the first backup script to address this,
using a `stat`-based file-existence guard. However, a file-existence check is
weaker than an installation check: it silently skips backup when files are
unexpectedly absent (corruption, wrong user, first-run before any history
exists), and can produce partial archives when only some files are present. The
correct pattern is to check for the application binary first (`which <app>` or
equivalent), skip the entire play gracefully if not installed, and fail loud if
installed but files are missing.

### TD-011: Ideas for solution

Use `playbooks/backup/rtk-settings.yml` as the reference implementation. That
script was updated (ahead of this debt being addressed) to replace the
file-existence guard with a binary installation check — the correct pattern to
follow for each script listed above.

For each affected script:

1. Add an `ansible.builtin.command` task (e.g. `which chromium`, `which code`,
   `which cursor`) with `failed_when: false` and `changed_when: false` to detect
   installation.
2. Set a boolean fact from the return code.
3. Gate the entire backup on that fact: skip gracefully when not installed, fail
   with an explicit error message when installed but files are missing.

The `home-folder-files.yml` and `keyring.yml` scripts back up host-level artefacts
(dotfiles, GNOME keyring) that are not tied to an installable binary; for these,
a `stat` guard on the specific paths is the appropriate substitute.

### TD-011: Status

Open — to be addressed per-script. Priority matches the source backup hardening
work.

---

## TD-012 — android_studio, flutter, cursor_ide lack Molecule scenarios

- **Category:** Technical Debt
- **Severity:** Medium
- **Affected file(s):**
  - [roles/android_studio/tasks/main.yml](../../roles/android_studio/tasks/main.yml)
  - [roles/flutter/tasks/main.yml](../../roles/flutter/tasks/main.yml)
  - [roles/cursor_ide/tasks/main.yml](../../roles/cursor_ide/tasks/main.yml)
  - [playbooks/configure-profile-roles.yml](../../playbooks/configure-profile-roles.yml)
- **Date added:** 2026-09-23

### TD-012: Description

The desktop play of `playbooks/configure-profile-roles.yml` applies the
`android_studio`, `flutter` and `cursor_ide` roles. None of the three has a
`molecule/` directory. Until that changes, a regression in any of them is
caught by an operator on a real desktop host rather than by a local test run.

`flutter` and `cursor_ide` can be exercised in a container, so Principle II
obliges a scenario for each, and neither obligation is met today. Both
scenarios are deferred, not waived. Wiring the roles into the desktop play
changed which playbook applies them, not any task inside them, and writing two
full create → prepare → converge → idempotence → verify → destroy scenarios was
judged disproportionate to that change. The `flutter` scenario additionally
needs an AMD64 runner the project does not have. Both deferrals are tracked in
this register and nowhere else: no open issue and no review checkpoint carries
them. Each is discharged by one Molecule scenario covering the full lifecycle
above — one for `flutter` and one for `cursor_ide`. "Ideas for solution" below
states what each scenario must cover.

`android_studio` carries no scenario for a different reason. The role installs
Android Studio as a classic snap (`community.general.snap`, `classic: true`),
snapd requires systemd as PID 1, and no `molecule.yml` in this repository runs
systemd, `/sbin/init` or a privileged container. Building that harness for a
single role is disproportionate to what the scenario would verify, so the role
is validated on a local VM per
[docs/architecture/concepts/testing.md](../concepts/testing.md) instead. The
exemption is accepted debt rather than a settled decision: it ends if the
install design changes. An install method that needs no init system removes the
obstacle, and the maintainer may revisit that design.

This entry also records a governance deviation: the Complexity Tracking record
for the wiring work was written after its implementation was committed, not
before it. Every deviation that record covers — the two deferrals, the
`android_studio` exemption, and the fact that no task of the three roles ran
before commit — is recorded in full, here and in the pull request.

### TD-012: Ideas for solution

Write each deferred scenario per the `ansible-molecule-testing` skill, which
is the authoritative source for the scenario file contract:

- `flutter` — `converge.yml` sets `login_user_names` in its `vars:` block and
  `prepare.yml` creates those users with home directories. The interesting case
  is idempotence: the role decides what to re-extract by comparing
  `~/flutter/.ansible_installed_version` against `flutter_version`. The role
  also runs `ansible.builtin.systemd` with `daemon_reload: true`, and no
  scenario in this repository runs an init system, so this task needs a
  decision before the scenario can pass.
- `cursor_ide` — the seed `argv.json` now lives in `roles/cursor_ide/files/`,
  so it resolves from a scenario as it does from a playbook. Verify that the
  seed is written only where a user has none.

`android_studio` needs no scenario while it installs a classic snap. If that
install design changes, re-evaluate the obligation under Principle II.

### TD-012: Status

Open — this register is the only place the two deferrals are tracked. Each is
discharged by one Molecule scenario: one for `flutter`, one for `cursor_ide`.
The `flutter` scenario needs an AMD64 runner the project does not have. The
`android_studio` exemption stands until the role's install design changes.

---

## TD-013 — Roles overwrite a user's configuration files on every run

- **Category:** Technical Debt
- **Severity:** Medium
- **Affected file(s):**
  - [roles/tmux/tasks/configure.yml](../../roles/tmux/tasks/configure.yml)
  - [roles/skill_manager/tasks/main.yml](../../roles/skill_manager/tasks/main.yml)
- **Date added:** 2026-11-18

### TD-013: Description

Constitution Principle II requires a role that writes a configuration file into
a user's home directory to create it only if it is missing, or to merge only
the keys it requires. A user's own version of the file, e.g. one put back by
`playbooks/restore/`, must survive every later run.

Two roles copy a whole file unconditionally, so each configure run replaces the
user's version with the role's default and reports a change:

- `tmux` writes `~/.tmux.conf` and `~/.gitmux.conf`.
- `skill_manager` writes `~/.skill-manager/config.toml`.

The roles that already comply show both accepted patterns: `cursor_ide` seeds
`~/.cursor/argv.json` with `force: no`, and `claude_code` and
`claude_code_config` merge their keys into `~/.claude/settings.json`.

### TD-013: Mitigation

None. A user who changed one of these files restores it again after each
`configure-profile.yml` run.

### TD-013: Ideas for solution

- `tmux` — seed both files with `force: false`, or move the settings the
  project needs into a file the user's `.tmux.conf` sources.
- `skill_manager` — the file exists to disable auto-adopt; merge only that key,
  e.g. with `community.general.ini_file` if the TOML stays flat enough, or seed
  the file with `force: false`.

Each fix needs a Molecule check that a user's own file survives a second run.

### TD-013: Status

Open.
