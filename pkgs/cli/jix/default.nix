{ lib
, stdenv
, rustPlatform
, rustc
, llvmPackages
, fetchFromGitHub
, installShellFiles
, refresh_jix
, enablePgo ? stdenv.buildPlatform.canExecute stdenv.hostPlatform
}:
let
  canExecute = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  llvmPkg = rustc.llvmPackages.llvm or llvmPackages.llvm;
  rustTarget = stdenv.hostPlatform.rust.rustcTargetSpec;
  pgoTrain = builtins.path {
    name = "jix-pgo-train.nix";
    path = ./pgo-train.nix;
  };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "jix";
  version = "0.4.0";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "jpetrucciani";
    repo = "jix";
    tag = "v${finalAttrs.version}";
    hash = "sha256-52NucqHfGzPmL7v7rkGiDMfqHLDf5fWg3PlSpLNcYys=";
  };

  cargoHash = "sha256-OMkPGLIYEcz5lT5rD4Zkdmp5OfYKgwtb2y2FqeAe9SE=";

  cargoBuildFlags = [
    "-p"
    "jix-cli"
    "--features"
    "jit"
  ];

  # Differential & E2E suites invoke nix-instantiate; run in dev/CI instead of sandboxed build.
  doCheck = false;

  nativeBuildInputs = [ installShellFiles ] ++ lib.optionals enablePgo [ llvmPkg ];

  preBuild = lib.optionalString enablePgo ''
    pgoDir="$TMPDIR/jix-pgo-data"
    pgoTargetDir="$TMPDIR/jix-pgo-target"
    mkdir -p "$pgoDir"

    echo "PGO stage 1: building instrumented jix binary..."
    RUSTFLAGS="''${RUSTFLAGS:-} -Cprofile-generate=$pgoDir" \
      cargo build --release --offline --frozen -j "$NIX_BUILD_CORES" \
        --target "${rustTarget}" --target-dir "$pgoTargetDir" \
        "''${cargoBuildFlags[@]}"

    pgoBin="$pgoTargetDir/${rustTarget}/release/jix"

    echo "PGO stage 2: collecting profiles on pure-Nix workload..."
    for run in 1 2 3; do
      LLVM_PROFILE_FILE="$pgoDir/jix-''${run}-%p-%m.profraw" \
        "$pgoBin" eval --json "${pgoTrain}" > /dev/null
    done
    LLVM_PROFILE_FILE="$pgoDir/jix-strict-%p-%m.profraw" \
      "$pgoBin" eval --strict "${pgoTrain}" > /dev/null
    LLVM_PROFILE_FILE="$pgoDir/jix-fold-%p-%m.profraw" \
      "$pgoBin" eval --expr "builtins.foldl' (a: b: a + b) 0 (builtins.genList (i: i * 3 + 1) 10000)" > /dev/null

    echo "PGO stage 3: merging profile data with llvm-profdata..."
    llvm-profdata merge -o "$pgoDir/merged.profdata" "$pgoDir"/*.profraw
    rm -rf "$pgoTargetDir"

    echo "PGO stage 4: handing off merged profile to cargoBuildHook (-Cprofile-use)..."
    export RUSTFLAGS="''${RUSTFLAGS:-} -Cprofile-use=$pgoDir/merged.profdata"
  '';

  postInstall = ''
    ln -s jix "$out/bin/jix-lsp"
    ln -s jix "$out/bin/jix-comma"
  '' + lib.optionalString canExecute ''
    mkdir -p "$out/share/jix-direnv"
    "$out/bin/jix" direnv-rc > "$out/share/jix-direnv/direnvrc"
    substituteInPlace "$out/share/jix-direnv/direnvrc" \
      --replace-fail 'jix print-dev-env' "$out/bin/jix print-dev-env"

    installShellCompletion --cmd jix \
      --bash <("$out/bin/jix" completions bash) \
      --fish <("$out/bin/jix" completions fish) \
      --zsh <("$out/bin/jix" completions zsh)
  '';

  doInstallCheck = canExecute;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/jix" --version | grep -F "${finalAttrs.version}"
    test "$("$out/bin/jix" eval --expr '1 + 1')" = "2"
    test -L "$out/bin/jix-lsp"
    test -L "$out/bin/jix-comma"
    test -s "$out/share/jix-direnv/direnvrc"
    test -s "$out/share/bash-completion/completions/jix.bash"
    runHook postInstallCheck
  '';

  passthru = {
    refreshScript = refresh_jix;
    updateScript = lib.getExe refresh_jix;
  };

  meta = {
    description = "High-performance Rust Nix evaluator, flake CLI, and instant direnv dev-env engine";
    homepage = "https://github.com/jpetrucciani/jix";
    changelog = "https://github.com/jpetrucciani/jix/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "jix";
  };
})
