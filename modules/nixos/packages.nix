{
  config,
  inputs,
  pkgs,
  ...
}:

let
  system = pkgs.stdenv.hostPlatform.system;
  pkgs-unstable = import inputs.nixpkgs-unstable {
    inherit system;
    config.allowUnfree = true;
  };
  localPackages = import ../../pkgs-local {
    inherit pkgs pkgs-unstable system;
    inherit (inputs)
      comfyui-nix
      jscpd-src
      nixvim
      nvim-mcp
      ;
    archiMcpPort = config.my.apps.archiMcp.port;
    jscpdClient = config.my.services.jscpdTei.client;
  };
in
{
  nixpkgs.config.allowUnfree = true;
  nixpkgs.overlays = [ inputs.nur.overlays.default ];
  _module.args = { inherit localPackages pkgs-unstable; };
}
