{
  config,
  lib,
  localPackages,
  osConfig,
  pkgs,
  ...
}:

let
  archiEnabled = config.my.apps.archi.enable;
  client = osConfig.my.services.jscpdTei.client;
  python = pkgs.python3.withPackages (ps: [ ps.tomlkit ]);
  codexConfig = config.home.file.".codex/config.toml";
in
{
  options.my.apps.ankiConnect.port = lib.mkOption {
    type = lib.types.port;
    default = 8765;
    description = "AnkiConnect port shared by the Anki add-on and Codex's MCP client.";
  };

  config = {
    programs = {
      mcp = {
        enable = true;
        servers = {
          archi = lib.mkIf archiEnabled {
            url = osConfig.my.apps.archiMcp.url;
          };
          # Attaches to the running Chrome instead of launching a new profile.
          chrome-devtools = {
            command = "npx";
            args = [
              "-y"
              "chrome-devtools-mcp@latest"
              "--autoConnect"
            ];
          };
          jscpd = {
            command = lib.getExe localPackages.jscpd;
            args = [
              "--mcp"
              "--semantic"
              "--semantic-url"
              client.url
              "--semantic-model"
              client.model
              "."
            ];
          };
        };
      };
      claude-code.enableMcpIntegration = true;
      codex = {
        enableMcpIntegration = true;
        settings.mcp_servers = {
          # Per-client settings replace a whole shared server in this HM release.
          jscpd = {
            inherit (config.programs.mcp.servers.jscpd) command args;
            startup_timeout_sec = 120.0;
          };
          archi = lib.mkIf archiEnabled {
            inherit (config.programs.mcp.servers.archi) url;
            enabled = true;
            tools =
              lib.genAttrs
                [
                  "folders"
                  "list_script_engines"
                  "list_views"
                  "run_script"
                  "search"
                  "status"
                ]
                (_: {
                  approval_mode = "approve";
                });
          };
          anki-mcp = {
            command = "npx";
            args = [
              "-y"
              "@ankimcp/anki-mcp-server"
              "--stdio"
            ];
            enabled = true;
            startup_timeout_sec = 80.0;
            tools.sync.approval_mode = "approve";
            env.ANKI_CONNECT_URL = "http://127.0.0.1:${toString config.my.apps.ankiConnect.port}";
          };
        };
      };
    };
    # Let the native module serialize/transform MCP settings, but keep the live
    # file writable: Codex stores preferences and project trust beside them.
    home.file.".codex/config.toml".target = "${config.xdg.configHome}/codex/nix-settings.toml";
    home.activation.codexMcpSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${python}/bin/python3 ${./merge-codex-settings.py} \
        ${codexConfig.source} \
        ${lib.escapeShellArg "${config.home.homeDirectory}/.codex/config.toml"}
    '';
  };
}
