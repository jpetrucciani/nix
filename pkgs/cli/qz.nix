# [`qz`](https://github.com/jpetrucciani/quartz) is the pure-Rust multimodal CLI client for Quartz servers.
{ lib
, stdenv
, rustPlatform
, fetchFromGitHub
, installShellFiles
, makeBinaryWrapper
, ffmpeg-headless
, refresh_quartz
}:
let
  canExecute = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "qz";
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
    "qz-cli"
  ];

  cargoTestFlags = [
    "-p"
    "qz-cli"
  ];

  nativeBuildInputs = [ installShellFiles makeBinaryWrapper ];

  postInstall = ''
    install -Dm644 ../LICENSE "$out/share/licenses/qz/LICENSE"
  '' + lib.optionalString canExecute ''
    installShellCompletion --cmd qz \
      --bash <("$out/bin/qz" completions bash) \
      --fish <("$out/bin/qz" completions fish) \
      --zsh <("$out/bin/qz" completions zsh)
  '' + ''
    wrapProgram "$out/bin/qz" \
      --prefix PATH : "${lib.makeBinPath [ ffmpeg-headless ]}"
  '';

  doInstallCheck = canExecute;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/qz" --version | grep -Fx "qz ${finalAttrs.version}"
    "$out/bin/qz" --help >/dev/null
    HOME="$TMPDIR/home" "$out/bin/qz" config show >/dev/null
    test -s "$out/share/bash-completion/completions/qz.bash"
    test -s "$out/share/fish/vendor_completions.d/qz.fish"
    test -s "$out/share/zsh/site-functions/_qz"
    runHook postInstallCheck
  '';

  passthru = {
    refreshScript = refresh_quartz;
    updateScript = lib.getExe refresh_quartz;
    # Updated in lockstep with `quartz` via `refresh_quartz`.
    skipUpdate = true;
  };

  meta = {
    description = "Pure-Rust multimodal CLI client for Quartz inference servers";
    homepage = "https://github.com/jpetrucciani/quartz";
    changelog = "https://github.com/jpetrucciani/quartz/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.jpetrucciani ];
    mainProgram = "qz";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
