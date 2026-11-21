{
  lib,
  fetchurl,
  runCommand,
}:

let
  # Match cpd-semantic/src/embed/models.rs in the pinned jscpd release.
  modelId = "nomic-ai/CodeRankEmbed";
  revision = "3c4b60807d71f79b43f3c4363786d9493691f8b1";
  files = [
    {
      name = "config.json";
      sha256 = "5ff856a41d0f53ef2d74520627d464bd75c2efd8f26f381bd528654895c29b6c";
    }
    {
      name = "tokenizer.json";
      sha256 = "91f1def9b9391fdabe028cd3f3fcc4efd34e5d1f08c3bf2de513ebb5911a1854";
    }
    {
      name = "model.safetensors";
      sha256 = "827529bcd58aef0d9082e66eeff7e7d53a02f62bd005f841a26b3d3e2fb17ebe";
    }
  ];
  fetchModelFile =
    file:
    fetchurl {
      name = "coderankembed-${file.name}";
      url = "https://huggingface.co/${modelId}/resolve/${revision}/${file.name}";
      inherit (file) sha256;
    };
  stamp =
    "${modelId} ${revision}\n" + lib.concatMapStrings (file: "${file.sha256}  ${file.name}\n") files;
in
runCommand "jscpd-coderankembed-${builtins.substring 0 7 revision}"
  {
    passthru = {
      inherit modelId revision;
      cacheRelativePath = "models/${lib.replaceStrings [ "/" ] [ "--" ] modelId}/${revision}";
    };
    meta = {
      description = "Pinned CodeRankEmbed model for jscpd's local semantic analysis";
      homepage = "https://huggingface.co/${modelId}";
      license = lib.licenses.mit;
    };
  }
  ''
    mkdir -p "$out"
    ${lib.concatMapStringsSep "\n" (file: ''ln -s ${fetchModelFile file} "$out/${file.name}"'') files}
    # Nix verified each file's SHA-256; this is jscpd's matching verification stamp.
    printf '%s' ${lib.escapeShellArg stamp} > "$out/.verified"
  ''
