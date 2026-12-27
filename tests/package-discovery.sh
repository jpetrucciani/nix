#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture"/{mods,pkgs/a,pkgs/b/foo}
cp mods/_pkgs.nix "$fixture/mods/"
echo 'throw "package evaluated during discovery"' >"$fixture/pkgs/b/foo/default.nix"
cp "$fixture/pkgs/b/foo/default.nix" "$fixture/pkgs/b/foo/foo.nix"

discover() {
  nix eval --impure --json --expr "
    let
      lib = (builtins.getFlake (toString ./.)).inputs.nixpkgs.lib;
      overlay = import $fixture/mods/_pkgs.nix;
    in builtins.attrNames (overlay {} { inherit lib; }).custom
  "
}

# Discovery stops at default.nix, ignoring the nested foo.nix.
[[ $(discover) == '["foo"]' ]]
cp "$fixture/pkgs/b/foo/default.nix" "$fixture/pkgs/a/foo.nix"
if diagnostic=$(discover 2>&1); then
  echo "Expected duplicate package discovery to fail" >&2
  exit 1
fi
for expected in "Duplicate package name 'foo'" 'a/foo.nix' 'b/foo/default.nix'; do
  if [[ $diagnostic != *"$expected"* ]]; then
    echo "$diagnostic" >&2
    exit 1
  fi
done
