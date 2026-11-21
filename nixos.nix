{
  config,
  lib,
  pkgs,
  ...
}:

let
  displayDpi = 112;
in
{
  imports = [
    ./experiments/distributed-llama/nixos-module.nix
    ./hardware-configuration.nix
    ./programs/system/tlp.nix
    ./programs/system/headphones-only.nix
    ./programs/system/jscpd-tei.nix
    ./programs/system/netdata.nix
  ];

  my.services.jscpdTei.enable = true;
  my.services.distributedLlamaWorker = {
    enable = false;
    autoStart = false;
    listenAddress = "192.168.196.82";
    peerAddress = "192.168.196.209";
    zeroTierInterface = "ztuzeuqosd";
    port = 9999;
  };

  nix = {
    package = pkgs.nixVersions.nix_2_35;
    optimise.automatic = true;
    daemonCPUSchedPolicy = "batch";
    daemonIOSchedClass = "idle";
    daemonIOSchedPriority = 7;
    settings = {
      extra-substituters = [
        "https://comfyui.cachix.org"
        "https://nix-community.cachix.org"
      ];
      extra-trusted-public-keys = [
        "comfyui.cachix.org-1:33mf9VzoIjzVbp0zwj+fT51HG0y31ZTK3nzYZAX0rec="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
      auto-optimise-store = true;
      build-dir = "/home/nix-build";
      download-buffer-size = 1024 * 1024;
      preallocate-contents = true;
      min-free = 3 * 1024 * 1024 * 1024;
      max-free = 4 * 1024 * 1024 * 1024;
      max-jobs = 3;
      cores = 6;
      max-substitution-jobs = 3;
      trusted-users = [ "ms" ];
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    };
  };

  home-manager.useGlobalPkgs = true;
  home-manager.backupFileExtension = "backup";

  boot = {
    kernel.sysctl = {
      "kernel.hung_task_timeout_secs" = 30;
      "kernel.hung_task_warnings" = 2;
      "kernel.hung_task_all_cpu_backtrace" = 1;
      "kernel.nmi_watchdog" = 1;
      "kernel.softlockup_all_cpu_backtrace" = 1;
      "net.ipv4.ip_unprivileged_port_start" = 80;
    };
    extraModulePackages = [ config.boot.kernelPackages.lenovo-legion-module ];
    loader = {
      efi.canTouchEfiVariables = true;
      grub = {
        enable = true;
        efiSupport = true;
        devices = [ "nodev" ];
        useOSProber = true;
      };
    };
    initrd.luks.devices.root = {
      allowDiscards = true;
      device = "/dev/disk/by-uuid/210151fe-69d0-4635-982d-ea2d6cdf907a";
      preLVM = true;
    };
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/0792-F22C";
    fsType = "vfat";
  };

  networking = {
    hostName = "mykhailos_nixos";
    wireless = {
      enable = true;
      interfaces = [ "wlo1" ];
      userControlled = true;
      allowAuxiliaryImperativeNetworks = true;
      secretsFile = "/etc/wpa_supplicant-secrets.conf";
      networks = {
        # TheSport = {
        #   pskRaw = "WeTheSpot2011";
        # };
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

  time.timeZone = "Europe/Bratislava";
  systemd.oomd = {
    enable = true;
    enableUserSlices = true;
    enableSystemSlice = true;
  };
  systemd.slices = {
    "-".sliceConfig.ManagedOOMSwap = "kill";
    machine.sliceConfig = {
      ManagedOOMMemoryPressure = "kill";
      ManagedOOMMemoryPressureLimit = "96%";
    };
  };
  systemd.network.wait-online.enable = false;
  systemd.coredump.enable = false;
  systemd.services.touchpad-off-at-boot = {
    description = "Turn off the laptop touchpad at boot";
    wantedBy = [ "multi-user.target" ];
    unitConfig.ConditionPathExists = "/sys/bus/platform/devices/PNP0C09:00/touchpad";
    serviceConfig.Type = "oneshot";
    script = ''
      echo 0 > /sys/bus/platform/devices/PNP0C09:00/touchpad
    '';
  };

  i18n.defaultLocale = "en_US.UTF-8";
  console.useXkbConfig = true;

  services = {
    sunshine = {
      enable = false;
      autoStart = true;
      openFirewall = true;
      settings.port = 47989;
    };
    autorandr =
      let
        laptopEdid = "00ffffffffffff0030ae5990000000001f1f0104a52213780754a5a7544c9b260f50540000000101010101010101010101010101010147798018713860403020360058c21000001a000000000000000000000000000000000000000000fd003ca5c1c128010a202020202020000000fe004c454e313536464844202020200056";

        samsungEdid = builtins.concatStringsSep "" [
          "00ffffffffffff004c2d107643344130ffff0103803c22782a94e5a6574da326"
          "0a5054254b00714f810081c081809500a9c0b3000101565e00a0a0a029503020"
          "350055512100001a000000fd0032641e973c000a202020202020000000fc004c"
          "53323744363078550a202020000000ff00484b32593730303939350a20200171"
          "020332f14790401f041303122309070783010000e2004fe305c00067030c0010"
          "00b84467d85dc401788000e60605015a5a005aa000a0a0a04650302035005551"
          "2100001a023a801871382d40582c450055512100001e00000000000000000000"
          "00000000000000000000000000000000000000000000000000000000000000f0"
        ];

        lgEdid = builtins.concatStringsSep "" [
          "00ffffffffffff001e6d965ca0bf07000c230103803c2278ea8cb5af4f43ab26"
          "0e5054210800d1c06140010101010101010101010101efe700a0a0a04c503020"
          "350055502100001a000000fd0030901ee63c000a202020202020000000fc004c"
          "4720554c545241474541520a000000ff003531324e544c4545583830380a0154"
          "020350f1230907074d100403011f13123f5d5e5f6061830100006d030c001000"
          "b83c20006001020367d85dc401788003e30f00186d1a0000020130900004614c"
          "614ce2006ae305c000e606050161614f6fc200a0a0a055503020350055502100"
          "001a565e00a0a0a029503020350055502100001a0000000000000000000000a1"
        ];

        laptop = {
          enable = true;
          primary = true;
          mode = "1920x1080";
          rate = "120.00";
        };
      in
      {
        enable = true;
        matchEdid = true;

        profiles = {
          laptop-internal = {
            fingerprint."eDP-1-0" = laptopEdid;

            config."eDP-1-0" = laptop // {
              position = "0x0";
            };
          };

          home-ls-ultragear = {
            fingerprint = {
              "eDP-1-0" = laptopEdid;
              "HDMI-A-1-0" = lgEdid;
            };

            config = {
              "eDP-1-0" = laptop // {
                position = "0x1440";
              };

              "HDMI-A-1-0" = {
                enable = true;
                primary = false;
                mode = "2560x1440";
                rate = "143.99";
                position = "0x0";
              };
            };
          };

          ynet-samsung-2 = {
            fingerprint = {
              "eDP-1-0" = laptopEdid;
              "HDMI-A-1-0" = samsungEdid;
            };

            config = {
              "eDP-1-0" = laptop // {
                position = "0x1440";
              };

              "HDMI-A-1-0" = {
                enable = true;
                primary = false;
                mode = "2560x1440";
                rate = "99.95";
                position = "0x0";
              };
            };
          };
        };
      };
    sysstat = {
      enable = true;
      collect-frequency = "minutely";
    };
    ddccontrol.enable = true;
    zerotierone = {
      enable = true;
      joinNetworks = [
        "65228d8d6d070ea3"
        "9f77fc393eb4037d"
      ];
      port = 9993;
    };
    openvpn.servers.stubaVPN = {
      autoStart = false;
      config = ''
        config /home/ms/Downloads/client.ovpn
      '';
    };
    atd.enable = true;
    fstrim.enable = true;
    displayManager = {
      defaultSession = "none+i3";
      logToFile = true;
      enable = true;
      autoLogin.user = "ms";
      autoLogin.enable = true;
    };
    blueman.enable = true;
    logind.settings.Login = {
      HandlePowerKey = "hibernate";
      HandlePowerKeyLongPress = "poweroff";
      HandleHibernateKey = "hibernate";
      HandleLidSwitch = "hibernate";
      HandleLidSwitchDocked = "hibernate";
      HandleLidSwitchExternalPower = "hibernate";
      PowerKeyIgnoreInhibited = "yes";
      SuspendKeyIgnoreInhibited = "yes";
      HibernateKeyIgnoreInhibited = "yes";
      LidSwitchIgnoreInhibited = "yes";
      RebootKeyIgnoreInhibited = "yes";
    };
    xserver = {
      videoDrivers = lib.mkForce [
        "nvidia"
      ];
      dpi = displayDpi;
      xkb.layout = "us,ua";
      xkb.options = "caps:escape,grp:alt_shift_toggle,compose:rctrl";
      autoRepeatInterval = 50;
      autoRepeatDelay = 250;
      enable = true;
      desktopManager.xterm.enable = false;
      windowManager.i3.enable = true;
      displayManager.sessionCommands = ''
        ${pkgs.autorandr}/bin/autorandr --change --match-edid || true
        xset r rate 250 50
        xset b off
      '';
      displayManager.lightdm = {
        enable = true;
        greeters.mini = {
          enable = true;
          user = "ms";
        };
      };
    };
    pipewire = {
      enable = true;
      pulse.enable = true;
    };
    libinput = {
      enable = true;
      touchpad = {
        tapping = true;
        tappingButtonMap = "lrm";
        additionalOptions = ''
          Option "ClickMethod" "buttonareas"
        '';
      };
    };
    openssh.enable = true;
    pcscd.enable = true;
    udev.extraRules = ''
      SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{power/control}="auto"
    '';
  };

  hardware.nvidia = {
    modesetting.enable = true;
    nvidiaSettings = true;
    open = false;
    package = config.boot.kernelPackages.nvidiaPackages.stable;

    powerManagement = {
      enable = true;
      finegrained = false;
    };

    prime = {
      sync.enable = false;
      reverseSync.enable = false;
      allowExternalGpu = true;
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };

      amdgpuBusId = "PCI:5:0:0";
      nvidiaBusId = "PCI:1:0:0";
    };
  };

  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common.default = "gtk";
  };

  security = {
    # pki.caCertificateBlacklist = [
    #   "emSign ECC Root CA - G3"
    #   "emSign ECC Root CA - C3"
    #   "emSign Root CA - G1"
    #   "emSign Root CA - C1"
    # ];
    polkit.enable = true;
    rtkit.enable = true;
    sudo = {
      enable = true;
      wheelNeedsPassword = true;
      extraConfig = ''
        Defaults timestamp_timeout=60
      '';
    };
    tpm2 = {
      enable = true;
      pkcs11.enable = true;
      tctiEnvironment.enable = true;
    };
    doas.enable = true;
  };

  users.users.ms = {
    home = "/home/ms";
    isNormalUser = true;
    linger = true;
    extraGroups = [
      "wireshark"
      "i2c"
      "dialout"
      "wheel"
      "video"
      "render"
      "transmission"
      "input"
      "tss"
      "wpa_supplicant"
    ];
    packages = [ ];
    shell = pkgs.fish;
  };
  users.defaultUserShell = pkgs.fish;

  documentation = {
    dev.enable = true;
    man.enable = true;
  };

  programs = {
    wireshark = {
      package = pkgs.wireshark;
      enable = false;
      dumpcap.enable = true;
      usbmon.enable = true;
    };
    direnv.enable = true;
    steam = {
      enable = false;
      remotePlay.openFirewall = true; # Open ports in the firewall for Steam Remote Play
      dedicatedServer.openFirewall = true; # Open ports in the firewall for Source Dedicated Server
      localNetworkGameTransfers.openFirewall = true; # Open ports in the firewall for Steam Local Network Game Transfers
    };
    kdeconnect.enable = false;
    appimage = {
      enable = true;
      binfmt = true;
    };
    nix-ld.enable = true;
    openvpn3.enable = true;
    fish.enable = true;
    gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
    };
    nh = {
      enable = true;
      clean.enable = true;
      clean.extraArgs = "--keep-since 4d --keep 3";
      flake = "/home/ms/newDot/Dotfiles";
    };
    dconf.enable = true;
  };

  environment = {
    systemPackages = with pkgs; [
      ddcutil
      man-pages
      man-pages-posix
      stdmanpages
      gtk3
      cachix
      gnupg
      i3status-rust
      fish
      wget
      vim
      git
      gh
      alacritty
      autorandr
      rofi
      pulsemixer
      xdotool
      lenovo-legion
      ffmpeg
      # nvtopPackages.full
      pciutils
      brightnessctl
    ];
    variables = {
      TERMINAL = "alacritty";
      GSETTINGS_SCHEMA_DIR = "${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}/glib-2.0/schemas";
    };
    sessionVariables = {
      GTK_THEME = "Adwaita:dark";
      LIBVA_DRIVER_NAME = "radeonsi";
      VDPAU_DRIVER = "radeonsi";
    };
  };

  virtualisation.docker.enable = false;
  virtualisation.docker.rootless = {
    enable = true;
    setSocketVariable = true;
    package = pkgs.docker_29;
  };

  fonts.packages = with pkgs; [
    nerd-fonts.fira-code
    noto-fonts-color-emoji
  ];

  system = {
    autoUpgrade = {
      enable = false;
      allowReboot = false;
    };
    stateVersion = "26.05";
  };
}
