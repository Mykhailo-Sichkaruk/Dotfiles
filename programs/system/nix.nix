{ inputs, pkgs-unstable, ... }:

{
  system.configurationRevision = inputs.self.rev or inputs.self.dirtyRev or null;
  nix = {
    package = pkgs-unstable.nixVersions.nix_2_36;
    optimise.automatic = true;
    daemonCPUSchedPolicy = "batch";
    daemonIOSchedClass = "idle";
    daemonIOSchedPriority = 7;
    settings = {
      extra-substituters = [
        "https://comfyui.cachix.org"
        "https://nix-community.cachix.org"
      ];
      extra-trusted-public-keys = [
        "comfyui.cachix.org-1:33mf9VzoIjzVbp0zwj+fT51HG0y31ZTK3nzYZAX0rec="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
      lint-url-literals = "warn";
      lint-short-path-literals = "warn";
      auto-optimise-store = true;
      build-dir = "/home/nix-build";
      download-buffer-size = 1024 * 1024;
      preallocate-contents = true;
      min-free = 3 * 1024 * 1024 * 1024;
      max-free = 4 * 1024 * 1024 * 1024;
      max-jobs = 3;
      cores = 6;
      max-substitution-jobs = 3;
      trusted-users = [ "ms" ];
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    };
  };

  programs.nix-index-database.comma.enable = true;
}
