{ lib, mkG7cBinaryRelease }:
let
  release = lib.importJSON ./jix-static.json;
in
mkG7cBinaryRelease {
  pname = "jix-static";
  binaryName = "jix";
  baseUrl = "https://static.g7c.us/jix";
  inherit (release) hashes version;
  dataFile = "pkgs/cli/jix-static.json";
  # Updated in lockstep with `jix` via `refresh_jix`.
  enableAutoUpdate = false;

  binaryFixup = ''
    ln -s jix "$out/bin/jix-lsp"
    ln -s jix "$out/bin/jix-comma"

    mkdir -p "$out/share/jix-direnv"
    "$out/bin/jix" direnv-rc > "$out/share/jix-direnv/direnvrc"
    substituteInPlace "$out/share/jix-direnv/direnvrc" \
      --replace-fail 'jix print-dev-env' "$out/bin/jix print-dev-env"
  '';

  meta = {
    description = "High-performance Rust Nix evaluator, flake CLI, and instant direnv dev-env engine (prebuilt PGO static binary)";
    homepage = "https://github.com/jpetrucciani/jix";
    changelog = "https://github.com/jpetrucciani/jix/blob/v${release.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
}
