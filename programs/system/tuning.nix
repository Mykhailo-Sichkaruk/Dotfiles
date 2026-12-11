{ lib, ... }:

let
  # Memory pressure (share of time tasks stall on memory) above which
  # systemd-oomd kills the worst user cgroup. The NixOS module default of 80%
  # only acts after a long freeze; Fedora uses 50% for user sessions.
  userMemoryPressureLimit = "50%";
in
{
  boot = {
    kernel.sysctl = {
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
      "kernel.hung_task_timeout_secs" = 30;
      "kernel.hung_task_warnings" = 2;
      "kernel.hung_task_all_cpu_backtrace" = 1;
      "kernel.nmi_watchdog" = 1;
      "kernel.softlockup_all_cpu_backtrace" = 1;
      "net.ipv4.ip_unprivileged_port_start" = 80;
    };

    kernelParams = [
      "log_buf_len=16M"
      "transparent_hugepage=madvise"
    ];
    zswap = {
      enable = true;
      maxPoolPercent = 30;
      compressor = "zstd";
      shrinkerEnabled = true;
      acceptThresholdPercent = 90;
      zpool = "zsmalloc";
    };
  };
  systemd = {
    oomd = {
      enable = true;
      enableUserSlices = true;
      enableSystemSlice = true;
    };
    slices = {
      "-".sliceConfig.ManagedOOMSwap = "kill";
      user.sliceConfig.ManagedOOMMemoryPressureLimit = userMemoryPressureLimit;
      machine.sliceConfig = {
        ManagedOOMMemoryPressure = "kill";
        ManagedOOMMemoryPressureLimit = "96%";
      };
    };
    # systemd-oomd kills whole leaf cgroups. The logind session scope holds
    # i3, so killing it logs out. Pick it only when no other candidate is left.
    # oomd honors this because session scopes are owned by root.
    units."session-.scope" = {
      overrideStrategy = "asDropin";
      text = ''
        [Scope]
        ManagedOOMPreference=avoid
      '';
    };
    # Replaces the oomd module's drop-in for every user-manager slice (fixed
    # at 80%) so app.slice and the other user slices share the limit above.
    user.units."slice".text = lib.mkForce ''
      [Slice]
      ManagedOOMMemoryPressure=kill
      ManagedOOMMemoryPressureLimit=${userMemoryPressureLimit}
    '';
    coredump.enable = false;
  };
  services.sysstat = {
    enable = true;
    collect-frequency = "minutely";
  };
}
