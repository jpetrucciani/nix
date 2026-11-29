{ flake ? import ./flake-compat.nix
, nixpkgs ? flake.inputs.nixpkgs
, overlays ? [ ]
, config ? { }
, system ? builtins.currentSystem
, hostPlatform ? system
}:
import nixpkgs {
  inherit hostPlatform system;
  overlays = [
    (final: _:
      let
        _pog = import flake.inputs.pog {
          pkgs = final;
          inherit (final.stdenv.hostPlatform) system;
        };
        _hex = import flake.inputs.hex {
          pkgs = final;
          inherit (final.stdenv.hostPlatform) system;
        };
      in
      {
        inherit flake;
        nixpkgsRev = nixpkgs.rev;
        _std = flake.inputs.nix-std.lib;
        treefmt-nix = flake.inputs.treefmt-nix.lib;
        inherit (flake.inputs) uv2nix pyproject-nix pyproject-build-systems;
        inherit (_pog) _ pog;
        inherit (_hex) hex hexcast nixrender;
        hex_deps = _hex.deps;
        inherit (import ./hosts/constants.nix) machines;
      })
  ] ++ (import ./overlays.nix) ++ overlays;
  config = {
    allowUnfree = true;
    permittedInsecurePackages = [
      "nodejs-16.20.2"
      "openssl-1.1.1w"
    ];
  } // config;
}
