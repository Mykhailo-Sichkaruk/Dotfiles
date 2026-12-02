{
  stdenvNoCC,
  fetchFromGitHub,
  makeWrapper,
  lib,
  gh,
  coreutils,
  gawk,
  gnugrep,
  dunst,
  xdg-utils,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "gh-notify-desktop";
  version = "0.4.0";

  src = fetchFromGitHub {
    owner = "benelan";
    repo = "gh-notify-desktop";
    tag = "v${finalAttrs.version}";
    hash = "sha256-gPJg4aaVGcAno7SK0BkZsjtC8B0acKkPTsFY0gom1Hg=";
  };

  patches = [ ./notifications.patch ];
  nativeBuildInputs = [ makeWrapper ];
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 gh-notify-desktop "$out/bin/gh-notify-desktop"
    install -Dm644 -t "$out/bin/img" img/*.svg
    patchShebangs "$out/bin/gh-notify-desktop"
    wrapProgram "$out/bin/gh-notify-desktop" --prefix PATH : "${
      lib.makeBinPath [
        gh
        coreutils
        gawk
        gnugrep
        dunst
        xdg-utils
      ]
    }"
    runHook postInstall
  '';

  meta = {
    description = "GitHub desktop notifications via the GitHub CLI";
    homepage = "https://github.com/benelan/gh-notify-desktop";
    license = lib.licenses.mit;
    mainProgram = "gh-notify-desktop";
    platforms = lib.platforms.linux;
  };
})
