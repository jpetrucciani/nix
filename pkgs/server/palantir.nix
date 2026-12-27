{ lib, mkG7cBinaryRelease }:
let
  release = lib.importJSON ./palantir.json;
in
mkG7cBinaryRelease {
  pname = "palantir";
  inherit (release) hashes version;
  dataFile = "pkgs/server/palantir.json";
  installCompletions = false;
  enableAutoUpdate = true;

  meta = {
    description = "Cross-platform fleet telemetry and signed-RPC agent for Saruman";
    homepage = "https://saruman.cobi.dev";
    license = lib.licenses.unfree;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
}
