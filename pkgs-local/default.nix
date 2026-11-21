{
  comfyui-nix,
  jscpd-src,
  nixvim,
  nvim-mcp,
  pkgs,
  pkgs-unstable,
  system,
}:

let
  archiMcpPort = 8766;
in
rec {
  codex = pkgs-unstable.callPackage ./codex/package.nix { };

  jscpd = pkgs.callPackage ./jscpd/package.nix {
    jscpdPackage = jscpd-src.packages.${system}.default;
  };

  jscpdTeiModel = pkgs.callPackage ./jscpd/tei-model.nix {
    semanticModel = jscpd.semanticModel;
  };

  comfyui = pkgs.callPackage ./comfyui/package.nix {
    comfyuiPackage = comfyui-nix.packages.${system}.cuda;
  };

  archi = pkgs.callPackage ./archi/package.nix {
    inherit archiMcpPort;
  };

  archiMcpPlugin = pkgs.callPackage ./archi-mcp-plugin/package.nix {
    port = archiMcpPort;
  };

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
      nixvim
      nvim-mcp
      pkgs
      pkgs-unstable
      system
      ;
  };

  mkPearDesktop = pkgs.callPackage ./pear-desktop/package.nix { };

  playwrightBrowsers1217 = pkgs.callPackage ./playwright-browsers-1217/package.nix { };

  ripgrepZnver3 = pkgs.callPackage ./ripgrep-znver3/package.nix { };


}
