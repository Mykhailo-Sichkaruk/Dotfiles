{ dbeaver-bin }:

dbeaver-bin.overrideAttrs (oldAttrs: {
  postInstall = (oldAttrs.postInstall or "") + ''
    dbeaverIni="$out/opt/dbeaver/dbeaver.ini"
    grep -qx -- '-vmargs' "$dbeaverIni"
    sed -i '/^-vmargs$/a-Dswing.defaultlaf=javax.swing.plaf.metal.MetalLookAndFeel' "$dbeaverIni"
    grep -qx -- '-Dswing.defaultlaf=javax.swing.plaf.metal.MetalLookAndFeel' "$dbeaverIni"
  '';
})
