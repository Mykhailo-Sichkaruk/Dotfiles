# Distributed Llama GPU worker over ZeroTier

This is a removable experiment. The laptop's main flake and NixOS configuration
do not import it. Building or checking this flake does not start a service or
change the live firewall.

## Intended topology

| Role | ZeroTier address | Responsibility |
| --- | --- | --- |
| Friend: root/coordinator | `192.168.196.209` | Downloads model/tokenizer, computes its own slice, coordinates inference |
| This laptop: GPU worker | `192.168.196.82:9999` | Receives a model slice into memory and computes it on the RTX 3050 Ti |

Shared network: `9f77fc393eb4037d`. The laptop currently has address
`192.168.196.82/24` on interface `ztuzeuqosd`; recheck these before activation.
Both devices must be authorized members of this ZeroTier network.

This is tensor-parallel inference: the root also computes. It is not an API
that lets the friend send all inference work exclusively to this laptop.
Two machines are a supported topology. Adding more machines requires a power
of two in total, within the selected model's KV-head limit. Workers also connect
to each other in larger clusters, so this one-friend allowlist would need revision.

## Package

`package.nix` pins upstream commit
`4074c0f3fc02800346ccd6df3293915d4276c3d2` and builds Vulkan support with
`shaderc`, `vulkan-headers`, and `vulkan-loader`. No CUDA toolkit, Python model
stack, container, tokenizer, or model download is needed on this worker.

The package makes these adjustments:

- Replace `-march=native` with a reproducible x86-64-v3 target (AVX2; supported
  by the Ryzen 7 5800H).
- Install the compiled SPIR-V shaders and patch their lookup path into the Nix
  store. Upstream otherwise looks under `./src/nn/vulkan/` at runtime.
- Fix an upstream shader-size bug: `VkShaderModuleCreateInfo` requires a byte
  count, but upstream supplies the number of 32-bit words. Vulkan validation
  reported `VUID-VkShaderModuleCreateInfo-codeSize-08735`, and the RTX driver
  rejected the first compute pipeline before this correction.

The package contains `dllama` and `dllama-vulkan-test`; it does not build the
HTTP API server. The standalone flake uses the same nixpkgs revision as the
laptop, with its own lock file and no changes to the main lock file.

From the Dotfiles directory, use an explicit `path:` URL so the new, untracked
experiment files are visible:

```sh
nix build --no-link --print-out-paths path:"$PWD/experiments/distributed-llama"
nix flake check path:"$PWD/experiments/distributed-llama"
```

The evaluation check covers the disabled module, configured worker, rejection
of a missing peer, absence of a general TCP port allowance, manual startup by
default, NVIDIA selection, and the address/interface-specific firewall rule.

To run the upstream GPU kernel tests without a model or listener:

```sh
worker_package=$(nix build --no-link --print-out-paths path:"$PWD/experiments/distributed-llama")
VK_DRIVER_FILES=/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json \
  "$worker_package/bin/dllama-vulkan-test"
```

## Optional NixOS integration

When ready, add this to `nixos.nix` (the experiment has not done so):

```nix
imports = [
  # Existing imports stay here.
  ./experiments/distributed-llama/nixos-module.nix
];

my.services.distributedLlamaWorker = {
  enable = true;
  autoStart = false;
  listenAddress = "192.168.196.82";
  peerAddress = "192.168.196.209";
  zeroTierInterface = "ztuzeuqosd";
  port = 9999;
};
```

The existing ZeroTier service already joins the requested network. The existing
NVIDIA driver and `hardware.graphics.enable` provide Vulkan; this module does
not change GPU drivers or PRIME settings.

Before evaluating the Git-backed main flake, track the experiment files with
`git add experiments/distributed-llama`. Review the import and settings, then
build/rebuild using the normal laptop workflow. No rebuild or activation has
been performed as part of preparing this experiment.

With `autoStart = false`, the unit is installed but has no boot target. After
activation, start and stop it explicitly:

```sh
sudo systemctl start distributed-llama-worker
journalctl -u distributed-llama-worker -f
sudo systemctl stop distributed-llama-worker
```

Set `autoStart = true` only if boot startup is wanted. If ZeroTier has not yet
assigned the bind address, the service retries every ten seconds.

## GPU selection and service

The command is fixed to worker mode:

```text
dllama worker --host 192.168.196.82 --port 9999 --nthreads 1 --gpu-index 0 --net-turbo 0
```

