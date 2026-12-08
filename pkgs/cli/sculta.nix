# [sculta](https://github.com/wrong-nebula/sculta) is a pure-Rust headless 3D polyhedral modeling engine, CLI, and MCP server for AI agents
{ lib
, rustPlatform
, fetchFromGitHub
, nix-update-script
}:

rustPlatform.buildRustPackage {
  pname = "sculta";
  version = "0.4.6-unstable-2026-12-08";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "wrong-nebula";
    repo = "sculta";
    rev = "afcc929145b9e225f439472562b7a4cecd4c4e9e";
    hash = "sha256-V8f0weOQFxDVrmIghf2yWUteSVAfj7+rpbvm6CX9Vx8=";
  };

  cargoHash = "sha256-igUGUuTde9lFLZKsaK0gn76h42FuegEM1kRfr6RZAgE=";

  cargoBuildFlags = [
    "-p"
    "sculta-cli"
    "-p"
    "sculta-mcp"
    "-p"
    "sculta-server"
    "-p"
    "sculta-print"
    "-p"
    "sculta-cad"
  ];

  cargoTestFlags = [
    "--workspace"
    "--exclude"
    "sculta-wasm"
  ];

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/sculta" --version | grep -q '^sculta '
    "$out/bin/sculta" eval --strict --json - <<< 'b = box(1, 1, 1)' > /dev/null
    "$out/bin/sculta-server" --help > /dev/null
    "$out/bin/sculta-print" --version | grep -q '^sculta-print '
    "$out/bin/sculta-cad" --version | grep -q '^sculta-cad '
    test -x "$out/bin/sculta-mcp"
    runHook postInstallCheck
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Pure-Rust headless 3D polyhedral modeling engine, CLI, and MCP server for AI agents";
    homepage = "https://github.com/wrong-nebula/sculta";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "sculta";
  };
}
