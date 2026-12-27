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

expect_duplicate() {
  local diagnostic expected
  if diagnostic=$(discover 2>&1); then
    echo "Expected duplicate package discovery to fail" >&2
    exit 1
  fi
  for expected in "Duplicate package name 'foo'" "$@"; do
    if [[ $diagnostic != *"$expected"* ]]; then
      echo "Missing $expected in $diagnostic" >&2
      exit 1
    fi
  done
}

cp "$fixture/pkgs/b/foo/default.nix" "$fixture/pkgs/a/foo.nix"
expect_duplicate a/foo.nix b/foo/default.nix

mkdir -p "$fixture/pkgs/c/foo"
cp "$fixture/pkgs/a/foo.nix" "$fixture/pkgs/c/foo/default.nix"
expect_duplicate a/foo.nix b/foo/default.nix c/foo/default.nix
rm "$fixture/pkgs/a/foo.nix"
expect_duplicate b/foo/default.nix c/foo/default.nix

mv "$fixture/pkgs/b/foo" "$fixture/first"
mv "$fixture/pkgs/c/foo" "$fixture/second"
cp "$fixture/first/default.nix" "$fixture/pkgs/b/foo.nix"
cp "$fixture/second/default.nix" "$fixture/pkgs/c/foo.nix"
expect_duplicate b/foo.nix c/foo.nix
