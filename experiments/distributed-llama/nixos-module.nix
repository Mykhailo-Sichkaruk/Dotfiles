{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.my.services.distributedLlamaWorker;
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;
  octet = "(25[0-5]|2[0-4][0-9]|1[0-9]{2}|[1-9]?[0-9])";
  ipv4 = types.strMatching "${octet}\\.${octet}\\.${octet}\\.${octet}";
  # Fallbacks keep the expressions evaluable so missing values produce assertions.
  address = if cfg.listenAddress == null then "0.0.0.0" else cfg.listenAddress;
  peer = if cfg.peerAddress == null then "0.0.0.0" else cfg.peerAddress;
  interface = if cfg.zeroTierInterface == null then "zt-unset" else cfg.zeroTierInterface;
  nvidiaIcd = "/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json";
  destination = "-d ${address}/32 -p tcp --dport ${toString cfg.port}";
  allowed = "-i ${interface} -s ${peer}/32 ${destination} -j nixos-fw-accept";
  denied = "${destination} -j DROP";
in
{
  options.my.services.distributedLlamaWorker = {
    enable = mkEnableOption "the experimental NVIDIA Distributed Llama worker";
    autoStart = mkEnableOption "starting the worker at boot";
    package = mkOption {
      type = types.package;
      default = pkgs.callPackage ./package.nix { };
      description = "Distributed Llama built with Vulkan support.";
    };
    listenAddress = mkOption {
      type = types.nullOr ipv4;
      default = null;
      description = "This machine's IPv4 address on the selected ZeroTier network.";
    };
    peerAddress = mkOption {
      type = types.nullOr ipv4;
      default = null;
      description = "The friend's ZeroTier IPv4 address allowed to connect.";
    };
    zeroTierInterface = mkOption {
      type = types.nullOr (types.strMatching "zt[a-zA-Z0-9]+");
      default = null;
      description = "The interface belonging to the shared ZeroTier network.";
    };
    port = mkOption {
      type = types.port;
      default = 9999;
      description = "Worker TCP port; reserved on listenAddress for the selected peer.";
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.listenAddress != null && address != "0.0.0.0";
        message = "distributed-llama-worker: set a specific ZeroTier listenAddress.";
      }
      {
        assertion = cfg.peerAddress != null && peer != "0.0.0.0" && peer != address;
        message = "distributed-llama-worker: set the friend's distinct ZeroTier peerAddress.";
      }
      {
        assertion = cfg.zeroTierInterface != null;
        message = "distributed-llama-worker: set zeroTierInterface.";
      }
      {
        assertion = config.services.zerotierone.enable && config.hardware.graphics.enable;
        message = "distributed-llama-worker: enable ZeroTier and hardware.graphics; the NVIDIA driver must be installed.";
      }
      {
        assertion = config.networking.firewall.enable && !config.networking.nftables.enable;
        message = "distributed-llama-worker: this experiment requires the NixOS iptables firewall.";
      }
    ];

    # Insert both rules BEFORE trusted-interface, established-connection and
    # general port allowances. Never trust an entire ZeroTier interface.
    networking.firewall.extraCommands = ''
      iptables -I nixos-fw 1 ${denied}
      iptables -I nixos-fw 1 ${allowed}
    '';
    networking.firewall.extraStopCommands = ''
      iptables -D nixos-fw ${allowed} 2>/dev/null || true
      iptables -D nixos-fw ${denied} 2>/dev/null || true
    '';

    systemd.services.distributed-llama-worker = {
      description = "Distributed Llama GPU worker for one ZeroTier peer";
      wantedBy = lib.optional cfg.autoStart "multi-user.target";
      wants = [ "network-online.target" ];
      requires = [ "zerotierone.service" ];
      after = [
        "network-online.target"
        "zerotierone.service"
      ];
      unitConfig.StartLimitIntervalSec = 0;
      environment = {
        # Only enumerate NVIDIA devices: its index is now 0. A missing or broken
        # driver must fail instead of selecting AMD or a software Vulkan device.
        VK_DRIVER_FILES = nvidiaIcd;
        XDG_CACHE_HOME = "/var/cache/distributed-llama-worker";
      };
      serviceConfig = {
        ExecStartPre = "${pkgs.coreutils}/bin/test -r ${nvidiaIcd}";
        ExecStart = "${pkgs.coreutils}/bin/stdbuf -oL -eL ${cfg.package}/bin/dllama worker --host ${address} --port ${toString cfg.port} --nthreads 1 --gpu-index 0 --net-turbo 0";
        Restart = "always";
        RestartSec = "10s";
        DynamicUser = true;
        SupplementaryGroups = [
          "video"
          "render"
        ];
        CacheDirectory = "distributed-llama-worker";
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_UNIX"
          "AF_NETLINK"
        ];
        # An additional per-service restriction, alongside the host firewall.
        IPAddressDeny = "any";
        IPAddressAllow = [ "${peer}/32" ];
      };
    };
  };
}
