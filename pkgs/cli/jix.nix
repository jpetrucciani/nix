{ lib
, rustPlatform
, fetchFromGitHub
, installShellFiles
, nix-update-script
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "jix";
  version = "0.1.2";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "jpetrucciani";
    repo = "jix";
    rev = "v${finalAttrs.version}";
    hash = "sha256-aeyd+/dUftFZOE1b1DNMKAUoICCKrx1eb/RXkPDwtFQ=";
  };

  cargoHash = "sha256-vNjDEbrs6YqbzXY8ZZEA6C6a5cjuGUAieYb8QkhgwsE=";

  cargoBuildFlags = [
    "-p"
    "jix-cli"
    "--features"
    "jit"
  ];

  # Differential & E2E suites invoke nix-instantiate; run in dev/CI instead of sandboxed build.
  doCheck = false;

  nativeBuildInputs = [ installShellFiles ];

  postInstall = ''
    ln -s jix $out/bin/jix-lsp

    mkdir -p $out/share/jix-direnv
    $out/bin/jix direnv-rc > $out/share/jix-direnv/direnvrc
    substituteInPlace $out/share/jix-direnv/direnvrc \
      --replace-fail 'jix print-dev-env' "$out/bin/jix print-dev-env"

    if $out/bin/jix completions --help >/dev/null 2>&1; then
      installShellCompletion --cmd jix \
        --bash <($out/bin/jix completions bash) \
        --fish <($out/bin/jix completions fish) \
        --zsh <($out/bin/jix completions zsh)
    fi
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
