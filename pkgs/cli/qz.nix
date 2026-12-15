# [`qz`](https://github.com/jpetrucciani/quartz) is the pure-Rust multimodal CLI client for Quartz servers.
{ lib
, rustPlatform
, fetchFromGitHub
, makeBinaryWrapper
, ffmpeg-headless
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "qz";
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
    "qz-cli"
  ];

  cargoTestFlags = [
    "-p"
    "qz-cli"
  ];

  nativeBuildInputs = [ makeBinaryWrapper ];

  postInstall = ''
    install -Dm644 ../LICENSE "$out/share/licenses/qz/LICENSE"
    wrapProgram "$out/bin/qz" \
      --prefix PATH : "${lib.makeBinPath [ ffmpeg-headless ]}"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/qz" --version | grep -Fx 'qz 0.1.0'
    "$out/bin/qz" --help >/dev/null
    HOME="$TMPDIR/home" "$out/bin/qz" config show >/dev/null
    runHook postInstallCheck
  '';

  meta = {
    description = "Pure-Rust multimodal CLI client for Quartz inference servers";
    homepage = "https://github.com/jpetrucciani/quartz";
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
