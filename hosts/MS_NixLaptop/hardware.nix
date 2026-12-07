{
  config,
  lib,
  pkgs,
  ...
}:

{
  boot = {
    extraModulePackages = [ config.boot.kernelPackages.lenovo-legion-module ];
    blacklistedKernelModules = [ "nouveau" ];
    kernelParams = lib.mkBefore [ "amd_pstate=active" ];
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
    };
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/0792-F22C";
    fsType = "vfat";
  };

  # NVIDIA 620's Xorg driver opens libnvidia-allocator.so.1 by name during PRIME setup.
  services.displayManager.generic.environment.LD_LIBRARY_PATH =
    "${config.hardware.nvidia.package.out}/lib";

  systemd.services.touchpad-off-at-boot = {
    description = "Turn off the laptop touchpad at boot";
    wantedBy = [ "multi-user.target" ];
    unitConfig.ConditionPathExists = "/sys/bus/platform/devices/PNP0C09:00/touchpad";
    serviceConfig.Type = "oneshot";
    script = ''
      echo 0 > /sys/bus/platform/devices/PNP0C09:00/touchpad
    '';
  };

  hardware = {
    nvidia = {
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
    amdgpu.opencl.enable = true;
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
  powerManagement.powertop.enable = false;
}
