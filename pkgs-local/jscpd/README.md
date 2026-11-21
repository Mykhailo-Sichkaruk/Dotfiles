# jscpd

This package compiles **jscpd 5.4.3** from source using the upstream flake's
**Crane** build. The `jscpd-src` input pins the release and its Crane/Fenix
dependencies in `flake.lock`, follows this repository's unstable Nixpkgs input,
and shares this flake's Fenix input with nvim-mcp while using upstream's exact
Rust **1.97.1** toolchain. Crane builds dependencies
separately and reuses their compiled artifacts for the application and checks.

The local override adds the model launcher and install checks to upstream's
Cargo build. Upstream 5.4.3 already retains embedded non-Cargo assets and the
local `paste` forwarding crate during dependency builds, so no source-filter
or dummy-source repairs are applied here. It supports x86_64-linux and
aarch64-linux and includes the CLI (`jscpd` and `cpd`), LSP (`--lsp`), MCP
(`--mcp`), and the default **CodeRankEmbed** model for CPU semantic matching.

Nix fetches the model configuration, tokenizer and weights (about 548 MB) from
Hugging Face at revision `3c4b60807d71f79b43f3c4363786d9493691f8b1`, using the
SHA-256 checksums pinned in `model.nix`. The model is part of the package closure
and can also be built separately with `nix build .#jscpd-model`.

The launcher links that immutable model into jscpd's cache on first use. It
honors `JSCPD_CACHE_DIR`, then `XDG_CACHE_HOME`, then `~/.cache/jscpd`, and keeps
generated embedding vectors writable in the same cache. An existing downloaded
model directory is preserved. No model download is needed at runtime.

Build the package from the repository root:

```sh
nix build .#jscpd
./result/bin/jscpd --version
./result/bin/jscpd --semantic src/
```

Run upstream's selected core, tokenizer and reporter unit tests with:

```sh
nix build .#checks.x86_64-linux.jscpd
```

The laptop Home Manager configuration installs `localPackages.jscpd`. The custom
NixVim package uses that same derivation as an additional language server, with
`.jscpd.json` and `.git` as project markers. Existing language servers and LSP
keybindings continue to apply. Use `:checkhealth vim.lsp` to inspect attachment.

Clone and semantic diagnostics are enabled in Neovim. Other analyses can be
enabled in a project's `.jscpd.json`, for example:

```json
{
  "lsp": {
    "ast": { "enabled": true },
    "deadCode": { "enabled": true },
    "complexity": { "enabled": true }
  }
}
```

Codex and Claude start jscpd's semantic MCP server with the TEI URL and
`nomic-ai/CodeRankEmbed` model, scanning the working directory inherited from the
assistant. Launch the assistant from the project you want to scan.
The shared declaration lives in `programs/home/mcp.nix` under
`programs.mcp.servers.jscpd`. Home Manager's native integrations use it for both
assistants. Codex's generated fields are merged into its writable configuration
at activation; other servers, credentials, and personal preferences are retained.
The TEI service's derived `client` settings also feed the NixVim package, so its
endpoint and model are defined once.

Apply the configuration with your normal NixOS rebuild, then restart Neovim,
Claude and Codex. Ordinary CLI scans enable semantic matching with `--semantic`.
Projects can switch off Neovim's semantic pass with `lsp.semantic.enabled: false`
in `.jscpd.json`.

## GPU embeddings with TEI

Enable GPU embeddings with `my.services.jscpdTei.enable = true;` in
`hosts/MS_NixLaptop/default.nix`. Configure its port with
`my.services.jscpdTei.port`; clients and health checks follow that setting.
Its module at
`programs/system/jscpd-tei.nix` starts the `jscpd-tei.service` **user service**
through the existing rootless Docker daemon and enables NVIDIA Container
Toolkit's CDI device support. Images, container layers, volumes, and bounded
container logs live under `~/.local/share/docker` on the home filesystem, rather
than `/var/lib/containers` on the root filesystem. The service uses the official
TEI **1.9.4** image for **Ampere SM 8.6**, pinned by its immutable registry digest.
Docker fetches the image on first start (about **3 GB compressed**, several GB
unpacked); subsequent starts reuse it. This is separate from the Nix build's
model download. The laptop already enables user lingering, so Docker and TEI
start at boot and continue running after logout. The user service follows Docker
restarts and waits for model health before reporting startup complete.

