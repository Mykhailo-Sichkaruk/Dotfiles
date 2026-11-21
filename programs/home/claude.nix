{
  config,
  lib,
  localPackages,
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
    "mcp.json"
    "plugins"
    "skills"
    "starship.toml"
    "statusline-command.sh"
  ];

  fromPersonal = [
    "keybindings.json"
    "chrome"
  ];
in
{
  # Home Manager loads this through a Claude plugin; ~/.claude/mcp.json alone
  # is only used by clients explicitly launched with --mcp-config.
  programs.claude-code.mcpServers.jscpd =
    (builtins.fromJSON (builtins.readFile ../../home/.claude/mcp.json)).mcpServers.jscpd
    // {
      command = "${localPackages.jscpd}/bin/jscpd";
    };

  home.file = lib.listToAttrs (
    map (linkInto ".claude-uniit" dotfilesClaude) fromDotfiles
    ++ map (linkInto ".claude-uniit" personalClaude) fromPersonal
  );
}
