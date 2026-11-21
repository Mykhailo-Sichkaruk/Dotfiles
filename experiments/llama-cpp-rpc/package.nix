{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  shaderc,
  spirv-headers,
  vulkan-headers,
  vulkan-loader,
  openssl,
}:

stdenv.mkDerivation {
  pname = "llama-cpp-rpc-vulkan";
  version = "b11787";

  src = fetchFromGitHub {
    owner = "ggml-org";
    repo = "llama.cpp";
    rev = "96caa80059fc9b8ee99c4da285211eae6c8efc66";
    hash = "sha256-IFlatF6BEe7xMaud4Smi+qj6QXrnYyk5AId6YIfqstA=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    shaderc
    spirv-headers
  ];
  buildInputs = [
    vulkan-headers
    vulkan-loader
    openssl
  ];

  cmakeFlags = [
    (lib.cmakeBool "GGML_NATIVE" false)
    (lib.cmakeBool "GGML_RPC" true)
    (lib.cmakeBool "GGML_VULKAN" true)
    (lib.cmakeBool "GGML_CUDA" false)
    (lib.cmakeBool "GGML_HIP" false)
    (lib.cmakeBool "BUILD_SHARED_LIBS" true)
    (lib.cmakeBool "LLAMA_BUILD_TESTS" false)
    (lib.cmakeBool "LLAMA_BUILD_EXAMPLES" false)
    (lib.cmakeBool "LLAMA_BUILD_TOOLS" true)
    # b11787 builds llama-cli as part of the server tools.
    (lib.cmakeBool "LLAMA_BUILD_SERVER" true)
    (lib.cmakeBool "LLAMA_BUILD_APP" false)
    (lib.cmakeBool "LLAMA_BUILD_UI" false)
    (lib.cmakeBool "LLAMA_USE_PREBUILT_UI" false)
    (lib.cmakeBool "LLAMA_OPENSSL" true)
    (lib.cmakeFeature "LLAMA_BUILD_NUMBER" "11787")
    (lib.cmakeFeature "LLAMA_BUILD_COMMIT" "96caa800")
  ];
  enableParallelBuilding = true;

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/ggml-rpc-server" --help > rpc-help.log 2>&1
    grep -q -- '--device' rpc-help.log
    grep -q -- '--cache' rpc-help.log
    "$out/bin/llama-cli" --version > version.log 2>&1
    grep -q '11787' version.log
    runHook postInstallCheck
  '';

  passthru = {
    upstreamRevision = "96caa80059fc9b8ee99c4da285211eae6c8efc66";
    rpcProtocolVersion = "8.0.0";
  };

  meta = {
    description = "llama.cpp b11787 with RPC v8 and Vulkan GPU support";
    homepage = "https://github.com/ggml-org/llama.cpp";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "ggml-rpc-server";
  };
}
