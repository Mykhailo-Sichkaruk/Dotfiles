{ pkgs, ... }:

let
  profile = pkgs.writeText "headphones-only-profile.conf" (
    builtins.readFile ./headphones-only-profile.conf
  );
in
{
  services.pipewire.wireplumber.extraConfig."51-headphones-only" = {
    "monitor.alsa.rules" = [
      {
        matches = [ { "device.name" = "alsa_card.pci-0000_05_00.6"; } ];
        actions.update-props = {
          "api.alsa.use-acp" = true;
          "api.alsa.use-ucm" = false;
          "api.acp.disable-pro-audio" = true;
          "device.profile-set" = "${profile}";
        };
      }
    ];
  };
}
