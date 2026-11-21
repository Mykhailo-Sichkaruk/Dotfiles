{
  config,
  lib,
  pkgs,
  localPackages,
  ...
}:

let
  cfg = config.my.services.jscpdTei;
  docker = "${config.virtualisation.docker.rootless.package}/bin/docker";
  image = "ghcr.io/huggingface/text-embeddings-inference@sha256:bee0bdb887096229add91b6fdfcf95258c12eb9180e90dc86f3b4b25b86fc613";
  containerName = "jscpd-tei";
  baseUrl = "http://${cfg.listenAddress}:${toString cfg.port}";
in
{
  options.my.services.jscpdTei = {
    enable = lib.mkEnableOption "GPU embeddings for jscpd using TEI";
    listenAddress = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Loopback address on which Docker publishes the embeddings service.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 8080;
      description = "Port shared by TEI, its health check, and all semantic clients.";
    };
    modelPackage = lib.mkOption {
      type = lib.types.package;
      default = localPackages.jscpdTeiModel;
      defaultText = lib.literalExpression "localPackages.jscpdTeiModel";
      description = "Self-contained model directory with a modelId passthru attribute.";
    };
    client = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      readOnly = true;
      default = {
        url = "${baseUrl}/v1";
        model = cfg.modelPackage.modelId;
      };
      description = "Connection settings consumed by Neovim and the assistant MCP servers.";
    };
  };

  config = lib.mkIf cfg.enable {
    hardware.nvidia-container-toolkit.enable = true;

    assertions = [
      {
        assertion = lib.hasPrefix "127." cfg.listenAddress;
        message = "jscpd TEI must be published on an IPv4 loopback address.";
      }
      {
        assertion = config.virtualisation.docker.rootless.enable;
        message = "jscpd TEI requires rootless Docker so its image is stored on the user's home filesystem.";
      }
    ];

    # Connect to ms's existing daemon: the system OCI module would enable a
    # separate rootful Docker daemon and put its images back on the root disk.
    systemd.user.services.jscpd-tei = {
      description = "jscpd GPU embeddings (rootless Docker)";
      wantedBy = [ "default.target" ];
      requires = [ "docker.service" ];
      after = [ "docker.service" ];
      partOf = [ "docker.service" ];
      unitConfig = {
        ConditionUser = "ms";
        StartLimitIntervalSec = "30min";
        StartLimitBurst = 5;
      };
      environment.DOCKER_HOST = "unix://%t/docker.sock";
      serviceConfig = {
        Restart = "always";
        RestartSec = "10s";
        TimeoutStartSec = "15min";
        TimeoutStopSec = "30s";
        ExecStop = "-${docker} stop --time=20 ${containerName}";
      };
      preStart = ''
        # The system CDI generator can finish after the user manager starts.
        for attempt in $(${pkgs.coreutils}/bin/seq 1 120); do
          test -s /run/cdi/nvidia-container-toolkit.json && break
          sleep 1
        done
        test -s /run/cdi/nvidia-container-toolkit.json
        # Rootless dockerd sees /run as copied when it started, so a spec the
        # generator writes later is invisible to it; ~/.config/cdi is read live.
        # A symlink would not do: its /run target is missing in that namespace.
        cdi="$HOME/.config/cdi"
        mkdir -p "$cdi"
        cp /run/cdi/nvidia-container-toolkit.json "$cdi/nvidia-container-toolkit.json.tmp"
        mv "$cdi/nvidia-container-toolkit.json.tmp" "$cdi/nvidia-container-toolkit.json"
        ${docker} image inspect ${lib.escapeShellArg image} > /dev/null 2>&1 || \
          ${docker} pull ${lib.escapeShellArg image}
        ${docker} rm --force ${containerName} > /dev/null 2>&1 || true
      '';
      script = ''
        exec ${docker} run --rm \
          --name ${containerName} \
          --device nvidia.com/gpu=all \
          --publish ${cfg.listenAddress}:${toString cfg.port}:${toString cfg.port} \
          --volume ${cfg.modelPackage}:/model:ro \
          --env HF_HUB_OFFLINE=1 \
          --env TRANSFORMERS_OFFLINE=1 \
          --env NVIDIA_VISIBLE_DEVICES=void \
          --env OMP_NUM_THREADS=2 \
          --env RAYON_NUM_THREADS=2 \
          --cpus=2 \
          --log-driver local --log-opt max-size=10m --log-opt max-file=3 \
          ${lib.escapeShellArg image} \
          --model-id /model \
          --served-model-name ${lib.escapeShellArg cfg.modelPackage.modelId} \
          --hostname 0.0.0.0 --port ${toString cfg.port} \
          --pooling cls --dtype float16 --auto-truncate true \
          --max-batch-tokens 2048 --max-batch-requests 8 \
          --max-client-batch-size 32 --max-concurrent-requests 128 \
          --tokenization-workers 2
      '';
      postStop = ''
        ${docker} rm --force ${containerName} > /dev/null 2>&1 || true
      '';
      # Wait for model loading and a successful inference health check.
      postStart = ''
        for attempt in $(${pkgs.coreutils}/bin/seq 1 120); do
          if ${lib.getExe pkgs.curl} --fail --silent --max-time 5 ${lib.escapeShellArg "${baseUrl}/health"} > /dev/null; then
            exit 0
          fi
          sleep 1
        done
        echo ${lib.escapeShellArg "TEI did not become healthy on ${baseUrl}"} >&2
        exit 1
      '';
    };
  };
}
