# Codex with managed daemon support

`localPackages.codex` now returns the pinned `pkgs-unstable.codex` directly.
It remains exported as `.#codex` and selected by `programs.codex.package` in
`home-manager.nix`.

## Why the local repackaging was removed

The original Nixpkgs 0.160.1 package lacked the complete layout required for
managed daemon bootstrap. Our local derivation supplied the manifest and helpers
and copied `bin/.codex-wrapped` as the real executable.

The pinned Nixpkgs 0.162.1 package now supplies:

- The real `bin/codex`, package manifest, code-mode host, and shell completions.
- Packaged `rg` and `bwrap`, with a patch allowing their declared Nix store links
  through daemon validation.
- The voice host and its GStreamer runtime, including Nix store compatibility.
- Daemon and voice runtime tests under `passthru.tests`.

It no longer has `bin/.codex-wrapped`. Our obsolete copy step caused the
`codex-complete-0.162.1` build failure. Returning the complete upstream package
preserves all its resources and tests without depending on private filenames.
Nixpkgs still disables implicit `daemon_auto_start`; explicit startup is
available.

## Build and check

```sh
nix build .#codex
nix build .#codex.tests.app-server-daemon .#codex.tests.voice-runtime --no-link
```

Activate through the normal NixOS rebuild to replace the profile's `codex`.
Building alone does not change the live profile or restart an existing daemon.

## First daemon startup

Before first startup, merge the following into the writable JSON file
`$CODEX_HOME/app-server-daemon/settings.json` (normally
`~/.codex/app-server-daemon/settings.json`), preserving any other settings:

```json
{
  "updater": {
    "autoUpdateEnabled": false
  }
}
```

This prevents upstream's detached updater from replacing the Nix-built daemon
with a downloaded release. It is a daemon setting, not a `config.toml` option.
Keep the file writable: lifecycle commands persist the remote-control preference
there.

With ChatGPT authentication already configured:

```sh
codex app-server daemon bootstrap --remote-control
codex app-server daemon version
codex remote-control pair
```

Use `codex app-server daemon stop` to stop it. Bootstrap uses a detached
PID-backed process; this package does not add a systemd service or reboot
autostart. Pairing and authenticated remote access require a separate live test.

## Existing daemon installations

Bootstrap copies the package into `$CODEX_HOME/packages/app-server-daemon`.
It reuses an existing selection; changing the Nix package or restarting the
daemon does not replace that copy. Check `codex app-server daemon version`
after upgrades. `codex app-server daemon update` downloads an upstream release
even when automatic updates are disabled; it does not apply a Nix upgrade.
