{
  description = "A flake that manages the NixOS and Home Manager configuration";

  inputs = {
    comfyui-nix.url = "github:utensils/comfyui-nix";
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixpkgs-master.url = "github:nixos/nixpkgs/master";
    nur.url = "github:nix-community/NUR";
    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    jscpd-src = {
      url = "github:kucherenko/jscpd/v5.4.3";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.fenix.follows = "fenix";
    };
    nix-index-database.url = "github:nix-community/nix-index-database";
    nix-index-database.inputs.nixpkgs.follows = "nixpkgs";
    nvim-mcp = {
      url = "github:linw1995/nvim-mcp";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.fenix.follows = "fenix";
    };
  };

  outputs = inputs: import ./lib/outputs.nix { inherit inputs; };
}
