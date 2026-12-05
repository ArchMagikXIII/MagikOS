# AGENT.md

The operating contract for anyone, human or agent, changing this repository. It is
the authority on style, naming, testing, and git conventions; `docs/` explains how
the system is shaped and `manual/` explains it to end users. Where this file and a
skill or doc disagree, this file wins.

## Task guides

Deeper instructions for specific kinds of work live in `agents/skills/`. Read the
matching guide before starting:

- [`agents/skills/command-metadata.md`](agents/skills/command-metadata.md) - adding or changing commands in `bin/`
- [`agents/skills/install-scripts.md`](agents/skills/install-scripts.md) - working under `install/` or on system/user setup commands
- [`agents/skills/shell-dev.md`](agents/skills/shell-dev.md) - editing the Quickshell desktop under `shell/`
- [`agents/skills/icon-font.md`](agents/skills/icon-font.md) - adding branded glyphs to `default/fonts/magikos/magikos.ttf`
- [`agents/skills/acceptance-tests.md`](agents/skills/acceptance-tests.md) - writing or running graphical acceptance tests under `test/acceptance.d/`
- [`agents/skills/visual-verification.md`](agents/skills/visual-verification.md) - verifying any change with a visual effect in the running UI
- [`agents/skills/migrations.md`](agents/skills/migrations.md) - creating or changing migrations under `migrations/`

## Repository shape

| Path | What lives there |
|---|---|
| `installer/` | The installers (`magikos-install`, plus the Debian path) |
| `install/` | Sourced setup logic, package manifests, hardware and per-distro helpers |
| `bin/` | Every `magikos-*` command; the filename is the CLI route |
| `shell/` | The Quickshell desktop (QML), including the menu plugin |
| `default/` | Files planted into `/etc/skel` and `$MAGIKOS_PATH` |
| `config/` | Default configs copied into `~/.config/` |
| `migrations/` | Timestamp-named upgrade steps run by `magikos-update` |
| `test/` | Automated suites (`test/all`, `test/cli`, `test/shell`, `test/acceptance.d`) |
| `docs/` | Reference on how the system is shaped, for people working on the codebase |
| `manual/` | End-user documentation, published; never codebase internals |
| `themes/`, `wallpapers/` | Shipped appearance assets |

## Documentation layout

Three documentation trees, split by genre and audience:

- `agents/skills/` - task procedure ("do this when doing X"), for anyone working on the codebase
- `docs/` - reference on how the system is shaped (file layout, update pipeline, theming, shell architecture); skills link here for depth
- `manual/` - end-user documentation for using Magikos, published; never codebase internals

## Style

- In markdown documents (`plans/`, `docs/`, `manual/`), write full lines — no hard wrapping at 80 columns; break only at structural boundaries like headings and list items
- Two spaces for indentation, no tabs
- Use bash 5 conditionals: use `[[ ]]` for string/file tests and `(( ))` for numeric tests
- In `[[ ]]`, don't quote variables, but do quote string literals when comparing values (e.g., `[[ $branch == "dev" ]]`)
- Prefer `(( ))` over numeric operators inside `[[ ]]` (e.g., `(( count < 50 ))`, not `[[ $count -lt 50 ]]`)
- Prefer a full `if`/`else` conditional for simple two-path control flow; don't rely on `exec` or `exit` in one branch to make following statements unreachable
- For strings/paths with spaces, quote them instead of escaping spaces with `\ ` (e.g., `"$APP_DIR/Disk Usage.desktop"`, not `$APP_DIR/Disk\ Usage.desktop`)
- Shebangs must use `#!/bin/bash` consistently (never `#!/usr/bin/env bash`)
- Scripts under `install/` and `migrations/` may be sourced and intentionally omit shebangs
- Avoid bare `(( x++ ))` / `(( x-- ))` in scripts running under `set -e`: the arithmetic returns 1 when the result is 0, which aborts at the first increment from zero. Write `x=$((x + 1))` instead.

## Command naming

All commands start with `magikos-`. Prefixes indicate purpose.

The authoritative list of user-facing command groups lives in `bin/magikos` in
`GROUP_DESCRIPTIONS`. Keep `GROUP_DESCRIPTIONS` updated when adding a new command
prefix users are meant to browse to.

A group whose commands are all `# magikos:hidden=true` gets no entry. That table
drives the top-level group listing on its own, so an entry there advertises the
group even when every command in it is hidden. `apply-` and `provision-` are
deliberately absent for that reason; both still route, and `magikos <group>` still
prints a group header without one.

Common prefixes include:

