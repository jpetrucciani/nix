{ fetchFromGitHub
, lib
, rustPlatform
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "clockbound";
  version = "3.0.0-rc.0";

  src = fetchFromGitHub {
    owner = "aws";
    repo = "clock-bound";
    tag = finalAttrs.version;
    hash = "sha256-wZhk3DLkKyCwjWBBpZoV4Ce9LoMKKtJDRiXx9YxFKfE=";
  };

  cargoHash = "sha256-IVn94Ih8dFTYdD5U7RuC7E7ZxMVUmgzBguEu02ej+vI=";

  buildFeatures = [ "daemon" ];
  cargoBuildFlags = [ "--package=clock-bound" ];
  cargoTestFlags = [ "--package=clock-bound" ];

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    "$out/bin/clockbound" --version
    "$out/bin/cbctl" --version

    runHook postInstallCheck
  '';

  meta = {
    description = "Synchronize the system clock and provide error-bounded timestamps";
    homepage = "https://github.com/aws/clock-bound";
    license = with lib.licenses; [ asl20 mit ];
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "clockbound";
    platforms = [ "aarch64-linux" "x86_64-linux" ];
  };
})
