{ vimiv-qt, qt5 }:

vimiv-qt.overrideAttrs (oldAttrs: {
  # Provide Qt's WebP (and other extended image-format) plugins to Vimiv's wrapper.
  buildInputs = (oldAttrs.buildInputs or [ ]) ++ [ qt5.qtimageformats ];

  # Backport https://github.com/karlch/vimiv-qt/commit/b0507ff9688b621c916ae3886ba5d5974530f5d5
  postPatch = (oldAttrs.postPatch or "") + ''
    substituteInPlace vimiv/utils/imageheader.py \
      --replace-fail \
        'return h[:2] == b"\x3C\x3F" and (h[2:5] in [b"\x78\x6D\x6C", b"\x73\x76\x67"])' \
        'return h[:4] == b"\x3C\x73\x76\x67" or (h[:2] == b"\x3C\x3F" and h[2:5] in [b"\x78\x6D\x6C", b"\x73\x76\x67"])'
  '';
})
