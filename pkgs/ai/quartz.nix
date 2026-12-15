# [`quartz`](https://github.com/jpetrucciani/quartz) is a pure-Rust dual-head multimodal inference server for Gemma 4.
{ lib
, stdenv
, rustPlatform
, fetchFromGitHub
, makeBinaryWrapper
, symlinkJoin
, curl
, ffmpeg-headless
, python3
, cudaPackages
, hax
}:
let
  inherit (stdenv.hostPlatform) isDarwin isLinux isx86_64;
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
  version = "0.1.0-unstable-2026-12-10";

  src = fetchFromGitHub {
    owner = "jpetrucciani";
    repo = "quartz";
    rev = "20c9b36b214be968c9ca30c63e0b559f6b375f26";
    hash = "sha256-du7941T7ruf5XWA1s/Ez2F47xI27QdkEu+rZzyFm7BY=";
  };

  sourceRoot = "${finalAttrs.src.name}/rust";

  cargoHash = "sha256-KxwpRnlOxlNiiRkT13MCBm6mWjLnvXvlOxY737Wbzfc=";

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

  nativeBuildInputs = [ makeBinaryWrapper ];
  nativeCheckInputs = [ python3 ];

  postInstall = ''
    install -Dm644 ../LICENSE "$out/share/licenses/quartz/LICENSE"
    wrapProgram "$out/bin/quartz" \
      --prefix PATH : "${lib.makeBinPath [ curl ffmpeg-headless python3 ]}"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/quartz" --help >/dev/null
    "$out/bin/quartz" serve --help >/dev/null
    runHook postInstallCheck
  '';

  passthru = lib.optionalAttrs (isLinux && isx86_64) {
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
