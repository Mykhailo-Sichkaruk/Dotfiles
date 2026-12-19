# Local NixOS development and releases

This repository is developed as software and released locally each week. Use
the workflow below for Codex or any other coding agent. There is no CI and no
repository unit/integration test suite at this stage. Do not add either without
a new request. Nix builds may still execute their packages' normal build checks.

## Environment and ownership

- This is NixOS. If a CLI is missing, use `, toolname`. Repository checks use the
  tools pinned by this flake: enter `nix develop` or run `./install-hooks`.
- Preserve unrelated edits, running applications, active recordings, and
  mutable personal data. Do not restart audio services during recording.
- Do not switch configurations, reboot, push, publish, rotate credentials, or
  rewrite history unless requested. An explicit release request authorizes the
  local signed tag after its checks and builds pass.
- Keep credentials out of Git and generated Nix store files. Reference runtime
  secret files. Redact scanner reports and never repeat credential values.
- Register private web routes with `private-link share` from the app's own
  dev shell or launcher. Use a private local profile and verify the app-specific
  response before reporting an active route. See [private web sharing](README.md#private-web-sharing).

## Weekday changes

1. Make small, focused commits. Keep input updates separate from unrelated
   refactoring and application adoption.
2. Install local hooks with `./install-hooks` after cloning. Run it with
   `--refresh` after changes to the tool inputs or hook definitions. `nix develop`
   also installs the hooks and retains their tools through a GC root. Direnv
   enters this shell automatically after the repository's `.envrc` is allowed.
3. Pre-commit checks staged content: Gitleaks with redacted output, nixfmt in
   check mode, Statix, conservative Deadnix, ShellCheck, syntax checks, and merge
   conflict markers. Format explicitly and restage; hooks do not auto-fix files.
4. Use `./check` before considering a change complete. This runs all tracked-file
   static checks, scans current source, and strictly evaluates the whole flake,
   NixOS system, and portable Home Manager configuration. It does not run tests
   or build the complete system. `./check --fast` runs only the static hooks.
5. Do not bypass failing hooks, use `--no-verify`, weaken rules globally, or add
   broad scanner exclusions. Investigate failures. Narrow false-positive
   exceptions must explain why the value or pattern is safe.

Pre-push validates each outgoing target in an isolated checkout and scans every
new commit after the historical boundary, including secrets later deleted in
the same series. Checks are bound to the committed SHA, not the live worktree.
Pre-push does not publish anything on its own.

## Weekend upstream review

Before preparing a weekly release:

1. Inspect Git state, previous release, current/booted system paths, and free
   space on the store and build filesystems. Preserve user edits. Never silently
   include unrequested runtime data, discard edits, or run a broad cleanup.
2. Before giving or running an update command, compare the NixOS release branch
   in `flake.nix` with the latest stable release on the [NixOS website](https://nixos.org/download/).
   When a newer stable exists, recommend the migration, give the old release's
   published support deadline, and verify that matching Home Manager and NixVim
   branches exist. Ask which release to target if the user has not already
   chosen. Running `nix flake update` only refreshes revisions on the declared
   branches. If the user already ran it, resolve any open release choice before
   continuing. State the chosen target in the review, including any deferral.
3. Read current primary release notes for Nix, NixOS, Home Manager, explicitly
   configured applications, and locally packaged applications. Check both the
   upstream release and what the pinned Nixpkgs revision actually provides.
4. Identify required migrations, security fixes, renamed/deprecated options,
   native module features that replace custom configuration, and upstream fixes
   that supersede local patches. Verify the pinned source before removing a fix.
5. Recommend new applications only when they offer a concrete improvement for
   this user's workflow. Explain benefit, overlap with current tools, packaging,
   and behavior changes. Obtain approval before adopting optional applications
   or making broader desktop/service changes.
6. For a migration, change the stable Nixpkgs, Home Manager and NixVim refs in
   `flake.nix` together before refreshing `flake.lock`. Review the lock diff
   against the chosen target and make compatibility changes in focused commits.
   Preserve the state versions and intentional unstable inputs, including the
   Nixpkgs input that Fenix follows.
7. Document relevant changes, source links, manual steps, custom package work,
   expected rebuild cost, and reboot-sensitive changes in the release notes.
   If nothing useful changed, report that; a weekly review need not invent work.

## Layering and invariants

- `flake.nix` declares inputs and delegates output wiring to `lib/outputs.nix`.
- Hosts assemble modules; system and home features own their configuration;
  package fixes and wrappers live under `pkgs-local`.
- Ports, model IDs, paths and other dependent values have one owner. Consumers
  derive settings from it. Preserve intentional public function interfaces.
- Nix editor tools and hook packages/Deadnix arguments share `lib/nix-tools.nix`.
- `system.stateVersion` and `home.stateVersion` are compatibility settings, not
  release counters. Do not bump them as part of routine updates.
- Surface and fix Nix warnings. Strict evaluation uses fatal parser lints,
  `--abort-on-warn`, explicit module-warning checks, and a disabled eval cache.
- Track new imports before evaluating Git-backed flakes. An unrestricted
  `path:` reference may include live sockets or private runtime files in `home/`.

## Release gate and versioning

In an **automatic release**, the agent handles the upstream review, focused
compatibility fixes, release notes, checks, builds, and local signing. Use a
clean candidate checkout and keep building the current configuration while
optional changes await approval. If signing needs the user, prepare and retain
the build outputs first. The user installs the signed release and reboots
manually.

Use signed annotated tags `v<ISO-week-year>-W<two-digit-week>.<counter>`, such as
`v2026-W47.1`. Further releases in that week increment the counter. This applies
to urgent midweek fixes too. Keep dates and detailed changes in the annotation.

1. Finish and commit the complete candidate, including its release notes. The
   worktree must be clean. Any subsequent code change invalidates validation of
   the previous SHA.
2. Run `./release verify HEAD` to check the committed snapshot, or add `--build`
   to build it as well. It runs the same static checks, source/history secret
   scans, warning checks, and complete flake evaluation in an isolated checkout.
   Before requesting a full build or creating a tag, run
   `nix eval --raw .#nixosConfigurations.MS_NixLaptop.config.system.nixos.release`
   from the clean candidate checkout. Compare its output with the target from
   the weekly review. If they differ, correct the inputs and verify the new SHA.
3. Run `./release create --notes <file>` when a release is requested. It selects
   the next version, repeats the gate, fully builds the NixOS system and portable
   Home Manager activation, registers release GC roots, and creates the signed
   tag. Evaluation or a dry run alone is insufficient. Never tag a failed build.
4. Review closure differences and build output when changing custom packages.
   Do not replace a known pinned hash to work around an unexplained fetch error.
5. Tags are immutable. The reference-transaction and pre-push guards reject
   replacement/deletion and require local build evidence for release tags.
   Never move a failed or published release tag; create another version.

The helper stores local build evidence and output paths under
`$(git rev-parse --git-common-dir)/dotfiles/`. Git tags do not retain Nix store
outputs. Keep roots for the newest two releases, the last boot-verified release,
and any release currently active or booted. Pruning only removes roots owned by
this workflow, and does not itself run garbage collection.

## Deployment and recovery

Release state is recorded separately as built, switched, and boot-verified. A
tag guarantees validated source and successful builds; it does not claim the
machine has booted that configuration.

- Weekday changes and hotfix candidates may be evaluated and built locally.
  Before installing a candidate with `nixos-rebuild boot` or `switch`, create
  its signed release. When deployment is requested, use `--store-path` with
  the resolved `dotfiles/releases/<tag>/system` root in the Git common directory.
  Selecting a known-working generation in GRUB is the recovery path.
- Inspect system and user failed units and relevant application/service health
  after switching. Kernel, GPU, initrd, bootloader and storage changes need a
  successful reboot before declaring them boot-verified.
- Use `./release record <tag> switched` or `boot-verified` after checking health.
  The helper checks the corresponding `/run` system path before recording it.
- Keep the last boot-verified release available for rollback. Never infer
  runtime success from evaluation, a build, or a generated unit file.
- Keep the working fallback until its replacement has booted successfully.
  When cleaning up failed boots, remove the identified system profile
  generations and regenerate the menu. Preserve the signed tags and release records.

## Historical secret findings

`security/history-baseline.json` records the boundary reviewed when these gates
were adopted. Historical exposure remains in Git and needs provider-side
rotation; the boundary is not an assertion that old credentials are harmless.
It never exempts current source or commits after that boundary. Do not advance
the boundary to hide a new finding. `./check --history` checks new history;
`./check --audit-history` deliberately rescans all history and may report the
recorded historical findings.
