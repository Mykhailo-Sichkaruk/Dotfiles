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
- `checks/` contains warning, integration, and configuration migration checks.

The TEI service owns its port and model in `my.services.jscpdTei`; its derived
`client` settings feed Neovim, Claude, and Codex. The desktop DPI and Archi MCP
port are defined in `modules/nixos/shared-settings.nix`. Home Manager reads
system settings through `osConfig`. Independent experimental flakes retain
their own pins, including protocol-sensitive llama workers.

## Updating

For every update:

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

```sh
nix flake update
./check
nix build --no-link .#nixosConfigurations.MS_NixLaptop.config.system.build.toplevel
sudo nixos-rebuild switch --flake .#MS_NixLaptop
```

`./check` evaluates the full system and portable Home Manager activation,
requires empty module warning lists, and builds the small integration and
Codex settings migration checks. It does not build the complete system.
To evaluate every exported package, including disabled applications, also run:

```sh
nix flake check --no-build --abort-on-warn --show-trace
```

The optional ComfyUI package has a guarded Linux override in
`pkgs-local/comfyui/upstream.nix` for an upstream deprecated platform lookup.
Review or remove it when updating that input; it leaves upstream's dependency
pins and other package settings intact.

Run the upstream jscpd tests separately with:

```sh
nix build --no-link .#checks.x86_64-linux.jscpd
```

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
