# [dagu](https://github.com/dagucloud/dagu) is a compact, portable, and language-agnostic workflow engine with a web UI
{ lib
, stdenv
, buildGoModule
, fetchFromGitHub
, fetchPnpmDeps
, pnpmConfigHook
, pnpm_10
, nodejs_22
}:

let
  version = "2.28.1";

  src = fetchFromGitHub {
    owner = "dagucloud";
    repo = "dagu";
    tag = "v${version}";
    hash = "sha256-28ch8XH//aLqdLpJtCvcNb3soUDtjR1b/R5+6Uz6BBM=";
  };

  pnpm = pnpm_10.override { nodejs-slim = nodejs_22; };

  webui = stdenv.mkDerivation (finalAttrs: {
    pname = "dagu-webui";
    inherit version src;

    sourceRoot = "${src.name}/ui";

    pnpmDeps = (fetchPnpmDeps.override { inherit pnpm; }) {
      inherit (finalAttrs) pname version src sourceRoot;
      fetcherVersion = 5;
      hash = "sha256-TeSv2N/IDddqYXBpnBjkQOllU5wNlZG/GKE0lbu5YMY=";
    };

    nativeBuildInputs = [
      nodejs_22
      pnpm
      (pnpmConfigHook.override { inherit pnpm; })
    ];

    buildPhase = ''
      runHook preBuild

      NODE_OPTIONS="--max-old-space-size=8192" pnpm run build

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      mkdir -p "$out"
      cp -R dist/. "$out/"
      test -s "$out/bundle.js"

      runHook postInstall
    '';
  });
in
buildGoModule {
  pname = "dagu";
  inherit version src;

  vendorHash = "sha256-Ru2Wa4p/oirki2Uqq+kb6rdKWERwpzoPWFXOKGQ/ko0=";
  overrideModAttrs = _: _: {
    postPatch = "";
  };

  env.CGO_ENABLED = 0;

  subPackages = [ "cmd" ];

  postPatch = ''
    rm -rf internal/service/frontend/assets
    mkdir -p internal/service/frontend/assets
    cp -R ${webui}/. internal/service/frontend/assets/
    chmod -R u+w internal/service/frontend/assets
  '';

  ldflags = [
    "-s"
    "-w"
    "-X main.version=v${version}"
  ];

  # Tests live across internal packages and include docker/network integration tests.
  doCheck = false;

  postInstall = ''
    mv "$out/bin/cmd" "$out/bin/dagu"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    "$out/bin/dagu" version | grep -F "${version}"

    runHook postInstallCheck
  '';

  passthru = {
    inherit webui;
  };

  meta = {
    description = "Compact, portable, and language-agnostic workflow engine with a web UI";
    homepage = "https://github.com/dagucloud/dagu";
    changelog = "https://github.com/dagucloud/dagu/releases/tag/v${version}";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "dagu";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