- `cmd-` - check if commands exist, misc utility commands
- `capture-` - screenshots, screen recordings, and other capture tools
- `pkg-` - package management helpers
- `hw-` - hardware detection (return exit codes for use in conditionals)
- `refresh-` - copy default config to user's `~/.config/`
- `restart-` - restart a component
- `launch-` - open applications
- `install-` - install optional software
- `setup-` - interactive setup wizards
- `toggle-` - toggle features on/off
- `theme-` - theme management
- `update-` - update components

Do not maintain a second exhaustive prefix list here. Consult `GROUP_DESCRIPTIONS`
when selecting or checking a command group so this guidance does not drift from
the router.

## Menu

- The menu definition lives in `default/magikos/magikos-menu.jsonc`; [`docs/menu.md`](docs/menu.md) covers the schema, guards, and providers.
- Do not add `aliases` to new menu entries. Aliases are reserved for established alternate names users already type, kept for compatibility.
- A menu `action` must name something that actually exists: a `magikos-*` command, a package shipped in an `install/*.packages` manifest, or a deliberate host command. `test/shell.d/menu-actions-test.sh` fails the build otherwise.
- An entry with `action` cannot also hold children. To offer a variant of an action, add a sibling row with its own id.

## Runtime environment

- `$MAGIKOS_PATH` is set at the top level by the uwsm session environment and is always available to Magikos runtime code.
- Commands in `bin/` and Quickshell QML should rely on `$MAGIKOS_PATH` / `Quickshell.env("MAGIKOS_PATH")`; do not derive fallback paths from `HOME`, `Quickshell.shellDir`, or re-export/default `MAGIKOS_PATH` manually.

## Privileged commands

Follow the "Privilege Escalation" section of `default/agents/skills/magikos/SKILL.md`.
It draws the `sudo`/`pkexec` line by whether the caller has a terminal to enter a
password in, and the repo's own scripts follow it.

## Optional software

- The default package set is what Magikos guarantees. Anything optional ships through `magikos-install-*` commands or an `install/*.packages` manifest, never by adding it to `install/magikos-base.packages`.
- Docker is opt-in on purpose: it is not in any package manifest and the installer does not install it. Do not add it back. Commands that need it (`magikos-windows-vm`, `magikos-install-docker-dbs`) must guard with `magikos-cmd-present docker` and explain how to install it rather than assuming it exists.
- Documentation must not claim optional software ships with Magikos. `manual/` describes how to install Docker, not that it is installed.

## Helper commands

Use these instead of raw shell commands:

