{
  lib,
  comfyui-nix,
  system,
}:

let
  source = toString comfyui-nix;
  vendoredPath = "${source}/nix/vendored-packages.nix";

  # Reuse upstream's package construction and pins. Its comfy-kitchen Darwin
  # patch uses a deprecated platform alias, even on Linux. Override that empty
  # Linux phase before evaluation, without changing other dependency settings.
  importUpstream =
    path:
    if toString path == vendoredPath then
      args:
      let
        vendored = builtins.import path args;
      in
      vendored
      // {
        comfyKitchen =
          assert lib.assertMsg (
            args.pkgs.stdenv.hostPlatform.isLinux
            && vendored.comfyKitchen.version == "0.2.40"
            && lib.hasInfix "pkgs.stdenv.isDarwin" (builtins.readFile path)
          ) "Review or remove ComfyUI's comfy-kitchen platform workaround.";
          vendored.comfyKitchen.overrideAttrs { postInstall = ""; };
      }
    else if lib.hasPrefix "${source}/" (toString path) then
      builtins.scopedImport { import = importUpstream; } path
    else
      builtins.import path;
  outputs = (importUpstream "${source}/flake.nix").outputs (
    comfyui-nix.inputs // { self = comfyui-nix // outputs; }
  );
in
outputs.packages.${system}.cuda
