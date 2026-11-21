{ inputs }:

let
  system = pkgs.stdenv.hostPlatform.system;
  laptop = inputs.nixpkgs.lib.nixosSystem {
    specialArgs = { inherit inputs; };
    modules = [ ../nixos.nix ];
  };
  inherit (laptop) pkgs;
  inherit (laptop._module.args) localPackages pkgs-unstable;
  portable = inputs.home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    extraSpecialArgs = { inherit localPackages pkgs-unstable; };
    modules = [
      ../home-portable.nix
      {
        home.username = laptop.config.users.users.ms.name;
        home.homeDirectory = laptop.config.users.users.ms.home;
      }
    ];
  };
in
{
  nixosConfigurations.MS_NixLaptop = laptop;
  homeConfigurations.portable = portable;

  packages.${system} = {
    inherit (localPackages)
      codex
      comfyui
      jscpd
      nvim
      ;
    jscpd-model = localPackages.jscpd.semanticModel;
    jscpd-tei-model = localPackages.jscpdTeiModel;
    archi-mcp-plugin = localPackages.archiMcpPlugin;
    dbeaver = localPackages.dbeaver;
    vimiv = localPackages.vimiv;
    ripgrepZnver3 = localPackages.ripgrepZnver3;
    nix = laptop.config.nix.package;
  };

  checks.${system} = import ../checks {
    inherit
      inputs
      laptop
      pkgs
      portable
      system
      ;
  };

  formatter.${system} = pkgs.nixfmt-tree;
}
