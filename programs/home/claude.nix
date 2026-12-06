{
  config,
  lib,
  pkgs-unstable,
  ...
}:

let
  dotfilesClaude = "${config.home.homeDirectory}/newDot/Dotfiles/home/.claude";
  personalClaude = "${config.home.homeDirectory}/.claude";

  linkInto = dir: target: name: {
    name = "${dir}/${name}";
    value.source = config.lib.file.mkOutOfStoreSymlink "${target}/${name}";
  };

  fromDotfiles = [
    "CLAUDE.md"
    "settings.json"
    "plugins"
    "skills"
    "starship.toml"
    "statusline-command.sh"
  ];

  fromPersonal = [
    "keybindings.json"
    "chrome"
  ];

  # Runtime secret, kept outside Git and the Nix store (mode 600).
  githubTokenFile = "${config.home.homeDirectory}/.secrets/github-mcp-token";

  npxServer = args: {
    command = "npx";
    args = [ "-y" ] ++ args;
  };
in
{
  home.file = lib.listToAttrs (
    map (linkInto ".claude-uniit" dotfilesClaude) fromDotfiles
    ++ map (linkInto ".claude-uniit" personalClaude) fromPersonal
  );

  # Claude-only servers. Home Manager bundles them into the wrapped `claude`
  # binary as the `claude-code-home-manager` plugin, so every config dir gets
  # them. Servers shared with other clients belong in `programs.mcp.servers`.
  programs.claude-code.mcpServers = {
    dbeaver = npxServer [ "dbeaver-mcp-server@latest" ] // {
      env = {
        DBEAVER_DEBUG = "true";
        DBEAVER_TIMEOUT = "60000";
      };
    };
    drawio = npxServer [ "@drawio/mcp" ];
    figma = {
      type = "http";
      url = "https://mcp.figma.com/mcp";
    };
    figma-bridge = npxServer [ "@gethopp/figma-mcp-bridge" ];
    github = {
      type = "http";
      url = "https://api.githubcopilot.com/mcp";
      # Claude runs this through a shell at connect time.
      headersHelper = ''printf '{"Authorization":"Bearer %s"}' "$(cat ${githubTokenFile})"'';
    };
    # Stable shadcn 3.7.0 depends on the insecure pnpm 9 package.
    shadcn = {
      command = lib.getExe pkgs-unstable.shadcn;
      args = [ "mcp" ];
    };
    tauri = npxServer [ "@hypothesi/tauri-mcp-server" ];
  };
}
