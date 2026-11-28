_:

{
  networking = {
    hostName = "mykhailos_nixos";
    wireless = {
      enable = true;
      interfaces = [ "wlo1" ];
      userControlled = true;
      allowAuxiliaryImperativeNetworks = true;
      secretsFile = "/etc/wpa_supplicant-secrets.conf";
      networks = {
        "Mi 9 SE" = {
          pskRaw = "ext:psk_mi9se";
        };
        TheSpot = {
          pskRaw = "ext:psk_TheSpot";
        };
        DL4i = {
          # authProtocols = [ "WPA3-Personal" ];
          pskRaw = "ext:psk_dl4i";
          priority = 10;
        };
        eduroam = {
          authProtocols = [ "WPA-EAP" ];
          auth = ''
            proto=RSN
            pairwise=CCMP
            auth_alg=OPEN
            eap=PEAP
            identity="xsichkaruk@stuba.sk"
            password=ext:password_eduroam
            phase2="auth=MSCHAPV2"
            mesh_fwding=1
            disabled=0
          '';
          priority = 5;
        };
        Ynet = {
          authProtocols = [ "WPA-EAP" ];
          auth = ''
            proto=RSN
            pairwise=CCMP
            auth_alg=OPEN
            eap=PEAP
            identity="misha0510@ynet.sk"
            password=ext:password_ynet
            phase2="auth=MSCHAPV2"
            mesh_fwding=1
            disabled=0
          '';
          priority = 11;
        };
        visitors = {
          pskRaw = "ext:psk_visitors";
          extraConfig = ''
            mesh_fwding=1
          '';
        };
        Uniit = {
          pskRaw = "ext:psk_uniit";
          extraConfig = ''
            mesh_fwding=1
            disabled=0
          '';
          priority = 6;
        };
      };
    };
    networkmanager.enable = false;
    extraHosts = "";
    # Thesis stack (~/workspace/school/diploma/stack): its Traefik listens on a
    # second loopback address because the work proxy holds 127.0.0.1:80.
    hosts."127.0.0.2" = [
      "dash.thesis"
      "library.thesis"
      "traefik.thesis"
      "learn.thesis"
    ];
    nameservers = [
      "1.1.1.1"
      "8.8.8.8"
    ];
    useDHCP = false;
    dhcpcd = {
      enable = true;
      extraConfig = ''
        allowinterfaces en* eth* enx* wl* br-*

        interface en*
          metric 50
        interface eth*
          metric 50
        interface enx*
          metric 50
        interface br*
          metric 50

        interface wl*
          metric 200
      '';
    };
    firewall = {
      enable = true;
      allowedUDPPorts = [
        80
        443
        3000
        8199
      ];
      allowedTCPPorts = [
        80
        443
        3000
        8199
      ];
    };
  };

  systemd.network.wait-online.enable = false;
  services.zerotierone = {
    enable = true;
    joinNetworks = [
      "65228d8d6d070ea3"
      "9f77fc393eb4037d"
    ];
    port = 9993;
  };
  services.openvpn.servers.stubaVPN = {
    autoStart = false;
    config = ''
      config /home/ms/Downloads/client.ovpn
    '';
  };
}
