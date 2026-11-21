{
  description = "llama.cpp b11787 RPC v8 worker on NVIDIA Vulkan over ZeroTier";
  inputs.nixpkgs.url = "github:nixos/nixpkgs/8ce73368d1efd4d657e9064d29b144a52046b4e8";

  outputs =
    { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      inherit (nixpkgs) lib;
      rpc = pkgs.callPackage ./package.nix { };
      settings = import ./worker-settings.nix;
      nvidiaIcd = "/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json";
      worker = pkgs.writeShellApplication {
        name = "llama-cpp-rpc-worker";
        text = ''
          if (( $# != 0 )); then
            echo "This worker uses worker-settings.nix; use the rpc-server app for custom arguments." >&2
            exit 2
          fi
          if [[ ! -r ${lib.escapeShellArg nvidiaIcd} ]]; then
            echo "The NixOS NVIDIA Vulkan driver is unavailable: ${nvidiaIcd}" >&2
            exit 1
          fi
          export VK_DRIVER_FILES=${lib.escapeShellArg nvidiaIcd}
          export GGML_RPC_NO_RDMA=1
          exec ${rpc}/bin/ggml-rpc-server ${
            lib.escapeShellArgs [
              "-H"
              settings.listenAddress
              "-p"
              (toString settings.port)
              "-d"
              "Vulkan0"
              "-c"
            ]
          }
        '';
      };
      devices = pkgs.writeShellApplication {
        name = "llama-cpp-rpc-devices";
        text = ''
          export VK_DRIVER_FILES=${lib.escapeShellArg nvidiaIcd}
          exec ${rpc}/bin/llama-cli --list-devices
        '';
      };
      smokeTest = pkgs.callPackage ./smoke-test.nix { rpcPackage = rpc; };
      evaluate =
        workerOptions:
        nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [
            ./nixos-module.nix
            {
              system.stateVersion = "26.05";
              services.zerotierone.enable = true;
              hardware.graphics.enable = true;
              my.services.llamaCppRpc = workerOptions;
            }
          ];
        };
      enabled = (evaluate (settings // { enable = true; })).config;
      disabled = (evaluate { }).config;
      missingPeer =
        (evaluate (
          settings
          // {
            enable = true;
            peerAddress = null;
          }
        )).config;
      failedWorkerAssertions =
        cfg:
        builtins.filter (
          entry: !entry.assertion && lib.hasPrefix "llama-cpp-rpc:" entry.message
        ) cfg.assertions;
      app = program: {
        type = "app";
        inherit program;
        meta.description = "llama.cpp b11787 RPC worker tools";
      };
    in
    {
      packages.${system} = {
        default = rpc;
        llama-cpp = rpc;
        inherit worker;
        worker-unit = enabled.systemd.units."llama-cpp-rpc-worker.service".unit;
      };
      apps.${system} = {
        default = app (lib.getExe worker);
        worker = app (lib.getExe worker);
        devices = app (lib.getExe devices);
        rpc-server = app "${rpc}/bin/ggml-rpc-server";
        cli = app "${rpc}/bin/llama-cli";
        completion = app "${rpc}/bin/llama-completion";
        smoke-test = app (lib.getExe smokeTest);
      };
      nixosModules.default = import ./nixos-module.nix;
      lib.workerExample = enabled;
      checks.${system}.module =
        assert failedWorkerAssertions enabled == [ ];
        assert failedWorkerAssertions missingPeer != [ ];
        assert !(disabled.systemd.services ? llama-cpp-rpc-worker);
        assert
          !(lib.hasInfix "--dport ${toString settings.port}" disabled.networking.firewall.extraCommands);
        assert enabled.networking.firewall.allowedTCPPorts == [ ];
        assert
          enabled.systemd.services.llama-cpp-rpc-worker.wantedBy
          == lib.optional settings.autoStart "multi-user.target";
        assert enabled.systemd.services.llama-cpp-rpc-worker.environment.VK_DRIVER_FILES == nvidiaIcd;
        assert lib.hasInfix "-d Vulkan0 -c"
          enabled.systemd.services.llama-cpp-rpc-worker.serviceConfig.ExecStart;
        assert lib.hasInfix
          "-i ${settings.zeroTierInterface} -s ${settings.peerAddress}/32 -d ${settings.listenAddress}/32"
          enabled.networking.firewall.extraCommands;
        pkgs.runCommand "llama-cpp-rpc-module-check" { } ''
          touch "$out"
        '';
    };
}
