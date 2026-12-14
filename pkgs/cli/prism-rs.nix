{ lib
, rustPlatform
, fetchFromGitHub
, nix-update-script
, installShellFiles
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "prism";
  version = "0.0.6";

  src = fetchFromGitHub {
    owner = "jpetrucciani";
    repo = "prism";
    tag = "v${finalAttrs.version}";
    hash = "sha256-T4JGqENeysqlZEhjHTJFO1pXHQVNJFgHwG2T+XgTPWo=";
  };

  cargoHash = "sha256-tajNkXQ8m9v/bDQuHNjmzpPg+Tmu6J3VMQMfhDn4yn4=";

  passthru.updateScript = nix-update-script { };

  nativeBuildInputs = [
    installShellFiles
  ];

  postInstall = ''
    installShellCompletion --cmd prism \
      --bash <($out/bin/prism completions bash) \
      --fish <($out/bin/prism completions fish) \
      --zsh <($out/bin/prism completions zsh)
  '';

  meta = {
    description = "small text manipulation cli";
    homepage = "https://github.com/jpetrucciani/prism";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "prism";
  };
})
