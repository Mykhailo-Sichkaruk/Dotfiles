{
  description = "Removable experiment: NVIDIA Distributed Llama worker over ZeroTier";

  # Match the laptop's existing nixpkgs pin without importing its other inputs.
  inputs.nixpkgs.url = "github:nixos/nixpkgs/26f4107e47e3ad0ffd0db220469ba83b6f6d96e8";

  outputs =
    { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      module = import ./nixos-module.nix;
      evaluate =
        settings:
        nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [
            module
            {
              system.stateVersion = "26.05";
              services.zerotierone.enable = true;
              hardware.graphics.enable = true;
              my.services.distributedLlamaWorker = settings;
            }
          ];
        };
      workerSettings = {
        enable = true;
        listenAddress = "192.168.196.82";
        peerAddress = "192.168.196.209";
        zeroTierInterface = "ztuzeuqosd";
      };
      enabled = (evaluate workerSettings).config;
      disabled = (evaluate { }).config;
      missingPeer = (evaluate (workerSettings // { peerAddress = null; })).config;
      failedWorkerAssertions =
        cfg:
        builtins.filter (
          entry: !entry.assertion && nixpkgs.lib.hasPrefix "distributed-llama-worker:" entry.message
        ) cfg.assertions;
    in
    {
      packages.${system} = rec {
        default = distributed-llama;
        distributed-llama = pkgs.callPackage ./package.nix { };
        worker-unit = enabled.systemd.units."distributed-llama-worker.service".unit;
      };

      nixosModules.default = module;

      # Evaluation only: this fixture neither activates nor starts a service.
      lib.workerExample = enabled;

      checks.${system}.module =
        assert failedWorkerAssertions enabled == [ ];
        assert failedWorkerAssertions missingPeer != [ ];
        assert !(disabled.systemd.services ? distributed-llama-worker);
        assert !(nixpkgs.lib.hasInfix "--dport 9999" disabled.networking.firewall.extraCommands);
        assert enabled.networking.firewall.allowedTCPPorts == [ ];
        assert enabled.systemd.services.distributed-llama-worker.wantedBy == [ ];
        assert
          enabled.systemd.services.distributed-llama-worker.environment.VK_DRIVER_FILES
          == "/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json";
        assert nixpkgs.lib.hasInfix "--nthreads 1 --gpu-index 0"
          enabled.systemd.services.distributed-llama-worker.serviceConfig.ExecStart;
        assert nixpkgs.lib.hasInfix "-i ztuzeuqosd -s 192.168.196.209/32 -d 192.168.196.82/32"
          enabled.networking.firewall.extraCommands;
        pkgs.runCommand "distributed-llama-module-check" { } ''
          touch "$out"
        '';
    };
}
