{
  config,
  inputs,
  lib,
  pkgs,
  pkgs-unstable,
  localPackages,
  ...
}:

{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    inputs.nix-index-database.nixosModules.default
    ../../modules/nixos/packages.nix
    ../../modules/nixos/shared-settings.nix
    ../../hardware-configuration.nix
    ./hardware.nix
    ./displays.nix
    ../../programs/system/nix.nix
    ../../programs/system/networking.nix
    ../../programs/system/desktop.nix
    ../../programs/system/tuning.nix
    ../../programs/system/tlp.nix
    ../../programs/system/headphones-only.nix
    ../../programs/system/jscpd-tei.nix
    ../../programs/system/netdata.nix
    ../../experiments/distributed-llama/nixos-module.nix
  ];

  home-manager = {
    useGlobalPkgs = true;
    backupFileExtension = "backup";
    extraSpecialArgs = { inherit localPackages pkgs-unstable; };
    users.ms = import ../../home-manager.nix;
  };

  my.services.jscpdTei.enable = true;
  my.services.distributedLlamaWorker = {
    enable = false;
    autoStart = false;
    listenAddress = "192.168.196.82";
    peerAddress = "192.168.196.209";
    zeroTierInterface = "ztuzeuqosd";
    port = 9999;
  };

  time.timeZone = "Europe/Bratislava";
  i18n.defaultLocale = "en_US.UTF-8";
  console.useXkbConfig = true;

  services = {
    sunshine = {
      enable = false;
      autoStart = true;
      openFirewall = true;
      settings.port = 47989;
    };
    ddccontrol.enable = true;
    # Resolve FHS paths such as /bin/bash for third-party scripts, including
    # Claude Code plugin MCP servers that hardcode them.
    envfs.enable = true;
    atd.enable = true;
    fstrim.enable = true;
    openssh.enable = true;
    pcscd.enable = true;
    udev.extraRules = ''
      SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{power/control}="auto"
    '';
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
      flake = config.my.dotfiles.directory;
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
