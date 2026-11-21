{ config, lib, ... }:

{
  options.my = {
    dotfiles.directory = lib.mkOption {
      type = lib.types.str;
      default = "${config.users.users.ms.home}/newDot/Dotfiles";
      description = "Checkout used by the system rebuild helpers.";
    };
    desktop.dpi = lib.mkOption {
      type = lib.types.ints.positive;
      default = 112;
      description = "DPI shared by Xorg and the user's Xresources.";
    };
    apps.archiMcp = {
      port = lib.mkOption {
        type = lib.types.port;
        default = 8766;
        description = "Archi MCP port shared by the launcher and its clients.";
      };
      url = lib.mkOption {
        type = lib.types.str;
        readOnly = true;
        default = "http://127.0.0.1:${toString config.my.apps.archiMcp.port}/mcp";
        description = "Archi MCP client endpoint.";
      };
    };
  };
}
