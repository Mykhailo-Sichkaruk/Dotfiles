{ lib, localPackages, ... }:

{
  systemd.user.services.github-notify-desktop = {
    Unit = {
      Description = "Poll GitHub notifications and send them to Dunst";
      After = [ "dunst.service" ];
      Wants = [ "dunst.service" ];
      PartOf = [ "graphical-session.target" ];
    };

    Service = {
      Type = "oneshot";
      ExecStart = "${lib.getExe localPackages.ghNotifyDesktop} -p -c";
      Environment = [ "GH_ND_ICON=dark" ];
      SuccessExitStatus = "3";
    };
  };

  systemd.user.timers.github-notify-desktop = {
    Unit = {
      Description = "Check GitHub notifications every two minutes";
      PartOf = [ "graphical-session.target" ];
    };

    Timer = {
      OnActiveSec = "10s";
      OnUnitInactiveSec = "2m";
    };

    Install.WantedBy = [ "graphical-session.target" ];
  };
}
