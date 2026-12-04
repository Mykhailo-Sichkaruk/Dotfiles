{
  config,
  lib,
  osConfig,
  ...
}:

let
  # The hub runs from this working copy: its built web UI and metrics.json are read from here.
  repo = "${config.home.homeDirectory}/workspace/health-monitor";
in
{
  # health-monitor hub: the HTTP API that the phone syncs to, and the web UI. It binds 127.0.0.1
  # and the ZeroTier addresses in hub.env (HM_BIND, HM_PEERS; kept outside Git), never 0.0.0.0.
  systemd.user.services.hm-hub = {
    Unit = {
      Description = "health-monitor hub (API and web UI)";
      ConditionPathExists = "${repo}/flake.nix";
    };

    Service = {
      WorkingDirectory = repo;
      EnvironmentFile = "%h/.config/health-monitor/hub.env";
      ExecStart = "${lib.getExe osConfig.nix.package} develop ${repo}#default --command pnpm --silent --filter @hm/hub hm serve";
      Restart = "on-failure";
      RestartSec = 5;
    };

    Install.WantedBy = [ "default.target" ];
  };
}
