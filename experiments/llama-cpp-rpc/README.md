# llama.cpp RPC worker for the guide

This standalone flake implements the worker in
[`distributed_llama_cpp_guide.md`](../../distributed_llama_cpp_guide.md), using
Vulkan on the laptop's NVIDIA GPU. It pins llama.cpp **b11787**, commit
`96caa80059fc9b8ee99c4da285211eae6c8efc66`, and RPC protocol **8.0.0**.

It builds native Nix executables, so no Ubuntu archive extraction, manual
`LD_LIBRARY_PATH`, CUDA toolkit, or container is required. `ggml-rpc-server`,
`llama-cli`, `llama-completion`, and the matching libraries come from one source
revision. The HTTP server tools are also built because this revision's CLI
depends on them; the worker apps never start an HTTP server.

This is a separate implementation from `../distributed-llama`. Its `dllama`
worker cannot serve a llama.cpp client. This directory does not change the
main NixOS configuration or the currently installed old worker.

## Build and check the NVIDIA GPU

Run these commands from the Dotfiles directory. Explicit `path:` URLs work
before the new files are tracked by Git.

```sh
nix build --no-link --print-out-paths path:"$PWD/experiments/llama-cpp-rpc"
nix run path:"$PWD/experiments/llama-cpp-rpc"#devices
```

The device check should show `Vulkan0` as the NVIDIA RTX 3050 Ti. The flake
sets `VK_DRIVER_FILES` to the NVIDIA ICD, excluding AMD and software Vulkan
devices. The worker explicitly selects `-d Vulkan0` and fails if that GPU is
unavailable, rather than exposing CPU inference.
CPU work for networking, process control, and tensor transfers still exists.

No model is needed on the worker. The friend's client sends its model tensors;
`-c` enables a local tensor cache to avoid retransferring unchanged data.

## Run manually

```sh
nix run path:"$PWD/experiments/llama-cpp-rpc"
```

The default app and `#worker` both run:

```text
ggml-rpc-server -H 192.168.196.82 -p 50052 -d Vulkan0 -c
```

`worker-settings.nix` contains the shared settings:

| Setting | Value |
| --- | --- |
| ZeroTier network | `9f77fc393eb4037d` (already joined by this host) |
| Worker address | `192.168.196.82:50052` |
| ZeroTier interface | `ztuzeuqosd` |
| Friend's allowed address | `192.168.196.209` |
| Automatic boot startup | Disabled |

The manual app does not change the firewall or enforce the peer allowlist
itself. Use the NixOS module below for friend-only access through the host
firewall. Without an appropriate active firewall rule, the friend cannot reach
the worker even while it is listening.

Stop the manual app with Ctrl+C. It uses the normal user cache under
`$XDG_CACHE_HOME/llama.cpp/rpc` or `~/.cache/llama.cpp/rpc`; `LLAMA_CACHE` can
override its base directory. The service uses `/var/cache/llama-cpp-rpc/rpc`.

The `#rpc-server`, `#cli`, and `#completion` apps expose the matching raw tools
for custom commands; those apps do not impose the worker's NVIDIA-only settings.

## NixOS service and firewall

The flake exports `nixosModules.default`. For this local checkout, import the
module directly. To migrate the existing setup, **replace** the old
`./experiments/distributed-llama/nixos-module.nix` import with:

```nix
./experiments/llama-cpp-rpc/nixos-module.nix
```

Replace the old `my.services.distributedLlamaWorker` settings block with:

```nix
my.services.llamaCppRpc =
  (import ./experiments/llama-cpp-rpc/worker-settings.nix)
  // { enable = true; };
```

Keep the existing ZeroTier and NVIDIA driver configuration. The new module
defines these protections:

- Bind only the worker's ZeroTier IPv4 address.
- Allow TCP 50052 only from the specified friend on the specified interface.
- Drop other traffic to that destination/port before broader firewall allowances.
- Restrict the systemd service's IP traffic to the friend's address.
- Run as a dynamic user with GPU access, a writable cache, and protected system
  and home files.

