# [glimmer-turbo](https://github.com/NevermindNilas/glimmer-turbo) patches llama.cpp with compact INT4 kernels,
# lossless draft-tree speculative decoding, and attention optimizations for Muse Glimmer 1.5 30B on NVIDIA sm_80+ GPUs.
{ glimmer-turbo
, cudaPackages
, fetchFromGitHub
, git
, lib
, llama-cpp
, nodejs_24
, cudaArchitectures ? [ "86" ]
}:
let
  version = "0-unstable-2026-12-23";
  llamaRev = "e922afc6eaafefa3aafe1ef5a806643171b46841";
  llamaCommit = builtins.substring 0 9 llamaRev;
  glimmerTurboSrc = fetchFromGitHub {
    owner = "NevermindNilas";
    repo = "glimmer-turbo";
    rev = "bbd3cb71ed5842cb94242ef56797172435349c9f";
    hash = "sha256-XGIBiMjEOX0btUCPaweP1qsYX50EYQ9SEnQ4AQN/h9g=";
  };
in
(llama-cpp.override {
  inherit cudaPackages;
  cudaSupport = true;
  nodejs_latest = nodejs_24;
}).overrideAttrs (old: {
  pname = "glimmer-turbo";
  inherit version;

  src = fetchFromGitHub {
    owner = "ggml-org";
    repo = "llama.cpp";
    rev = llamaRev;
    hash = "sha256-Anq+MY38LK85m4GODvBt9totUoLRrk6p5OsDhXQ0aMM=";
  };

  npmRoot = "ui/apps/chat";
  npmDepsHash = "sha256-DTRhawes52okfj8z8F5fhrU7KeAOUoxyAcb1xaaRyiw=";

  nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ git ];
  # GGML loads NVML from the NVIDIA driver at runtime.
  buildInputs = (old.buildInputs or [ ]) ++ [ cudaPackages.cuda_nvml_dev.include ];

  postPatch = (old.postPatch or "") + ''
    for patch in \
      ${glimmerTurboSrc}/patches/glimmer-turbo.patch \
      ${glimmerTurboSrc}/patches/glimmer-w8-attn.patch \
      ${glimmerTurboSrc}/patches/glimmer-mask-free-attn.patch \
      ${glimmerTurboSrc}/patches/glimmer-chat-cache.patch; do
      git apply --whitespace=nowarn "$patch"
    done
    # The dummy-model generator bypasses the common argument parser that loads backends.
    substituteInPlace tests/test-llama-archs.cpp \
      --replace-fail '    common_init();' '    common_init();
        ggml_backend_load_all();'
    # glimmer-turbo adds three custom GGML ops (DFLASH2_CONV, DFLASH2_LATTICE, TREE_MASK).
    substituteInPlace tests/test-backend-ops/common.h \
      --replace-fail 'static_assert(GGML_OP_COUNT == 101,' 'static_assert(GGML_OP_COUNT == 104,'
  '';

  cmakeFlags =
    (builtins.filter
      (flag:
        !(lib.hasPrefix "-DCMAKE_CUDA_ARCHITECTURES" flag)
        && !(lib.hasPrefix "-DLLAMA_BUILD_NUMBER" flag)
        && !(lib.hasPrefix "-DLLAMA_BUILD_COMMIT" flag))
      (old.cmakeFlags or [ ]))
    ++ [
      (lib.cmakeFeature "CMAKE_CUDA_ARCHITECTURES" (lib.concatStringsSep ";" cudaArchitectures))
      (lib.cmakeFeature "LLAMA_BUILD_NUMBER" "0")
      (lib.cmakeFeature "LLAMA_BUILD_COMMIT" llamaCommit)
    ];

  preConfigure = ''
    pushd "$npmRoot"
    LLAMA_BUILD_NUMBER=0 npm run build
    popd
  '';

  passthru = (old.passthru or { }) // {
    inherit cudaArchitectures glimmerTurboSrc;
    ampere = glimmer-turbo.override { cudaArchitectures = [ "86" ]; };
    ada = glimmer-turbo.override { cudaArchitectures = [ "89" ]; };
    blackwell = glimmer-turbo.override { cudaArchitectures = [ "120" ]; };
  };

  meta = old.meta // {
    description = "Patched llama.cpp for fast Muse Glimmer 1.5 30B inference on NVIDIA sm_80+ GPUs";
    homepage = "https://github.com/NevermindNilas/glimmer-turbo";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "llama-server";
    platforms = [ "x86_64-linux" ];
    skipBuild = true;
  };
})
