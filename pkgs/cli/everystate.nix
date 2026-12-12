{ lib
, rustPlatform
, fetchFromGitHub
, nix-update-script
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "everystate";
  version = "0.4.10";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "mattzcarey";
    repo = "everystate";
    tag = "v${finalAttrs.version}";
    hash = "sha256-vkFLOTaltaI13qu5euXjiWmEw6S0BFgI+pVtJj2zow8=";
  };

  cargoHash = "sha256-4SbcWj8W98QnOnDeqW+tGIuUKSofBADUBjDve/RRHVo=";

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
