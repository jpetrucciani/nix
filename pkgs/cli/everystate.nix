{ lib
, rustPlatform
, fetchFromGitHub
, nix-update-script
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "everystate";
  version = "0.4.3";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "mattzcarey";
    repo = "everystate";
    tag = "v${finalAttrs.version}";
    hash = "sha256-FF9OFeNHZ4uujE+TnBFZYznq1814W56NwWcMB0sqdUE=";
  };

  cargoHash = "sha256-CT7qVog3mN1RdppeGQHPbC7hio2GZ/OE8I/NBv7Vs2I=";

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
