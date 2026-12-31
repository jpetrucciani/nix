# [hullyeah](https://github.com/wrong-nebula/hullyeah) is a zero-dependency pure-Rust headless 3D mesh conditioner, pure-quad retopology, UV atlas, and convex collision hull engine for AI agents
{ lib
, rustPlatform
, fetchFromGitHub
, nix-update-script
}:

rustPlatform.buildRustPackage {
  pname = "hullyeah";
  version = "0.4.0-unstable-2026-12-21";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "wrong-nebula";
    repo = "hullyeah";
    rev = "8f1f97c746dcc5f4b2a5a5c859e2705a7d86d4ec";
    hash = "sha256-UqPUmLRyCKUW5ALxCfTQZzzPsdW4YGCq4+Re9UfZQCM=";
  };

  cargoHash = "sha256-LaAJp0665Xqau5CVKbWB1c+VGclqxLaGy9fUcasZnTM=";

  cargoBuildFlags = [
    "-p"
    "hullyeah-cli"
    "-p"
    "hullyeah-mcp"
  ];

  cargoTestFlags = [
    "--workspace"
    "--exclude"
    "hullyeah-wasm"
  ];

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/hullyeah" --version | grep -q '^hullyeah '
    "$out/bin/hullyeah" eval --strict --json - <<< 'm = scan_fixture("crate") | weld() | assert(watertight)' > /dev/null
    "$out/bin/hullyeah-mcp" <<< '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' | grep -q '"hullyeah-mcp"'
    runHook postInstallCheck
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version=branch" ];
  };

  meta = {
    description = "Zero-dependency pure-Rust headless 3D mesh conditioner, pure-quad retopology, UV atlas, and collision hull engine for AI agents";
    homepage = "https://github.com/wrong-nebula/hullyeah";
    license = with lib.licenses; [ mit asl20 ];
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "hullyeah";
  };
}
