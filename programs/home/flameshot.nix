{ config, ... }:

{
  services.flameshot = {
    enable = true;
    settings.General = {
      contrastOpacity = 188;
      drawColor = "#ff0000";
      drawThickness = 6;
      saveLastRegion = true;
      savePath = "${config.home.homeDirectory}/recording";
    };
  };

  xdg.configFile."flameshot/flameshot.ini".force = true;
}