This module uses the laptop's current iptables firewall. It refuses to enable
with nftables or without explicit address/interface/peer settings. It never
opens the port globally or trusts the whole ZeroTier interface. The restriction
is by IP; retain control of the ZeroTier network's membership and assignments.

Track the new directory before building the Git-backed main flake:

```sh
git add experiments/llama-cpp-rpc
```

Review and apply those configuration changes through your normal NixOS rebuild
workflow. Preparing this flake does not activate them. After activation:

```sh
sudo systemctl start llama-cpp-rpc-worker
journalctl -u llama-cpp-rpc-worker -f
sudo systemctl stop llama-cpp-rpc-worker
```

With `autoStart = false`, installing the unit does not start it at boot. Set it
to true in `worker-settings.nix` if wanted. A delayed ZeroTier address causes
the service to retry every ten seconds.

The default flake's worker app and the service are alternative launch methods;
run only one at a time on port 50052.

## Friend's client

Use llama.cpp b11787 on the friend for a matching RPC protocol. The guide's
Windows or Linux b11787 release is suitable. The laptop's older nixpkgs
llama.cpp b9190 has RPC v4 and cannot communicate with this v8 worker.

On the friend, with an appropriate GGUF model already downloaded:

```sh
llama-cli -m /path/to/model.gguf --rpc 192.168.196.82:50052 -ngl 99
```

The client controls placement across its local devices and remote RPC devices.
Do not assume a large model fits this 4 GiB GPU: available VRAM, context length,
and temporary buffers matter. The GPU currently has approximately 3.3 GiB free.
No model-size or throughput guarantee follows from successful device detection.

ZeroTier traffic uses TCP here (`GGML_RPC_NO_RDMA=1`). Internet latency,
bandwidth, and relaying can limit performance. RPC is unauthenticated and has
no application TLS; keep it inside the private overlay and peer restriction.

## Validation commands

```sh
nix flake check path:"$PWD/experiments/llama-cpp-rpc"
nix build --no-link --print-out-paths path:"$PWD/experiments/llama-cpp-rpc"#worker-unit
nix run path:"$PWD/experiments/llama-cpp-rpc"#smoke-test
```

The smoke test downloads a pinned, 1.2 MiB upstream test model only for the
test. It starts a temporary worker on IPv4 loopback, selects only NVIDIA's
`Vulkan0`, and runs inference through the `RPC0` remote device. It checks RPC
v8 startup and actual graph-compute requests. A trap stops the test listener
and removes its cache; failed tests retain logs in `/tmp` for diagnosis.
The normal worker package does not depend on this model.

The module check covers disabled behavior, missing-peer rejection, manual boot
startup, GPU selection, and the narrow firewall rule. The generated unit can
be inspected without building or activating the whole NixOS system.

Local RPC success does not verify the friend's network path or the activated
service's dynamic-user permissions. Verify those after applying the module.

Verified on this laptop on 2026-10-21:

- Native b11787 package build and installed executable checks passed.
- `#devices` reported only the NVIDIA RTX 3050 Ti as `Vulkan0`.
- `#smoke-test` completed inference through the RPC v8 worker, with GPU graph
  requests verified in the worker log and the temporary listener cleaned up.
- Flake module checks and `systemd-analyze verify` passed.
- The runtime package closure is about 117 MiB and contains no CUDA toolkit.

No NixOS configuration, firewall, or persistent service was activated by these
checks. The existing `dllama` configuration remains separate until migration.

## Removal

If this remains standalone, remove this directory. If integrated, first remove
its import and settings and rebuild. The cache can be removed after stopping
the worker if its tensors are no longer needed.

## Upstream references

- [b11787 release](https://github.com/ggml-org/llama.cpp/releases/tag/b11787)
- [RPC documentation](https://github.com/ggml-org/llama.cpp/blob/b11787/tools/rpc/README.md)
- [RPC v8 protocol declaration](https://github.com/ggml-org/llama.cpp/blob/b11787/ggml/include/ggml-rpc.h)
