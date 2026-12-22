# [sculta](https://github.com/wrong-nebula/sculta) is a pure-Rust headless 3D polyhedral modeling engine, CLI, and MCP server for AI agents
{ lib
, rustPlatform
, fetchFromGitHub
, nix-update-script
}:

rustPlatform.buildRustPackage {
  pname = "sculta";
  version = "0.4.7-unstable-2026-12-22";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "wrong-nebula";
    repo = "sculta";
    rev = "f5d2b1f8af33f402a5babdfacb17ade9b554194e";
    hash = "sha256-1bCku4VoLK46xibiAuF/VG411VQlhAHN7Oal6UH2npc=";
  };

  cargoHash = "sha256-pvG3djS6tA9ewBwUBLvCJSuwLbx2B+9L6OvBCrLZpLQ=";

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
