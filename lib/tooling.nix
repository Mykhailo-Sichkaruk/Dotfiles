{
  inputs,
  pkgs,
  system,
  nix,
}:

let
  nixTools = import ./nix-tools.nix { inherit pkgs; };
  hooks = inputs.git-hooks.lib.${system}.run {
    src = ../.;
    default_stages = [ "pre-commit" ];
    tools = {
      inherit (nixTools) deadnix nixfmt statix;
    };
    hooks = {
      gitleaks.enable = true;
      nixfmt = {
        enable = true;
        args = [ "--check" ];
      };
      statix = {
        enable = true;
        entry = "${pkgs.python3}/bin/python3 ${../scripts/workflow.py} statix";
        pass_filenames = true;
      };
      deadnix = {
        enable = true;
        args = nixTools.deadnixArgs;
      };
      shellcheck = {
        enable = true;
        # This existing .sh file is Python (see its shebang).
        excludes = [ "^home/\\.claude/statusline-command\\.sh$" ];
      };
      check-json.enable = true;
      check-toml.enable = true;
      check-merge-conflicts.enable = true;
      nix-syntax = {
        enable = true;
        name = "Nix syntax and parser lints";
        entry = "${pkgs.python3}/bin/python3 ${../scripts/workflow.py} syntax";
        files = "\\.(nix|py)$";
      };
    };
  };
  tools = pkgs.symlinkJoin {
    name = "dotfiles-repo-tools";
    paths = [
      nix
      pkgs.git
      pkgs.python3
      hooks.config.package
    ]
    ++ hooks.enabledPackages;
    postBuild = ''
      mkdir -p "$out/share/dotfiles"
      ln -s ${hooks.config.configFile} "$out/share/dotfiles/hooks.yaml"
      ln -s ${../scripts/workflow.py} "$out/share/dotfiles/workflow.py"
    '';
  };
in
{
  inherit tools;
}
