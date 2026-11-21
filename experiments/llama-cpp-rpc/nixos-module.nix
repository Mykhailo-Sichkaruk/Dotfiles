{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.my.services.llamaCppRpc;
  octet = "(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])";
  ipv4 = lib.types.strMatching "${octet}\\.${octet}\\.${octet}\\.${octet}";
  address = if cfg.listenAddress == null then "0.0.0.0" else cfg.listenAddress;
  peer = if cfg.peerAddress == null then "0.0.0.0" else cfg.peerAddress;
  interface = if cfg.zeroTierInterface == null then "zt-unset" else cfg.zeroTierInterface;
  nvidiaIcd = "/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json";
  destination = "-d ${address}/32 -p tcp --dport ${toString cfg.port}";
  allowed = "-i ${interface} -s ${peer}/32 ${destination} -j nixos-fw-accept";
  denied = "${destination} -j DROP";
in
{
  options.my.services.llamaCppRpc = {
    enable = lib.mkEnableOption "an NVIDIA-only llama.cpp RPC worker for one ZeroTier peer";
    autoStart = lib.mkEnableOption "starting the llama.cpp RPC worker at boot";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ./package.nix { };
      description = "llama.cpp with matching RPC protocol and Vulkan support.";
    };
    listenAddress = lib.mkOption {
      type = lib.types.nullOr ipv4;
      default = null;
      description = "This host's IPv4 address on the shared ZeroTier network.";
    };
    peerAddress = lib.mkOption {
      type = lib.types.nullOr ipv4;
      default = null;
      description = "The friend's ZeroTier IPv4 address permitted to connect.";
    };
    zeroTierInterface = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "zt[a-zA-Z0-9]+");
      default = null;
      description = "Interface for the shared ZeroTier network.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 50052;
      description = "TCP port reserved on listenAddress for this RPC worker.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.listenAddress != null && address != "0.0.0.0";
        message = "llama-cpp-rpc: set a specific ZeroTier listenAddress.";
      }
      {
        assertion = cfg.peerAddress != null && peer != "0.0.0.0" && peer != address;
        message = "llama-cpp-rpc: set the friend's distinct ZeroTier peerAddress.";
      }
      {
        assertion = cfg.zeroTierInterface != null;
        message = "llama-cpp-rpc: set zeroTierInterface.";
      }
      {
        assertion = config.services.zerotierone.enable && config.hardware.graphics.enable;
        message = "llama-cpp-rpc: enable ZeroTier and hardware.graphics and install the NVIDIA driver.";
      }
      {
        assertion = config.networking.firewall.enable && !config.networking.nftables.enable;
        message = "llama-cpp-rpc: this module requires the NixOS iptables firewall.";
      }
    ];

    # These run before broader trusted-interface and port allowances. Do not
    # expose this unauthenticated RPC protocol to every ZeroTier member.
    networking.firewall.extraCommands = ''
      iptables -w -I nixos-fw 1 ${denied}
      iptables -w -I nixos-fw 1 ${allowed}
    '';
    networking.firewall.extraStopCommands = ''
      iptables -w -D nixos-fw ${allowed} 2>/dev/null || true
      iptables -w -D nixos-fw ${denied} 2>/dev/null || true
    '';

    systemd.services.llama-cpp-rpc-worker = {
      description = "NVIDIA llama.cpp RPC worker for one ZeroTier peer";
      wantedBy = lib.optional cfg.autoStart "multi-user.target";
      wants = [ "network-online.target" ];
      requires = [ "zerotierone.service" ];
      after = [
        "network-online.target"
        "zerotierone.service"
      ];
      unitConfig.StartLimitIntervalSec = 0;
      environment = {
        VK_DRIVER_FILES = nvidiaIcd;
        GGML_RPC_NO_RDMA = "1";
        LLAMA_CACHE = "/var/cache/llama-cpp-rpc";
      };
      serviceConfig = {
        ExecStartPre = "${pkgs.coreutils}/bin/test -r ${nvidiaIcd}";
        ExecStart = "${pkgs.coreutils}/bin/stdbuf -oL -eL ${cfg.package}/bin/ggml-rpc-server -H ${address} -p ${toString cfg.port} -d Vulkan0 -c";
        Restart = "always";
        RestartSec = "10s";
        DynamicUser = true;
        SupplementaryGroups = [
          "video"
          "render"
        ];
        CacheDirectory = "llama-cpp-rpc";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_UNIX"
          "AF_NETLINK"
        ];
        IPAddressDeny = "any";
        IPAddressAllow = [ "${peer}/32" ];
      };
    };
  };
}