`nix build .#jscpd-tei-model` builds a self-contained model directory from the
same pinned, hash-checked CodeRankEmbed files as `.#jscpd-model`. Nix retains this
directory in the system closure and mounts it read-only at `/model`. TEI runs
offline for model loading, without a Hugging Face token or runtime weight
downloads. Its generated Sentence Transformers config limits inputs to
**1024 tokens**, matching jscpd's local backend. Explicit **CLS pooling**,
**float16**, a **2048-token GPU batch budget**, and at most **8 sequences per GPU
batch** limit memory use on the laptop's **4 GB** GPU. jscpd's HTTP requests can
still contain 32 texts; TEI splits them into GPU batches. CPU tokenization uses
two workers and the container has a two-CPU quota.

Neovim, Codex, and Claude all use `http://127.0.0.1:8080/v1` and explicitly name
`nomic-ai/CodeRankEmbed`, preserving jscpd's model-specific similarity thresholds.
Only loopback is published; no firewall port is opened. The model remains loaded
while the service is running. Tokenization, parsing, and clone search still use
the CPU; embedding inference runs on CUDA. Float16 can slightly change scores
near a threshold compared with the CPU backend.

Rebuild and inspect the service:

```sh
sudo nixos-rebuild switch --flake .#MS_NixLaptop
systemctl --user status jscpd-tei
journalctl --user -u jscpd-tei -b -n 80
curl --fail http://127.0.0.1:8080/health
curl --fail http://127.0.0.1:8080/v1/embeddings \
  -H 'Content-Type: application/json' \
  -d '{"model":"nomic-ai/CodeRankEmbed","input":["function add(a, b) { return a + b; }"],"encoding_format":"float"}'
nvidia-smi
```

The service waits for `/health` after loading the model. For an ordinary GPU CLI
scan, use:

```sh
jscpd --semantic --semantic-url http://127.0.0.1:8080/v1 \
  --semantic-model nomic-ai/CodeRankEmbed src/
```

Plain `jscpd --semantic src/` continues to use the bundled CPU backend. If TEI is
stopped, the configured LSP/MCP HTTP provider reports it unavailable; it does not
silently switch to CPU embeddings. The portable Home Manager configuration also
uses the HTTP client settings and needs a TEI server at the same address.

Stop the service temporarily with `systemctl --user stop jscpd-tei` to release
its VRAM, and start it again with `systemctl --user start jscpd-tei`. To remove it
declaratively, set `my.services.jscpdTei.enable = false` and remove the
`--semantic-url` and `--semantic-model` arguments from the LSP and both MCP
configurations before rebuilding. No CUDA build support is enabled globally.

When migrating from the former system Podman service, stop that system service
before starting the Docker user service: both publish `127.0.0.1:8080`. Verify
Docker's `/health`, embeddings response, and GPU use before removing the old
Podman image. Use `podman image rm` for the pinned TEI image only; avoid a general
prune because other container data may be present. The model remains in the Nix
store; this migration moves the container image and writable data to `/home`.

The migration can also run before a NixOS rebuild. The already-built Docker unit
is then enabled in `~/.config/systemd/user`, with a GC root under
`~/.local/state/jscpd-tei-docker/unit`. The former system service is masked at
`/etc/systemd/system.control/jscpd-tei.service` so it cannot download the Podman
image again at boot. These interim settings survive reboots. After a later
rebuild installs the declarative user unit, remove the interim settings:

```sh
test -f /etc/systemd/user/jscpd-tei.service
systemctl --user disable jscpd-tei.service
systemctl --user daemon-reload
systemctl --user restart jscpd-tei.service
rm ~/.local/state/jscpd-tei-docker/unit
sudo rm /etc/systemd/system.control/jscpd-tei.service
sudo systemctl daemon-reload
```

- [Editor configuration](https://jscpd.dev/guides/editors)
- [MCP configuration and tools](https://jscpd.dev/guides/agents)
- [Semantic matching and model calibration](https://jscpd.dev/guides/semantic-clones)
- [Upstream Crane build](https://github.com/kucherenko/jscpd/blob/v5.4.3/flake.nix)
- [TEI models, GPUs and image variants](https://huggingface.co/docs/text-embeddings-inference/supported_models)
- [TEI CLI options](https://huggingface.co/docs/text-embeddings-inference/cli_arguments)