The unit sets `VK_DRIVER_FILES` to the NVIDIA ICD. This filters out both AMD
and software Vulkan devices, making NVIDIA index **0** inside the service even
though it appears as index 1 in an unrestricted `vulkaninfo`. An unavailable
GPU causes failure; it does not select the CPU backend. CPU work for networking,
loading weights, and transferring tensors still exists. `--net-turbo 0` disables
the busy-polling network mode to reduce unnecessary CPU activity.

The service uses a dynamic user with `video`/`render` groups, a writable driver
cache, read-only system files, and a hidden home directory. Device access stays
available for NVIDIA. `stdbuf` makes worker logs visible promptly in the journal.
It restarts after disconnects or failures. GPU resources
are allocated after the root connects and supplies the network/model layout.

## Access restrictions

Upstream's worker protocol is raw IPv4 TCP without a login or TLS layer. The
ZeroTier network provides the transport protection. Membership alone would
allow other network members to attempt connections, so the module additionally:

1. Binds only `192.168.196.82`, rather than all addresses.
2. Accepts the worker port only on `ztuzeuqosd` from `192.168.196.209/32`.
3. Drops other traffic to this address/port before broader firewall allowances.
4. Restricts the service's IP traffic to the friend using systemd's
   `IPAddressDeny`/`IPAddressAllow` control, in addition to the firewall.

It never opens TCP 9999 globally and never adds a trusted interface. The
firewall rules are IPv4 and iptables-specific, matching this laptop's current
NixOS firewall. Enabling nftables requires adapting the module first. The peer
restriction is by IP address; keep the ZeroTier network authorization and
managed address assignments under control.

The live firewall and the friend's connectivity still require verification
after activation. A local listener or a local connection to a ZeroTier address
does not demonstrate that the friend's packets can pass.

## Friend's root node

The friend should use the same upstream commit/protocol version. For a small
first test, upstream provides Qwen3 0.6B Q40. On the friend's machine:

```sh
git clone https://github.com/b4rtaz/distributed-llama.git
cd distributed-llama
git checkout 4074c0f3fc02800346ccd6df3293915d4276c3d2
make dllama
python3 launch.py qwen3_0.6b_q40 -skip-run -skip-script

./dllama inference \
  --model models/qwen3_0.6b_q40/dllama_model_qwen3_0.6b_q40.m \
  --tokenizer models/qwen3_0.6b_q40/dllama_tokenizer_qwen3_0.6b_q40.t \
  --buffer-float-type q80 \
  --prompt 'Hello' --steps 16 --max-seq-len 512 --nthreads 4 \
  --workers 192.168.196.82:9999
```

This example allows a CPU root with a GPU worker; the friend can instead build
Vulkan support and add their own GPU flags. It must be Distributed Llama, rather
than an Ollama or llama.cpp RPC client. Its model format also differs from GGUF.

Only choose a larger model after measuring GPU memory usage. This laptop has
4 GiB VRAM shared with other GPU applications, and the slice, caches, and
temporary allocations all need room. An 8B Q40 model split across just two nodes
is a tight fit and is not a promised working configuration.

The local Ethernet link's speed does not establish the friend's effective
ZeroTier throughput. Frequent tensor synchronization means Internet latency,
bandwidth, and relaying can dominate; benchmark root-only versus the two-node
setup before expecting an inference speedup.

## Validation performed

- The pinned Vulkan package builds on this NixOS host.
- All 37 upstream Vulkan kernel tests pass on the RTX 3050 Ti with NVIDIA-only
  device selection. The validation layer reports no errors or warnings.
- Tests run from `/tmp`, exercising installed shader lookup without a checkout
  as the working directory. No model weights are needed for these tests.
- The flake's module checks pass, and the generated systemd unit passes
  `systemd-analyze verify`.
- The package's runtime closure is about 48 MiB and includes no CUDA toolkit.

The system service has not been activated. Its dynamic-user/device permissions,
live firewall behavior, and inference with the friend's root have not been
tested. A successful kernel test does not establish model fit or remote inference
performance.

## Removal

While standalone, remove this directory to remove the experiment. If integrated,
first remove its import and settings (or disable the service), rebuild the host,
and then remove its files. Stopping or removing the service releases its model
allocations. Nix garbage collection can later remove unreferenced build outputs.

## Sources

- [Upstream source and architecture](https://github.com/b4rtaz/distributed-llama/tree/4074c0f3fc02800346ccd6df3293915d4276c3d2)
- [GPU setup](https://github.com/b4rtaz/distributed-llama/blob/4074c0f3fc02800346ccd6df3293915d4276c3d2/docs/HOW_TO_RUN_GPU.md)
- [Worker network protocol](https://github.com/b4rtaz/distributed-llama/blob/4074c0f3fc02800346ccd6df3293915d4276c3d2/src/nn/nn-network.cpp)
