{
  config,
  inputs,
  pkgs,
  ...
}:

let
  system = pkgs.stdenv.hostPlatform.system;
  importNixpkgs =
    input:
    import input {
      inherit system;
      config.allowUnfree = true;
    };
  pkgs-unstable = importNixpkgs inputs.nixpkgs-unstable;
  pkgs-master = importNixpkgs inputs.nixpkgs-master;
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
  _module.args = { inherit localPackages pkgs-master pkgs-unstable; };
}
