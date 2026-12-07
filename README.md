# NixOS dotfiles

The laptop uses NixOS and Home Manager 26.05, with Nix 2.36 selected from the
pinned unstable package set. `system.stateVersion` and `home.stateVersion`
describe compatibility defaults; they do not track the installed release.

## Layout

- `flake.nix` declares inputs and delegates output wiring to `lib/outputs.nix`.
- `hosts/MS_NixLaptop/` assembles the laptop and contains its hardware and
  monitor definitions. `nixos.nix` remains the public import for that host.
- `hardware-configuration.nix` contains detected devices, filesystems, and
  firmware defaults. System tuning lives in `programs/system/tuning.nix`.
- `modules/nixos/packages.nix` configures the system's package set and supplies
  local packages to NixOS, Home Manager, and flake package outputs.
- `programs/system/` owns system features; `programs/home/` owns user features.
- `pkgs-local/` contains package definitions, wrappers, and remaining fixes.
- `lib/tooling.nix` declares the pinned local hook tools and checks.
- `scripts/workflow.py` implements validation and the local release lifecycle.
- [AGENTS.md](AGENTS.md) defines the update and release process for coding agents.

The TEI service owns its port and model in `my.services.jscpdTei`; its derived
`client` settings feed Neovim, Claude, and Codex. The desktop DPI and Archi MCP
port are defined in `modules/nixos/shared-settings.nix`. Home Manager reads
system settings through `osConfig`. Independent experimental flakes retain
their own pins, including protocol-sensitive llama workers.

## Local checks

Everything runs locally. There is no CI or repository test suite at this stage.
Direnv enters the pinned development shell automatically in this repository.
After cloning, review `.envrc` and allow it once:

```sh
direnv allow
```

The shell installs or refreshes the Git hooks. `nix develop` remains available
for manual entry, and `./install-hooks` installs the hooks without entering the
shell. Local direnv cache files are ignored by Git.

Neovim uses `nixd` for Nix language support, `nixfmt` on save, and Statix and
Deadnix diagnostics when opening or saving Nix files. Editor and hook packages
and conservative Deadnix arguments share one definition in `lib/nix-tools.nix`.

Pre-commit checks staged changes with Gitleaks, nixfmt, Statix, conservative
Deadnix, ShellCheck, JSON/TOML and Nix/Python syntax checks, and merge-conflict
marker checks. Hooks check formatting without rewriting files. Format changes
explicitly, then stage them again. Use `./install-hooks --refresh` after changing
tool inputs or hook definitions. The tools have a GC root under `.git/dotfiles`.

Use `./install-hooks --refresh` to repair hooks after changing runners. It
replaces recognized pre-commit/Prek hooks without chaining legacy hooks and
keeps the generated configuration path. A bare `pre-commit install` searches
for a root configuration file instead and can install a hook that cannot run.

```sh
./check --fast   # all tracked files, static checks only
./check          # static checks, current-source scan, strict flake evaluation
./check --history        # scan commits since the reviewed historical boundary
./check --audit-history  # full audit, including known historical findings
```

Strict evaluation covers every exported package, the full NixOS system and
portable Home Manager activation, including module warning lists. It does not
build the full system. Pre-push repeats validation for each outgoing committed
snapshot in an isolated checkout and scans its new history. Deleted secrets in
intermediate commits are still detected.

Existing historical exposure is documented in
[security/history-baseline.json](security/history-baseline.json). It does not
exempt current source or newer commits. Local credential files are preserved
but untracked; exposed credentials still require provider-side rotation.

## Weekly updates and releases