- `magikos-cmd-missing` / `magikos-cmd-present` - check for commands
- `magikos-pkg-missing` / `magikos-pkg-present` - check for packages (don't use these if you can just use `magikos-pkg-add`/`magikos-pkg-drop`)
- `magikos-pkg-add` - install packages (handles both pacman and AUR)
- `magikos-pkg-drop` - remove packages; use this instead of raw `pacman -R*`
- `magikos-notification-send` - send desktop notifications; do not call `notify-send` directly
- `magikos-hw-asus-rog` - detect ASUS ROG hardware (and similar `hw-*` commands)

Commands installed by Magikos's default package set are runtime invariants. Invoke
them directly; do not add defensive `magikos-cmd-present` / `magikos-cmd-missing`
checks around them. Use command-presence helpers only for genuinely optional
dependencies or code that can run before the default package set is installed.

Exceptions are allowed for migration and package-helper scripts where the helper
may not be available yet, where the helper itself is being implemented, or where
direct package-manager behavior is required.

## Distributions and init systems

Magikos installs on more than one Linux, so nothing may assume Arch-only tools or
assume systemd:

- Arch and CachyOS are the primary path; the Artix/OpenRC path is experimental but supported. A change must not break either.
- Service management in `install/` goes through the `magikos_service_*` helpers in `install/helpers/systemd.sh` (`disable`, `enable`, `mask`, `stop`, `is_active`). Do not add raw `systemctl` calls to installer or hardware setup code.
- Unit names are not init-script names: OpenRC renames some (`bluetooth` is `bluetoothd`), and the helper does that translation.
- Package sets are separate manifests (`install/magikos-base.packages`, `install/magikos-base-artix-openrc.packages`, ...). A package added to one path needs a deliberate decision about the others; do not assume a package exists on the path you did not edit.
- Docker documentation lists both the systemd and OpenRC daemon commands.

## Config structure

- `config/` - default configs copied to `~/.config/`
- `default/themed/*.tpl` - templates with `{{ variable }}` placeholders for theme colors
- `themes/*/colors.toml` - theme color definitions (accent, background, foreground, red/green/yellow/blue/magenta/cyan and bright_* variants)

## Refresh pattern

To copy a default config to user config with automatic backup:

```bash
magikos-refresh-config sway/input.conf
```

This copies `$MAGIKOS_PATH/config/sway/input.conf` to `~/.config/sway/input.conf`.
The argument is interpolated into both paths and only checked with `[[ -e ]]`, so
pass a plain relative path: a name containing `..` resolves and copies, landing
outside `~/.config` rather than being rejected. Do not pass user input to it, and
do not model new copy helpers on that shape.

## Tests

Run focused automated tests for the area you changed; [`docs/testing.md`](docs/testing.md)
covers how the suites are shaped. Current test entry points:

- `./test/all` - aggregate runner for CLI and shell tests; it intentionally does not run graphical acceptance tests
- `./test/cli` - CLI routing, command metadata, theme helpers, and safe dispatch coverage
- `./test/shell` - all Magikos shell tests under `test/shell.d/`

New Magikos shell tests should live in `test/shell.d/*-test.sh` so `./test/shell`
picks them up automatically. Source `test/shell.d/base-test.sh` for shared root-path
discovery (`ROOT`), assertions (`pass`, `fail`), and Node test helpers.

The graphical acceptance suite runs in a disposable VM, not in the active
development session; see [`agents/skills/acceptance-tests.md`](agents/skills/acceptance-tests.md).

Visual changes must be verified in the running UI in addition to automated tests;
follow [`agents/skills/visual-verification.md`](agents/skills/visual-verification.md).

Some suites need a sibling `magikos-pkgs` checkout and fail without
`MAGIKOS_PKGS_PATH`; that is an environment gap, not a code failure.

## Git

- Everything lands on `main`. There are no long-lived feature branches; branch only when asked.
- Commits should be atomic: include only one coherent change or fix, and do not mix unrelated work.
- Commit messages should be succinct and describe the change being made.
- Run the relevant tests before pushing. Do not push broken tests or silence a failure to make the suite green; fix the cause, or report it.
- Never put Docker back into the installer or a package manifest as part of an unrelated commit.

## Main desktop

This system is the user's main desktop — the primary machine where changes that matter take place.
All customizations, fixes, and improvements are tested here first before being committed upstream.

### System profile

- **OS**: CachyOS (Arch-based) with Magikos shell installed
- **CPU**: AMD Ryzen 7 3700X (8c/16t)
- **RAM**: 39 GB
- **GPU**: AMD Radeon RX 6700 XT (Navi 22)
- **Storage**: 2x NVMe (256GB + 512GB) + SATA SSD + USB
- **Network**: Realtek ethernet (`enp42s0`) + WiFi (`wlan0`)
- **Session**: Sway (via Magikos shell)

### Local customizations

Cloned plugins:

- `magikxiii.network` — cloned from `magikos.network`, includes ethernet detection fix
- `magikxiii.workspaces` — custom workspaces plugin

`shell.json`:

- `birthYear: 1992`, `lifeExpectancy: 90` (for the clock widget)
- `keyboard-layout` widget added
- `verticalFormat` with em-dash
- Plugin IDs switched to cloned versions

### Fixes committed upstream

#### Network ethernet detection (2025-10-04)

The upstream `magikos.network` plugin relied solely on `Networking.devices` to detect
the active connection type. The packaged Quickshell fork never lists wired devices in
`Networking.devices`, so ethernet connections were never detected on this system.

**Fix**: Added a `liveKind` property and `statusProc` process that polls
`magikos-network-status` every 5 seconds while the panel is closed. The `kind` property
now checks `liveKind` and `info.type` before falling back to `Networking.devices`.

**Files changed**: `shell/plugins/panels/network/Panel.qml`

**Commit**: Already on `main` branch

#### Debian installer testing and apt backend (2026-10-06)

This machine was found to be Parrot OS 7.4 (not CachyOS — the profile above is stale), adopted moments earlier by running `installer/magikos-install-debian` directly, which planted the tree, resynced `/etc/skel`, and overwrote `~/.config/sway` (adopted copy kept at `~/.config/sway.magikos-adopted.bak`, last good config restored from `~/.config/sway.bak.20261004-215338`).

The Debian installer was then validated in a clean Debian 13 (trixie) debootstrap chroot (`/var/tmp/dxl-debian`, bind-mounted repo): final run installed 172/172 packages with zero failed setup steps, quickshell/uwsm/gamescope resolved via the codename-backports fallback.

**Fixes committed**: root-without-`sudo` pass-through in `bin/magikos-apply-system` and `bin/magikos-apply-hardware` (exported into leaf scripts), no-sudo guards in `fix-powerprofilesctl-shebang.sh` and `fix-mic.sh`, installer's log-path hint corrected to `/var/log/magikos-install.log`, apt backports retry in `try_install`.

**Commit**: `f34e192a` on `main`.
