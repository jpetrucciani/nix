# this overlay injects [nix2container](https://github.com/nlewo/nix2container) into scope
final: _:
let
  inherit (final.stdenv.hostPlatform) system;
  input = final.flake.inputs.nix2container;
  inherit (input.inputs) nixpkgs;
  pkgs = nixpkgs.legacyPackages.${system};

  # The vendored file is the normalized output of this fetchpatch2 call.
  patchName = "c2254c998433cf02af60bf0292042bd80b96a77e.patch";
  fetchpatch2 = args:
    if (args.url or null) == "https://github.com/nlewo/image/commit/${patchName}" then
      builtins.path
        {
          path = ./patches/nix2container/skopeo-nix-transport.patch;
          name = patchName;
          recursive = false;
          inherit (args) sha256;
        }
    else pkgs.fetchpatch2 args;

  outputs = (import "${input}/flake.nix").outputs (input.inputs // {
    self = input;
    nixpkgs = nixpkgs // {
      legacyPackages = nixpkgs.legacyPackages // {
        ${system} = pkgs // { inherit fetchpatch2; };
      };
    };
  });
  # Work around a nix2container bug where copyToRoot rewrite regexes are built as
  # "^${p}" without escaping regex metacharacters. Store paths containing '+' or
  # '?' (e.g. nix-2.34.9+2) fail to match their own rewrite regex and remain
  # under /nix/store instead of being linked into /.
  hasRegexMeta = p: builtins.match ".*[+?].*" (toString p) != null;

  sanitizeRootPath = p:
    if hasRegexMeta p then
      let
        bn = baseNameOf (toString p);
        rawName =
          if builtins.isAttrs p && p ? name then p.name
          else builtins.substring 33 (builtins.stringLength bn) bn;
        safeName = builtins.replaceStrings [ "+" "?" ] [ "_" "_" ] rawName;
      in
      pkgs.runCommandLocal safeName { src = p; } ''
        mkdir -p "$out"
        (
          cd "$src"
          find . -mindepth 1 -type d -exec sh -c '
            out="$1"; shift
            for d; do mkdir -p "$out/$d"; done
          ' _ "$out" {} +
          find . -mindepth 1 -type l -exec sh -c '
            out="$1"; shift
            for l; do cp -P "$l" "$out/$l"; done
          ' _ "$out" {} +
          find . -mindepth 1 -type f -exec sh -c '
            src="$1"; out="$2"; shift 2
            for f; do ln -s "$src/''${f#./}" "$out/$f"; done
          ' _ "$src" "$out" {} +
        )
      ''
    else
      p;

  sanitizeArgs = args:
    let
      rawCopy = args.copyToRoot or null;
      copyList = if rawCopy == null then [ ] else pkgs.lib.toList rawCopy;
      needsFix = builtins.any hasRegexMeta copyList;
      remap = p: if builtins.elem p copyList then sanitizeRootPath p else p;
    in
    if !needsFix then args
    else
      args // {
        copyToRoot =
          if builtins.isList rawCopy then map sanitizeRootPath rawCopy
          else sanitizeRootPath rawCopy;
      } // pkgs.lib.optionalAttrs (args ? perms) {
        perms = map (perm: perm // { path = remap perm.path; }) args.perms;
      };

  n2cPkg = outputs.packages.${system};
in
{
  nix2container = n2cPkg // {
    nix2container = n2cPkg.nix2container // {
      buildLayer = args: n2cPkg.nix2container.buildLayer (sanitizeArgs args);
      buildImage = args: n2cPkg.nix2container.buildImage (sanitizeArgs args);
    };
  };
}
