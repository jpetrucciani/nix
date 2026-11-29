{ inputs, system }:
let
  pkgs = inputs.nixpkgs.legacyPackages.${system};
  finalOverlay = import ./final.nix pkgs pkgs;
  inherit (import ./hax.nix pkgs pkgs) hax;
  flake = { inherit inputs; };
  updatePkgs = pkgs // {
    inherit flake;
    inherit (finalOverlay) _nix;
    inherit (import inputs.pog { inherit pkgs system; }) _ pog;
  };
  nixPog = import ./pog/nix.nix updatePkgs pkgs;
  scriptPkgs = pkgs // {
    inherit hax;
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
  inherit (nixPog) nupdate;
  inherit (pkgs) skopeo;
  iets = import ../pkgs/cli/iets.nix { inherit flake; inherit (pkgs) stdenv; };
}
