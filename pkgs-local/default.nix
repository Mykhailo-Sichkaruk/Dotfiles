{
  comfyui-nix,
  jscpd-src,
  nixvim,
  nvim-mcp,
  pkgs,
  pkgs-unstable,
  system,
  archiMcpPort,
  jscpdClient,
}:

rec {
  jscpd = pkgs.callPackage ./jscpd/package.nix {
    jscpdPackage = jscpd-src.packages.${system}.default;
  };

  jscpdTeiModel = pkgs.callPackage ./jscpd/tei-model.nix {
    inherit (jscpd) semanticModel;
  };

  comfyui = pkgs.callPackage ./comfyui/package.nix {
    comfyuiPackage = pkgs.callPackage ./comfyui/upstream.nix {
      inherit comfyui-nix system;
    };
  };

  archi = pkgs.callPackage ./archi/package.nix {
    inherit archiMcpPort;
  };

  archiMcpPlugin = pkgs.callPackage ./archi-mcp-plugin/package.nix { };

  jarchi = pkgs.callPackage ./jarchi/package.nix {
    inherit archi;
  };

  archiDropins = pkgs.symlinkJoin {
    name = "archi-dropins";
    paths = [
      jarchi
      archiMcpPlugin
    ];
  };

  nvim = import ./nvim/package.nix {
    inherit
      jscpd
      jscpdClient
      nixvim
      nvim-mcp
      pkgs
      pkgs-unstable
      system
      ;
  };

  mkPearDesktop = pkgs.callPackage ./pear-desktop/package.nix { };

  dbeaver = pkgs.callPackage ./dbeaver/package.nix { };
  ghNotifyDesktop = pkgs.callPackage ./gh-notify-desktop/package.nix { };
  vimiv = pkgs.callPackage ./vimiv/package.nix { };

  playwrightBrowsers1217 = pkgs.callPackage ./playwright-browsers-1217/package.nix { };

  ripgrepZnver3 = pkgs.callPackage ./ripgrep-znver3/package.nix { };
}
