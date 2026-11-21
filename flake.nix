{
  description = "A flake that manages the NixOS and Home Manager configuration";

  inputs = {
    comfyui-nix.url = "github:utensils/comfyui-nix";
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nur.url = "github:nix-community/NUR";
    nixvim.url = "github:nix-community/nixvim/nixos-26.05";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    jscpd-src = {
      url = "github:kucherenko/jscpd/v5.4.1";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    nixgl.url = "github:nix-community/nixGL";
    nix-index-database.url = "github:nix-community/nix-index-database";
    nix-index-database.inputs.nixpkgs.follows = "nixpkgs";
    nvim-mcp = {
      url = "github:linw1995/nvim-mcp";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
  };

  nixConfig = {
    extra-substituters = [
      "https://comfyui.cachix.org"
      "https://nix-community.cachix.org"
    ];
    extra-trusted-public-keys = [
      "comfyui.cachix.org-1:33mf9VzoIjzVbp0zwj+fT51HG0y31ZTK3nzYZAX0rec="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
    ];
  };

  outputs =
    {
      comfyui-nix,
      home-manager,
      jscpd-src,
      nix-index-database,
      nixgl,
      nixpkgs,
      nixpkgs-unstable,
      nixvim,
      nvim-mcp,
      nur,
      ...
    }:
    let
      system = "x86_64-linux";

      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
        overlays = [
          nixgl.overlay
          nur.overlays.default
        ];
      };

      pkgs-unstable = import nixpkgs-unstable {
        inherit system;
        config.allowUnfree = true;
      };


      localPackages = import ./pkgs-local {
        inherit
          comfyui-nix
          jscpd-src
          nixvim
          nvim-mcp
          pkgs
          pkgs-unstable
          system
          ;
      };

      homeSpecialArgs = {
        inherit pkgs-unstable localPackages;
        playwrightBrowsers = null;
      };

      laptopHomeSpecialArgs = homeSpecialArgs;
    in
    {
      checks.${system}.jscpd = jscpd-src.checks.${system}.jscpd-tests.overrideAttrs {
        src = localPackages.jscpd.src;
        cargoArtifacts = localPackages.jscpd.cargoArtifacts;
      };

      packages.${system} = {
        codex = localPackages.codex;
        comfyui = localPackages.comfyui;
        jscpd = localPackages.jscpd;
        jscpd-model = localPackages.jscpd.semanticModel;
        jscpd-tei-model = localPackages.jscpdTeiModel;
        ripgrepZnver3 = localPackages.ripgrepZnver3;
      };

      homeConfigurations.portable = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        extraSpecialArgs = homeSpecialArgs;
        modules = [
          ./home-portable.nix
          {
            home.username = "ms";
            home.homeDirectory = "/home/ms";
          }
        ];
      };

      nixosConfigurations.MS_NixLaptop = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit localPackages; };
        modules = [
          {
            nixpkgs.overlays = [
              nixgl.overlay
              nur.overlays.default
            ];
            nixpkgs.config.allowUnfree = true;
          }
          nix-index-database.nixosModules.default
          ./nixos.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.extraSpecialArgs = laptopHomeSpecialArgs;
            home-manager.users.ms = import ./home-manager.nix;
          }
        ];
      };
    };
}
