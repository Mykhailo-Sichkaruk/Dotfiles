{
  config,
  lib,
  modulesPath,
  ...
}:

{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [
    "usbmon"
    "nvme"
    "xhci_pci"
    "usbhid"
    "usb_storage"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [
    "dm-snapshot"
    "tcp_bbr"
    "sch_fq"
  ];
  boot.extraModulePackages = [ ];
  boot.kernel.sysctl = {
    "vm.swappiness" = 50;
    "vm.overcommit_memory" = 0;
    "kernel.core_pattern" = "|/bin/false";
    "net.ipv4.tcp_fastopen" = 3;
    "net.core.default_qdisc" = "fq";
    "net.ipv4.tcp_congestion_control" = "bbr";
    "net.ipv4.tcp_mtu_probing" = 1;
    "vm.page-cluster" = 0;
    "vm.watermark_scale_factor" = 125;
    "kernel.sysrq" = 1;
  };

  boot.kernelParams = [
    "amd_pstate=active"
    "log_buf_len=16M"
    "transparent_hugepage=madvise"
  ];
  boot.blacklistedKernelModules = [
    "nouveau"
  ];

  boot.zswap = {
    enable = true;
    maxPoolPercent = 30;
    compressor = "zstd";
    shrinkerEnabled = true;
    acceptThresholdPercent = 90;
    zpool = "zsmalloc";
  };

  fileSystems."/" = {
    device = "/dev/disk/by-uuid/ffb7c1c3-8f4c-4a08-a077-5f5bcc4000bf";
    fsType = "ext4";
    options = [
      "noatime"
      "nodiratime"
    ];
  };

  fileSystems."/home" = {
    device = "/dev/disk/by-uuid/b3c535a1-40bd-4fcc-9d83-e92a62a3e372";
    fsType = "ext4";
    options = [
      "noatime"
      "nodiratime"
    ];
  };

  swapDevices = [
    {
      device = "/dev/disk/by-uuid/41fefdac-c7a1-429f-8ee9-76d29f0c61ed";
    }
  ];

  networking.useDHCP = lib.mkDefault true;
  networking.interfaces.enp2s0.useDHCP = lib.mkDefault true;
  networking.interfaces.wlo1.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
  hardware.amdgpu.opencl.enable = true;
  powerManagement.powertop.enable = false;

  hardware = {
    i2c.group = "i2c";
    graphics = {
      enable = true;
      enable32Bit = true;
    };
    bluetooth = {
      enable = true;
      powerOnBoot = true;
      settings.General = {
        Enable = "Source,Sink,Media,Socket";
        Experimental = true;
      };
    };
  };
}
