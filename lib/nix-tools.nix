{ pkgs }:

{
  inherit (pkgs)
    deadnix
    nixd
    nixfmt
    statix
    ;

  # Preserve public module/function arguments in both Git and editor checks.
  deadnixArgs = [
    "--no-lambda-arg"
    "--no-lambda-pattern-names"
  ];
}
