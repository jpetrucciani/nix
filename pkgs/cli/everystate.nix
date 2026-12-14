{ lib
, rustPlatform
, fetchFromGitHub
, nix-update-script
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "everystate";
  version = "0.4.12";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "mattzcarey";
    repo = "everystate";
    tag = "v${finalAttrs.version}";
    hash = "sha256-UcXT6JmTKxmXcp+SdsPbVz8A0S06GsB384PxSwi8uNw=";
  };

  cargoHash = "sha256-0QyDY0OH8eHPmkTDoj/SDR2HzaG8tcEETa1XYjMScy8=";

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
