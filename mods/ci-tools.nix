{ inputs, system }:
let
  pkgs = inputs.nixpkgs.legacyPackages.${system};
  finalOverlay = import ./final.nix pkgs pkgs;
  inherit (import ./hax.nix pkgs pkgs) hax;
  mkG7cBinaryRelease = pkgs.callPackage ./mk-g7c-binary-release.nix { };
  jix = pkgs.callPackage ../pkgs/cli/jix-static.nix { inherit mkG7cBinaryRelease; };
  flake = { inherit inputs; };
  updatePkgs = pkgs // {
    inherit flake jix;
    inherit (finalOverlay) _nix;
    inherit (import inputs.pog { inherit pkgs system; }) _ pog;
  };
  nixPog = import ./pog/nix.nix updatePkgs pkgs;
  scriptPkgs = pkgs // {
    inherit hax jix;
    inherit (finalOverlay) vale-ci;
    inherit (nixPog) nixcache;
  };
in
{
  inherit ((import ../scripts.nix scriptPkgs pkgs).scripts)
    check_doc_links
    check_readme_index
    check_vale
    ci_cache
    ;
  inherit jix;
  inherit (nixPog) nupdate;
  inherit (pkgs) skopeo;
}
