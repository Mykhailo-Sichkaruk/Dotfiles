{
  config,
  lib,
  pkgs,
  ...
}:

{
  services = {
    displayManager = {
      defaultSession = "none+i3";
      logToFile = true;
      enable = true;
      autoLogin.user = "ms";
      autoLogin.enable = true;
    };
    blueman.enable = true;
    logind.settings.Login = {
      HandlePowerKey = "hibernate";
      HandlePowerKeyLongPress = "poweroff";
      HandleHibernateKey = "hibernate";
      HandleLidSwitch = "hibernate";
      HandleLidSwitchDocked = "hibernate";
      HandleLidSwitchExternalPower = "hibernate";
      PowerKeyIgnoreInhibited = "yes";
      SuspendKeyIgnoreInhibited = "yes";
      HibernateKeyIgnoreInhibited = "yes";
      LidSwitchIgnoreInhibited = "yes";
      RebootKeyIgnoreInhibited = "yes";
    };
    xserver = {
      videoDrivers = lib.mkForce [
        "nvidia"
      ];
      dpi = config.my.desktop.dpi;
      xkb.layout = "us,ua";
      xkb.options = "caps:escape,grp:alt_shift_toggle,compose:rctrl";
      autoRepeatInterval = 50;
      autoRepeatDelay = 250;
      enable = true;
      desktopManager.xterm.enable = false;
      windowManager.i3.enable = true;
      displayManager.sessionCommands = ''
        ${pkgs.autorandr}/bin/autorandr --change --match-edid || true
        xset r rate 250 50
        xset b off
      '';
      displayManager.lightdm = {
        enable = true;
        greeters.mini = {
          enable = true;
          user = "ms";
        };
      };
    };
    pipewire = {
      enable = true;
      pulse.enable = true;
    };
    libinput = {
      enable = true;
      touchpad = {
        tapping = true;
        tappingButtonMap = "lrm";
        additionalOptions = ''
          Option "ClickMethod" "buttonareas"
        '';
      };
    };
  };
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common.default = "gtk";
  };

}
