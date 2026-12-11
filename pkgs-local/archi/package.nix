{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  jdk,
  libsecret,
  glib,
  webkitgtk_4_1,
  wrapGAppsHook3,
  copyDesktopItems,
  makeDesktopItem,
  archiMcpPort ? null,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "Archi";
  version = "5.12.1";

  # Upstream publishes only the current release: archi.io deletes the previous
  # GitHub release and tag, and archimatetool.com serves only the current
  # version. A 404 here means a newer Archi is out. Bump to it, check the hash
  # against the GitHub asset's sha256 digest, and rebuild jArchi against it.
  src =
    {
      "x86_64-linux" = fetchurl {
        urls = [
          # Release tags do not follow the version (5.10, 5_12, 5_12_1).
          "https://github.com/archimatetool/archi.io/releases/download/5_12_1/Archi-Linux64-${finalAttrs.version}.tgz"
          "https://www.archimatetool.com/downloads/archi/${finalAttrs.version}/Archi-Linux64-${finalAttrs.version}.tgz"
        ];
        hash = "sha256-k2QmRLjqXUCPwps9uIeMwkVluO6S3f/LMHaNwMIq+xY=";
      };
    }
    .${stdenv.hostPlatform.system} or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  buildInputs = [
    libsecret
  ];

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    makeWrapper
    wrapGAppsHook3
  ];

  # JNA bundles a DragonFlyBSD x86_64 library that is not used on Linux.
  autoPatchelfIgnoreMissingDeps = [ "libc.so.8" ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin" "$out/libexec"
    for f in configuration features p2 plugins Archi.ini; do
      cp -r "$f" "$out/libexec"
    done

    install -D -m755 Archi "$out/libexec/Archi"
    makeWrapper "$out/libexec/Archi" "$out/bin/Archi" \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          glib
          webkitgtk_4_1
        ]
      } \
      --set WEBKIT_DISABLE_DMABUF_RENDERER 1 \
      ${lib.optionalString (archiMcpPort != null) "--set ARCHI_MCP_PORT ${toString archiMcpPort} \\"}
      --prefix PATH : ${jdk}/bin

    install -Dm444 icon.xpm "$out/share/icons/hicolor/256x256/apps/archi.xpm"

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "archi";
      desktopName = "Archi";
      exec = "Archi";
      type = "Application";
      comment = finalAttrs.meta.description;
      icon = "archi";
      categories = [ "Development" ];
    })
  ];

  meta = {
    description = "ArchiMate modelling toolkit";
    longDescription = ''
      Archi is an open source modelling toolkit to create ArchiMate
      models and sketches.
    '';
    homepage = "https://www.archimatetool.com/";
    sourceProvenance = [ lib.sourceTypes.binaryBytecode ];
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "Archi";
  };
})
