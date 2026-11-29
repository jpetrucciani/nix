# this overlay injects various javascript helpers into scope
final: prev: {
  pnpm2nix = final.flake.inputs.pnpm2nix.packages.${prev.stdenv.hostPlatform.system};
}
