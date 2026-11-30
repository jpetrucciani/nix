# [SGLang-Omni](https://github.com/sgl-project/sglang-omni) is a multi-stage serving runtime for omni, speech, and TTS models.
{ sglang-omni
, lib
, uv-nix
, bash
, cudaPackages
, clang
, ninja
, sox
, python312
, refresh_sglang_omni
, version ? "0.2.0"
, rev ? "e8c635ecb9c68bcf2fbc32ceb3c40f85f3590657"
, lockHash ? "sha256-5vd3VVjz/mKfJ3hZDBrusSluvGCstIfDpNAQn9t6n+M="
, isWSL ? false
, includePin ? false
}:
let
  inherit (cudaPackages) cudatoolkit;
  ldPath = if isWSL then "/usr/lib/wsl/lib" else "/run/opengl-driver/lib";
in
uv-nix.buildUvPackage rec {
  inherit version includePin;
  pname = "sglang-omni";
  bins = [ "sgl-omni" ];
  python = python312;

  lockUrl = "https://static.g7c.us/lock/uv/sglang-omni/${version}.lock";
  inherit lockHash;
  extraDependencies = [
    "descript-audiotools==0.7.2"
    "descript-audio-codec==1.0.0"
    "qwen-tts==0.1.1"
    "sox"
    "einops"
    "onnxruntime"
  ];
  pyprojectOverrides = _final: _prev: {
    "sglang-omni" = _prev."sglang-omni".overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./patches/sglang-omni-fish-sm86.patch ];
    });
    "nixl-cu13" = _prev."nixl-cu13".overrideAttrs (old: {
      # The CUDA-specific wheel omits the `nixl` meta-package namespace that
      # SGLang-Omni imports. This package is CUDA 13-only, so expose its backend
      # under the expected name without pulling in the unused CUDA 12 wheel.
      postInstall = (old.postInstall or "") + ''
        ln -s nixl_cu13 "$out/${python312.sitePackages}/nixl"
      '';
    });
    "qwen-tts" = _prev."qwen-tts".overrideAttrs (old: {
      # SGLang-Omni deliberately keeps Transformers 5.19 while installing
      # qwen-tts without its Transformers 4.57 dependency. Patch the wheel
      # after installation because uv2nix cannot patch wheel sources earlier.
      postInstall = (old.postInstall or "") + ''
        patch \
          --fuzz=0 \
          -d "$out/${python312.sitePackages}" \
          -p1 \
          < ${./patches/qwen-tts-transformers-5.patch}
      '';
    });
  };
  cudaSupport = true;

  postInstall = ''
    sitePackages=$(echo "$out"/lib/python*/site-packages)
    wheelCudaLibs="$sitePackages/torch/lib"
    for libdir in "$sitePackages"/nvidia/*/lib; do
      wheelCudaLibs="$wheelCudaLibs:$libdir"
    done
    for program in ${lib.escapeShellArgs bins}; do
      wrapProgram "$out/bin/$program" \
        --set LD_LIBRARY_PATH "$wheelCudaLibs:${ldPath}" \
        --set CUDA_HOME "${cudatoolkit}" \
        --set CUDA_PATH "${cudatoolkit}" \
        --prefix CPATH : "${cudatoolkit}/include" \
        --prefix CPLUS_INCLUDE_PATH : "${cudatoolkit}/include" \
        --prefix LIBRARY_PATH : "${cudatoolkit}/lib" \
        --prefix LIBRARY_PATH : "${ldPath}" \
        --set TRITON_LIBCUDA_PATH "${ldPath}" \
        --set TRITON_PTXAS_PATH "${cudatoolkit}/bin/ptxas" \
        --set UCX_MODULE_DIR "$sitePackages/nixl_cu13.libs/ucx" \
        --prefix PATH : ${lib.makeBinPath [
          bash
          cudatoolkit
          clang
          ninja
          sox
        ]}
    done
  '';

  passthru = {
    inherit rev lockHash lockUrl;
    refreshScript = refresh_sglang_omni;
    updateScript = lib.getExe refresh_sglang_omni;
    wsl = sglang-omni.override {
      inherit version rev lockHash includePin;
      isWSL = true;
    };
  };

  meta = {
    changelog = "https://github.com/sgl-project/sglang-omni/commit/${rev}";
    description = "a multi-stage serving runtime for omni, speech, and TTS models";
    homepage = "https://github.com/sgl-project/sglang-omni";
    license = lib.licenses.asl20;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "sgl-omni";
    platforms = lib.platforms.linux;
    skipBuild = true; # don't ever build this on github actions - it's quite heavy!
  };
}
