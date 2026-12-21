# [back9](https://github.com/jpetrucciani/back9) is a Plan 9-style remote compute, `/nix/store` injection,
# and `/net` borrowing toolkit written in Tektite (`.tek`), shipping four static binaries (`fore`, `wedge`,
# `hook`, and `back9-stub`) along with shell completions and manpages.
{ lib
, stdenv
, buildTektite
, fetchFromGitHub
, installShellFiles
, nix-update-script
}:
let
  version = "0.2.0";
  canExecute = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  bins = [
    "fore"
    "wedge"
    "hook"
    "back9-stub"
  ];
in
buildTektite {
  pname = "back9";
  inherit version bins;

  src = fetchFromGitHub {
    owner = "jpetrucciani";
    repo = "back9";
    tag = "v${version}";
    hash = "sha256-hDLBXN/a58AnvGpuGuDU8fRRxKYj963qRPE0+DFejEo=";
  };

  nativeBuildInputs = [ installShellFiles ];

  postInstall =
    lib.optionalString canExecute ''
      for b in ${lib.escapeShellArgs bins}; do
        installShellCompletion --cmd "$b" \
          --bash <("$out/bin/$b" --completions bash) \
          --fish <("$out/bin/$b" --completions fish) \
          --zsh <("$out/bin/$b" --completions zsh)

        "$out/bin/$b" --manpage > "$TMPDIR/$b.1"
        installManPage "$TMPDIR/$b.1"
      done
    ''
    + ''
      for doc in LICENSE README.md CHANGELOG.md; do
        if [ -f "$doc" ]; then
          install -Dm644 "$doc" "$out/share/doc/back9/$doc"
        fi
      done
    '';

  doInstallCheck = canExecute;
  installCheckPhase = ''
    runHook preInstallCheck
    for b in ${lib.escapeShellArgs bins}; do
      "$out/bin/$b" --version | grep -F "${version}"
      test -s "$out/share/bash-completion/completions/$b.bash"
      test -s "$out/share/fish/vendor_completions.d/$b.fish"
      test -s "$out/share/zsh/site-functions/_$b"
      test -s "$out/share/man/man1/$b.1.gz"
    done
    runHook postInstallCheck
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Plan 9-style remote compute, /nix/store injection, and /net borrowing toolkit written in Tektite";
    homepage = "https://github.com/jpetrucciani/back9";
    changelog = "https://github.com/jpetrucciani/back9/blob/v${version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "fore";
  };
}
