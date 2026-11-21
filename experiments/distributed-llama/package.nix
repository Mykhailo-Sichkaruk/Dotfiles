{
  lib,
  stdenv,
  fetchFromGitHub,
  shaderc,
  vulkan-headers,
  vulkan-loader,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "distributed-llama-vulkan";
  version = "0-unstable-2026-10-18";

  src = fetchFromGitHub {
    owner = "b4rtaz";
    repo = "distributed-llama";
    rev = "4074c0f3fc02800346ccd6df3293915d4276c3d2";
    hash = "sha256-YK3OZGIH3+u1rVUCxO+dT+lmeMONbRgIxa9EFVdyX1Y=";
  };

  nativeBuildInputs = [ shaderc ];
  buildInputs = [
    vulkan-headers
    vulkan-loader
  ];

  postPatch = ''
    # Avoid build-machine-dependent instructions while retaining AVX2 support.
    substituteInPlace Makefile \
      --replace-fail '-march=native -mtune=native' '-march=x86-64-v3 -mtune=generic'
    # systemd does not run in the source checkout.
    # VkShaderModuleCreateInfo expects bytes, whereas the vector stores words.
    substituteInPlace src/nn/nn-vulkan.cpp \
      --replace-fail './src/nn/vulkan/' "$out/share/distributed-llama/vulkan/" \
      --replace-fail '            code.size(),' '            code.size() * sizeof(uint32_t),'
  '';

  makeFlags = [ "DLLAMA_VULKAN=1" ];
  buildFlags = [
    "dllama"
    "nn-vulkan-test"
  ];
  enableParallelBuilding = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 dllama "$out/bin/dllama"
    install -Dm755 nn-vulkan-test "$out/bin/dllama-vulkan-test"
    install -Dm644 src/nn/vulkan/*.spv -t "$out/share/distributed-llama/vulkan"
    runHook postInstall
  '';

  # The upstream GPU tests need a real Vulkan device, outside the build sandbox.
  passthru.upstreamRevision = finalAttrs.src.rev;

  meta = {
    description = "Distributed Llama with Vulkan support (experimental worker package)";
    homepage = "https://github.com/b4rtaz/distributed-llama";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "dllama";
  };
})
