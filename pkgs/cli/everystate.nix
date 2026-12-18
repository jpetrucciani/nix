{ lib
, rustPlatform
, fetchFromGitHub
, nix-update-script
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "everystate";
  version = "0.4.13";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "mattzcarey";
    repo = "everystate";
    tag = "v${finalAttrs.version}";
    hash = "sha256-S5WO+38y3DR47QJAvNSq5s4r4S+A1wsgkKsTMR56H2g=";
  };

  cargoHash = "sha256-96M0WitsEE06x9Keoqi097T51vbwcDRP3SEddvdtSHs=";

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Lightning fast, formal verification engine";
    homepage = "https://github.com/mattzcarey/everystate";
    changelog = "https://github.com/mattzcarey/everystate/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "everystate";
  };
})
