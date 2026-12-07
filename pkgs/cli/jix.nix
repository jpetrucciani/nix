{ lib
, rustPlatform
, fetchFromGitHub
, nix-update-script
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "jix";
  version = "0.1.0";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "jpetrucciani";
    repo = "jix";
    rev = "v${finalAttrs.version}";
    hash = "sha256-GlGERwix3pIBm3p6/f1JMX0obb6iAI02n2DZ5D3kA5o=";
  };

  cargoHash = "sha256-JOfJCU0RyzqAchhJXl8Bh7CNx9PxITuVRz5YPV54WEI=";

  cargoBuildFlags = [
    "-p"
    "jix-cli"
    "--features"
    "jit"
  ];

  # Differential & E2E suites invoke nix-instantiate; run in dev/CI instead of sandboxed build.
  doCheck = false;

  postInstall = ''
    mkdir -p $out/share/jix-direnv
    $out/bin/jix direnv-rc > $out/share/jix-direnv/direnvrc
    substituteInPlace $out/share/jix-direnv/direnvrc \
      --replace-fail 'jix print-dev-env' "$out/bin/jix print-dev-env"
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "High-performance Rust Nix evaluator, flake CLI, and instant direnv dev-env engine";
    homepage = "https://github.com/jpetrucciani/jix";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "jix";
  };
})
