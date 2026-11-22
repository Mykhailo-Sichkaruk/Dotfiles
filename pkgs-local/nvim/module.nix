{
  imports = [
    ./modules/core.nix
    ./modules/keymaps.nix
    ./modules/autocmds.nix
    ./modules/lsp.nix
    ./modules/linting.nix
    ./modules/treesitter.nix
    ./modules/formatting.nix
    ./modules/plugins.nix
    ./modules/plugin-lua.nix
    ./themes/default.nix
  ];
}
