{ inputs }:

let
  system = pkgs.stdenv.hostPlatform.system;
  laptop = inputs.nixpkgs.lib.nixosSystem {
    specialArgs = { inherit inputs; };
    modules = [ ../nixos.nix ];
  };
  inherit (laptop) pkgs;
  inherit (laptop._module.args) localPackages pkgs-master pkgs-unstable;
  tooling = import ./tooling.nix {
    inherit inputs pkgs system;
    nix = laptop.config.nix.package;
  };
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
    inherit (pkgs-master) codex;
    inherit (localPackages)
      comfyui
      dbeaver
      jscpd
      nvim
      ripgrepZnver3
      vimiv
      ;
    jscpd-model = localPackages.jscpd.semanticModel;
    jscpd-tei-model = localPackages.jscpdTeiModel;
    archi-mcp-plugin = localPackages.archiMcpPlugin;
    nix = laptop.config.nix.package;
    repo-tools = tooling.tools;
  };

  # Validation is performed by ./check; unit/integration tests are deferred.
  devShells.${system}.default = pkgs.mkShellNoCC {
    packages = [ tooling.tools ];
    shellHook = ''
      ${tooling.tools}/bin/python3 ${../scripts/workflow.py} install --tools ${tooling.tools}
    '';
  };

  lib.validation =
    assert pkgs.lib.assertMsg (laptop.config.warnings == [ ]) (
      pkgs.lib.concatStringsSep "\n" laptop.config.warnings
    );
    assert pkgs.lib.assertMsg (portable.config.warnings == [ ]) (
      pkgs.lib.concatStringsSep "\n" portable.config.warnings
    );
    {
      system = laptop.config.system.build.toplevel.drvPath;
      portable = portable.activationPackage.drvPath;
    };

  formatter.${system} = pkgs.nixfmt-tree;
}
