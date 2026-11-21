{
  lib,
  runCommand,
  semanticModel,
}:

# A self-contained directory is needed for a read-only container bind mount:
# symlinks to other Nix store paths would be broken inside the container.
runCommand "jscpd-tei-coderankembed-${builtins.substring 0 7 semanticModel.revision}"
  {
    passthru = {
      inherit (semanticModel) modelId revision;
    };
    meta = {
      description = "Pinned CodeRankEmbed weights and tokenizer for TEI";
      homepage = "https://huggingface.co/${semanticModel.modelId}";
      license = lib.licenses.mit;
    };
  }
  ''
    mkdir -p "$out"
    cp --reflink=auto -L ${semanticModel}/{config.json,tokenizer.json,model.safetensors} "$out/"
    # Match jscpd 5.4.1's local provider: at most 1024 tokens, including CLS/SEP.
    echo '{"max_seq_length":1024}' > "$out/sentence_bert_config.json"
  ''
