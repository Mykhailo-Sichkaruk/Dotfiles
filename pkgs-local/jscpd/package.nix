{
  lib,
  jscpdPackage,
  callPackage,
  coreutils,
  makeWrapper,
}:

let
  semanticModel = callPackage ./model.nix { };
  # Upstream's Cargo filter omits these include_str! inputs from the source.
  src = lib.cleanSourceWith {
    src = jscpdPackage.src.origSrc;
    name = "source";
    filter =
      path: type:
      jscpdPackage.src.filter path type
      || lib.elem (toString path) (
        map (relative: (toString jscpdPackage.src.origSrc) + "/${relative}") [
          "crates/basta/frameworks.yaml"
          "crates/cpd/README.md"
          "crates/cpd/src/compare/page.html"
          "crates/cpd-semantic/src/embed/testdata/coderankembed-config.json"
        ]
      );
  };
  # Dependencies call paste::paste!, so this local forwarding crate must retain
  # its implementation when Crane replaces workspace code with dummy sources.
  pasteShim = builtins.path {
    path = "${jscpdPackage.src}/patches/paste/src/lib.rs";
    name = "jscpd-paste-shim.rs";
  };
  cargoArtifacts = jscpdPackage.cargoArtifacts.overrideAttrs (oldDeps: {
    postPatch = (oldDeps.postPatch or "") + ''
      cp ${pasteShim} patches/paste/src/lib.rs
    '';
  });
in
# Keep upstream's Crane build, vendored dependencies and Fenix toolchain intact.
jscpdPackage.overrideAttrs (oldAttrs: {
  inherit src cargoArtifacts;
  nativeBuildInputs = (oldAttrs.nativeBuildInputs or [ ]) ++ [ makeWrapper ];

  postInstall = (oldAttrs.postInstall or "") + ''
    wrapProgram "$out/bin/jscpd" --run ${lib.escapeShellArg ''
      jscpd_cache_dir="''${JSCPD_CACHE_DIR:-''${XDG_CACHE_HOME:-$HOME/.cache}/jscpd}"
      jscpd_model_dir="$jscpd_cache_dir/${semanticModel.cacheRelativePath}"
      ${coreutils}/bin/mkdir -p "$jscpd_cache_dir/models/nomic-ai--CodeRankEmbed"
      if [ -L "$jscpd_model_dir" ]; then
        if [ "$(${coreutils}/bin/readlink "$jscpd_model_dir")" != "${semanticModel}" ]; then
          ${coreutils}/bin/ln -sfnT "${semanticModel}" "$jscpd_model_dir"
        fi
      elif [ ! -e "$jscpd_model_dir" ]; then
        ${coreutils}/bin/ln -sT "${semanticModel}" "$jscpd_model_dir" || [ -e "$jscpd_model_dir" ]
      fi
      export JSCPD_CACHE_DIR="$jscpd_cache_dir"
    ''}
    # Cargo also installs the cpd alias; use the same model-aware launcher.
    rm "$out/bin/cpd"
    ln -s jscpd "$out/bin/cpd"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export JSCPD_CACHE_DIR="$TMPDIR/jscpd-install-check-cache"
    export HF_ENDPOINT="http://127.0.0.1:9"
    "$out/bin/jscpd" --version | grep -Fx "jscpd ${oldAttrs.version}"
    "$out/bin/jscpd" --semantic-download
    "$out/bin/jscpd" --semantic-models | grep -E '^CodeRankEmbed .*downloaded$'
    runHook postInstallCheck
  '';

  passthru = (oldAttrs.passthru or { }) // {
    inherit semanticModel;
  };

  meta = (oldAttrs.meta or { }) // {
    description = "Copy/paste detector with built-in LSP, MCP and a bundled semantic model";
    changelog = "https://github.com/kucherenko/jscpd/releases/tag/v${oldAttrs.version}";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
})
