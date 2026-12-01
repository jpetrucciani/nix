{ lib
, rustPlatform
, fetchFromGitHub
, nix-update-script
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "everystate";
  version = "0.4.5";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "mattzcarey";
    repo = "everystate";
    tag = "v${finalAttrs.version}";
    hash = "sha256-bYWhX0Lr2QB6DRVsc3KYqN9/zS+EGuc4Yk+KSVsq4Sk=";
  };

  cargoHash = "sha256-CpmcrKQdmrl8B3Ncofy+e8zqInEJq3ss71OPT3f+K4Y=";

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
