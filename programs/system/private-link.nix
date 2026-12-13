{
  config,
  lib,
  pkgs,
  ...
}:

let
  profile = "/etc/private-link/config.json";
  runtime = "/run/private-link";
  routes = "${runtime}/routes";
  network = "${runtime}/network";
  socket = "${runtime}/register.sock";
  zone = "home.arpa";
  publisher = config.users.users.ms.name;
  account = "private-link";
  networkTool = pkgs.writeShellScript "private-link-network" ''
    exec ${lib.getExe pkgs.python3} ${../../scripts/private-link-network.py} "$@"
  '';
  tool = pkgs.writeShellScriptBin "private-link" ''
    exec ${lib.getExe pkgs.python3} ${../../scripts/private-link.py} ${socket} ${zone} "$@"
  '';
in
{
  users.groups.${account} = { };
  users.users.${account} = {
    isSystemUser = true;
    group = account;
  };

  environment.systemPackages = [
    tool
    pkgs.android-tools
  ];

  networking.firewall.extraCommands = ''
    ${networkTool} firewall ${profile}
  ''
  + lib.concatMapStrings (interface: ''
    iptables -A nixos-fw -i ${interface} -d 224.0.0.251/32 -p udp --dport 5353 -j nixos-fw-accept
    ip6tables -A nixos-fw -i ${interface} -d ff02::fb/128 -p udp --dport 5353 -j nixos-fw-accept
  '') config.networking.wireless.interfaces;

  services.dnsmasq = {
    enable = true;
    settings = {
      bind-dynamic = true;
      listen-address = "127.0.0.1";
      conf-dir = "${network},*.conf";
      local = "/${zone}/";
    };
  };

  systemd = {
    tmpfiles.rules = [
      "d ${runtime} 0755 root root -"
      "d ${network} 0750 root ${account} -"
      "d ${routes} 0700 ${account} ${account} -"
    ];

    sockets.private-link = {
      wantedBy = [ "sockets.target" ];
      socketConfig = {
        ListenStream = socket;
        SocketUser = publisher;
        SocketMode = "0600";
        RemoveOnStop = true;
      };
      unitConfig.ConditionPathExists = profile;
    };

    services = {
      zerotierone.preStart = lib.mkAfter ''
        ${networkTool} join ${profile} /var/lib/zerotier-one/networks.d
      '';

      private-link-network = {
        description = "Prepare the private link's runtime network settings";
        requires = [ "systemd-tmpfiles-setup.service" ];
        after = [ "systemd-tmpfiles-setup.service" ];
        environment.PYTHONUNBUFFERED = "1";
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${networkTool} prepare ${profile} ${network} ${zone}";
        };
      };

      dnsmasq = {
        wants = [ "private-link-network.service" ];
        requires = [ "firewall.service" ];
        after = [
          "private-link-network.service"
          "firewall.service"
        ];
      };

      private-link-proxy = {
        description = "Private link web gateway";
        wantedBy = [ "multi-user.target" ];
        requires = [
          "private-link-network.service"
          "firewall.service"
          "zerotierone.service"
        ];
        after = [
          "private-link-network.service"
          "firewall.service"
          "zerotierone.service"
        ];
        unitConfig.ConditionPathExists = profile;
        startLimitIntervalSec = 0;
        serviceConfig = {
          User = account;
          Group = account;
          ExecStart = "${lib.getExe pkgs.traefik} --configFile=${network}/traefik.yaml";
          AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
          CapabilityBoundingSet = [ "CAP_NET_BIND_SERVICE" ];
          NoNewPrivileges = true;
          ProtectHome = true;
          ProtectSystem = "strict";
          Restart = "on-failure";
          RestartSec = "10s";
        };
      };

      private-link = {
        description = "Register and verify private web routes";
        requires = [ "private-link-proxy.service" ];
        after = [ "private-link-proxy.service" ];
        serviceConfig = {
          User = account;
          Group = account;
          ExecStart = "${lib.getExe tool} broker ${routes} ${network}/address";
          ExecStopPost = "${pkgs.findutils}/bin/find ${routes} -maxdepth 1 -type f -name share-*.toml -delete";
          Restart = "on-failure";
          NoNewPrivileges = true;
          ProtectHome = true;
          ProtectSystem = "strict";
          ReadWritePaths = [ routes ];
        };
      };
    };
  };
}
