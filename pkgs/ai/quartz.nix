# [`quartz`](https://github.com/jpetrucciani/quartz) is a pure-Rust dual-head multimodal inference server for Gemma 4.
{ lib
, stdenv
, rustPlatform
, fetchFromGitHub
, installShellFiles
, makeBinaryWrapper
, symlinkJoin
, curl
, ffmpeg-headless
, python3
, cudaPackages
, hax
, refresh_quartz
}:
let
  inherit (stdenv.hostPlatform) isDarwin isLinux isx86_64;
  canExecute = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  features =
    lib.optional (isLinux && isx86_64) "cuda"
    ++ lib.optional isDarwin "metal";

  cudaRuntimeLibs = lib.makeLibraryPath [
    cudaPackages.cuda_nvrtc
    cudaPackages.cuda_cudart
    cudaPackages.libcublas
  ];

  wrapCuda =
    { package, isWSL ? false }:
    let
      driverPath = hax.cudaDriverPath { inherit isWSL; };
      extraWrapperArgs = lib.optionals isWSL (hax.wslCudaWrapperArgs { includeDriverTools = true; });
    in
    symlinkJoin {
      name = "${package.pname}-${if isWSL then "wsl" else "cuda"}-${package.version}";
      paths = [ package ];
      nativeBuildInputs = [ makeBinaryWrapper ];
      postBuild = ''
        wrapProgram "$out/bin/quartz" \
          --prefix LD_LIBRARY_PATH : ${lib.escapeShellArg "${cudaRuntimeLibs}:${driverPath}"} \
          ${lib.escapeShellArgs extraWrapperArgs}
      '';
      meta = package.meta // {
        platforms = [ "x86_64-linux" ];
        skipBuild = true;
      };
    };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "quartz";
  version = "0.1.2";

  src = fetchFromGitHub {
    owner = "jpetrucciani";
    repo = "quartz";
    tag = "v${finalAttrs.version}";
    hash = "sha256-D1KqaQf+NVf0UMjYxIsWOU/drZMwzSiNq53ZXrAcXMw=";
  };

  sourceRoot = "${finalAttrs.src.name}/rust";

  cargoHash = "sha256-L2iy5Etu941aZSibnxrfOWZckiYZPAZOY3Gqa9F2QdA=";

  cargoBuildFlags = [
    "-p"
    "quartz-server"
  ] ++ lib.optionals (features != [ ]) [
    "--features"
    (lib.concatStringsSep "," features)
  ];

  cargoTestFlags = [
    "-p"
    "quartz-format"
    "-p"
    "quartz-media"
    "-p"
    "quartz-kv"
    "-p"
    "quartz-kernels"
    "-p"
    "quartz-rt"
    "-p"
    "quartz-server"
  ] ++ lib.optionals (features != [ ]) [
    "--features"
    (lib.concatStringsSep "," features)
  ];

  nativeBuildInputs = [ installShellFiles makeBinaryWrapper ];
  nativeCheckInputs = [ python3 ];

  postInstall = ''
    install -Dm644 ../LICENSE "$out/share/licenses/quartz/LICENSE"
  '' + lib.optionalString canExecute ''
    installShellCompletion --cmd quartz \
      --bash <("$out/bin/quartz" completions bash) \
      --fish <("$out/bin/quartz" completions fish) \
      --zsh <("$out/bin/quartz" completions zsh)
  '' + ''
    wrapProgram "$out/bin/quartz" \
      --prefix PATH : "${lib.makeBinPath [ curl ffmpeg-headless python3 ]}"
  '';

  doInstallCheck = canExecute;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/quartz" --version | grep -Fx "quartz ${finalAttrs.version}"
    "$out/bin/quartz" --help >/dev/null
    "$out/bin/quartz" serve --help >/dev/null
    test -s "$out/share/bash-completion/completions/quartz.bash"
    test -s "$out/share/fish/vendor_completions.d/quartz.fish"
    test -s "$out/share/zsh/site-functions/_quartz"
    runHook postInstallCheck
  '';

  passthru = {
    refreshScript = refresh_quartz;
    updateScript = lib.getExe refresh_quartz;
  } // lib.optionalAttrs (isLinux && isx86_64) {
    cuda = wrapCuda {
      package = finalAttrs.finalPackage;
      isWSL = false;
    };
    wsl = wrapCuda {
      package = finalAttrs.finalPackage;
      isWSL = true;
    };
  };

  meta = {
    description = "Pure-Rust dual-head multimodal inference server for Gemma 4";
    homepage = "https://github.com/jpetrucciani/quartz";
    changelog = "https://github.com/jpetrucciani/quartz/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.jpetrucciani ];
    mainProgram = "quartz";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
