{
  config,
  lib,
  localPackages,
  ...
}:

let
  cfg = config.my.apps;
  comfyuiDirectory = "${config.home.homeDirectory}/AI/comfyui";
in
{
  options.my.apps = {
    archi.enable = lib.mkEnableOption "the local Archi application and its drop-ins";
    comfyui.enable = lib.mkEnableOption "the local CUDA-enabled ComfyUI application";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.archi.enable {
      home = {
        packages = [ localPackages.archi ];

        file.".archi/dropins" = {
          source = "${localPackages.archiDropins}/share/archi-dropins";
          recursive = true;
        };

        file."Documents/Archi/scripts/.keep".text = "";
      };
    })

    (lib.mkIf cfg.comfyui.enable {
      home.packages = [ localPackages.comfyui ];

      home.sessionVariables = {
        COMFYUI_DATA_DIR = comfyuiDirectory;
        COMFYUI_PATH = comfyuiDirectory;
        COMFYUI_URL = "http://127.0.0.1:8188";
      };

      xdg.desktopEntries.comfyui = {
        name = "ComfyUI";
        comment = "Local node-based generative media interface";
        exec = "${localPackages.comfyui}/bin/comfyui";
        categories = [ "Graphics" ];
        terminal = false;
      };
    })

  ];
}