Start with the [weekly release target check](AGENTS.md#weekend-upstream-review).
A plain `nix flake update` follows the branches declared in `flake.nix`.
When a new NixOS stable release is available, choose the target before updating
the lockfile and compare it with the candidate's evaluated release before building.

1. Read the Nix, NixOS, and Home Manager release notes for the versions being
   adopted. Look for native modules/options that can replace custom code, as
   well as incompatible changes and changed defaults.
2. Update inputs and review the lock-file diff. Check upstream versions and
   fixes before retaining or removing local overrides. Fenix is shared by
   jscpd and nvim-mcp; keep its Nixpkgs input following this flake's unstable
   package set.
3. Keep service settings with their owner and derive client settings from
   them. Keep package modifications under `pkgs-local` and host choices out of
   `flake.nix`.
4. Resolve evaluation and module warnings. Both parser lints are enabled in
   warn mode system-wide; the repository check makes them fatal and disables
   the evaluation cache so it also sees evaluation-time warnings.
5. Evaluate before building, and distinguish build success from activation
   and post-reboot validation.

Use small commits during the week. At the weekend, review current primary
upstream release notes and pinned package sources before updating `flake.lock`
with `nix flake update`. This repository uses flakes rather than mutable Nix
channels. Review migrations, native replacements for custom configuration, and
whether upstream fixes make local patches obsolete. Keep optional workflow
recommendations separate from required compatibility changes.

After committing the complete candidate and its release notes:

```sh
./release next-version
./release verify HEAD
./release create --notes releases/my-release.md
```

Tags use ISO week-year and a counter, for example `v2026-W47.1`, then
`v2026-W47.2`. `create` requires a clean worktree, checks the exact committed
snapshot, fully builds NixOS and portable Home Manager, and creates a signed
annotated tag only after success. Existing release tags cannot be replaced or
deleted through the local hooks. No command pushes, switches, or reboots.

The release helper uses the selected tag as a NixOS build input. The tag
appears in GRUB under **NixOS - All configurations**. To release an existing
commit, pass `./release create --ref <commit-or-tag> --notes <file>`.
Deploy the system from that release's recorded store path to get the same label
and build that the signed tag identifies.

Build records and GC roots live under `.git/dotfiles`. Roots retain the newest
two releases, the last boot-verified release, and active/booted releases. Git
tags alone do not retain store outputs. To build a candidate without tagging,
use `./release verify HEAD --build`.

Activation and reboot are separate manual steps. After activating the exact
release and checking service/application health, record its state:

```sh
./release record v2026-W47.1 switched
# After a successful reboot and health checks:
./release record v2026-W47.1 boot-verified
./release status
```

The helper checks `/run/current-system` or `/run/booted-system` against the
recorded build before accepting those states. See [AGENTS.md](AGENTS.md) for
upstream review, layering, deployment and recovery requirements.

The optional ComfyUI package has a guarded Linux override in
`pkgs-local/comfyui/upstream.nix` for an upstream deprecated platform lookup.
Review or remove it when updating that input; it leaves upstream's dependency
pins and other package settings intact.

New imports must be visible to the Git-backed flake. Track new files before
evaluating, or deliberately evaluate a filtered snapshot. An unrestricted
`path:` reference to this checkout can include live sockets in `home/`.

Release notes: [Nix](https://nix.dev/manual/nix/stable/release-notes/release-notes.html),
[NixOS](https://nixos.org/manual/nixos/stable/release-notes.html),
[Home Manager](https://nix-community.github.io/home-manager/release-notes.xhtml).

## Assistant settings

`programs/home/mcp.nix` defines the shared jscpd MCP server through Home
Manager's native `programs.mcp.servers`. Claude loads it through the native
integration, including when using the existing work/personal profile links.

Codex's native module serializes the settings owned by Nix into
`~/.config/codex/nix-settings.toml`. Home Manager then merges those fields into
the writable `~/.codex/config.toml` during activation. Existing preferences,
project trust, credentials, and other MCP servers are preserved. The first
activation replaces the old Stow symlink with a private regular file while
preserving the original repository file. The merge never reads live user
settings during Nix evaluation or puts their values in a generated store file.

Restart assistant sessions after rebuilding to use the new MCP package.

Home Manager and the `.#codex` flake output use the pinned `pkgs-unstable.codex`.
This laptop enables `features.daemon_auto_start` so opening an interactive
Codex session starts the shared daemon. To keep the daemon on the Nix package, set
`updater.autoUpdateEnabled` to `false` in
`~/.codex/app-server-daemon/settings.json`. After a Nix upgrade, run
`codex app-server daemon version` to compare the CLI and running daemon versions.

To enable remote control, run `codex remote-control start`. Use
`codex remote-control pair` to generate a short-lived pairing code.
