{
  writeShellApplication,
  fetchurl,
  coreutils,
  gnugrep,
  rpcPackage,
}:

let
  # A 1.2 MiB upstream test fixture, fetched only when this test app is built.
  model = fetchurl {
    name = "stories260K.gguf";
    url = "https://huggingface.co/ggml-org/models-moved/resolve/499bc8821c6b12b4e53c5bffcb21ec206f212d81/tinyllamas/stories260K.gguf?download=true";
    hash = "sha256-Jwy6G9UQn0LQM1D2BAYCRWBGTbFzwOOH2R8EJtO9JW0=";
  };
in
writeShellApplication {
  name = "llama-cpp-rpc-smoke-test";
  runtimeInputs = [
    coreutils
    gnugrep
  ];
  text = ''
    export VK_DRIVER_FILES=/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json
    export GGML_RPC_NO_RDMA=1
    export GGML_RPC_DEBUG=2
    task_test_dir=$(mktemp -d "''${TMPDIR:-/tmp}/llama-cpp-rpc-smoke.XXXXXX")
    export LLAMA_CACHE="$task_test_dir/cache"
    task_server_pid=""
    cleanup() {
      task_test_status=$?
      if [[ -n "$task_server_pid" ]]; then
        kill "$task_server_pid" 2>/dev/null || true
        wait "$task_server_pid" 2>/dev/null || true
      fi
      if (( task_test_status == 0 )); then
        rm -rf "$task_test_dir"
      else
        echo "RPC test failed; logs retained in $task_test_dir" >&2
        cat "$task_test_dir"/*.log >&2 || true
      fi
    }
    trap cleanup EXIT

    task_test_port=$((40000 + $$ % 20000))
    task_endpoint="127.0.0.1:$task_test_port"
    ${rpcPackage}/bin/ggml-rpc-server \
      -H 127.0.0.1 -p "$task_test_port" -d Vulkan0 -c \
      > "$task_test_dir/server.log" 2>&1 &
    task_server_pid=$!

    task_ready=0
    for ((task_attempt = 0; task_attempt < 200; task_attempt++)); do
      if ! kill -0 "$task_server_pid" 2>/dev/null; then
        echo "RPC worker exited before becoming ready" >&2
        exit 1
      fi
      if (exec 3<>"/dev/tcp/127.0.0.1/$task_test_port") 2>/dev/null; then
        task_ready=1
        break
      fi
      sleep 0.1
    done
    if (( task_ready == 0 )); then
      echo "RPC worker did not become ready" >&2
      exit 1
    fi

    timeout 90 ${rpcPackage}/bin/llama-completion \
      -m ${model} --rpc "$task_endpoint" -dev RPC0 -ngl 99 \
      -c 128 -n 8 -t 2 --seed 1 --temp 0 \
      -p 'Once upon a time' --no-display-prompt --simple-io \
      > "$task_test_dir/client.log" 2>&1

    grep -q 'Starting RPC server v8.0.0' "$task_test_dir/server.log"
    grep -q 'Vulkan0:.*NVIDIA' "$task_test_dir/server.log"
    grep -q 'GRAPH_COMPUTE' "$task_test_dir/server.log"
    echo "PASS: RPC v8 executed inference graphs on the NVIDIA Vulkan worker over loopback."
    echo "The temporary listener and tensor cache have been removed."
  '';
}
