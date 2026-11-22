{ nixTools, ... }:

{
  plugins.lint = {
    enable = true;
    lintersByFt.nix = [
      "statix"
      "deadnix"
    ];
    linters = {
      statix.cmd = "${nixTools.statix}/bin/statix";
      deadnix = {
        cmd = "${nixTools.deadnix}/bin/deadnix";
        args = [ "--output-format=json" ] ++ nixTools.deadnixArgs;
      };
    };
    autoCmd = {
      event = [
        "BufReadPost"
        "BufWritePost"
      ];
      pattern = "*.nix";
    };
  };
}
