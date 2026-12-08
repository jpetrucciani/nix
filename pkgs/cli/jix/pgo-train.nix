# Self-contained pure-Nix PGO training workload for jix.
# Exercises fixed-point evaluation, attrset merging, formal argument defaults,
# string interpolation, hashing, sorting, strict folds, regex matching, and JSON.
let
  fix = f: let x = f x; in x;

  recursiveUpdate = lhs: rhs:
    let
      f = attrPath:
        builtins.zipAttrsWith (n: values:
          if builtins.length values == 1 then builtins.head values
          else if builtins.all builtins.isAttrs values then f (attrPath ++ [ n ]) values
          else builtins.elemAt values (builtins.length values - 1)
        );
    in
    f [ ] [ lhs rhs ];

  mkOption =
    { type ? "string"
    , default ? null
    , description ? ""
    , internal ? false
    , visible ? true
    , readOnly ? false
    , apply ? (x: x)
    , ...
    }@args: {
      inherit type default description internal visible readOnly apply;
      _type = "option";
      extraCount = builtins.length (builtins.attrNames args);
    };

  evalModule =
    { name
    , enable ? true
    , priority ? 100
    , tags ? [ "core" ]
    , settings ? { }
    , extraFlags ? [ ]
    , prefix ? "/nix/store"
    , version ? "1.0.0"
    , description ? "module-${name}"
    , strict ? false
    , ...
    }@args:
    {
      inherit name enable priority version description strict;
      slug = "${name}-${version}";
      path = "${prefix}/${name}-${version}";
    } // settings // {
      tagLine = builtins.concatStringsSep "," (tags ++ extraFlags);
      argKeys = builtins.length (builtins.attrNames args);
    };

  indices = builtins.genList (i: i) 400;

  rawAttrs = builtins.listToAttrs (map
    (i:
      let
        k = "mod_${toString i}";
        modVal = evalModule {
          name = k;
          enable = (i - (i / 2) * 2) == 0;
          priority = (i * 37 + 13) - ((i * 37 + 13) / 97) * 97;
          tags = [ "t${toString (i - (i / 5) * 5)}" "tier-${toString (i / 50)}" ];
          settings = {
            nested = {
              a = i * 3;
              b = "val-${toString i}";
              c = { deep = i + 1; };
            };
            opt = mkOption {
              type = "int";
              default = i;
              description = "Option for ${k}";
            };
          };
          extraFlags = if i > 200 then [ "opt-in" "v2" ] else [ "legacy" ];
          version = "0.${toString (i / 10)}.${toString (i - (i / 10) * 10)}";
          extraUnused = i * 7;
        };
      in
      { name = k; value = modVal; }
    )
    indices);

  mapped = builtins.mapAttrs
    (n: v:
      recursiveUpdate v {
        nested = {
          b = builtins.replaceStrings [ "-" ] [ "_" ] v.nested.b;
          d = builtins.stringLength v.path;
        };
        hash = builtins.substring 0 12 (builtins.hashString "sha256" "${n}:${v.tagLine}:${v.path}");
      }
    )
    rawAttrs;

  vals = builtins.attrValues mapped;
  sorted = builtins.sort
    (a: b:
      if a.priority != b.priority then a.priority < b.priority else a.name < b.name
    )
    vals;

  merged = builtins.foldl' (acc: item: acc // { ${item.name} = item.hash; }) { } sorted;

  stats = builtins.foldl'
    (acc: item:
      let
        count = acc.count + 1;
        enabled = acc.enabled + (if item.enable then 1 else 0);
        sum = acc.sum + item.priority + item.nested.a + item.nested.d;
      in
      builtins.seq count (builtins.seq enabled (builtins.seq sum {
        inherit count enabled sum;
      }))
    )
    { count = 0; enabled = 0; sum = 0; }
    sorted;

  pkgsScope = fix (self: {
    base = 42;
    derived = builtins.foldl' (a: b: a + b) self.base (builtins.genList (i: i * 2) 200);
    labels = builtins.concatStringsSep ";" (
      builtins.filter (s: builtins.match ".*_[0-9]+" s != null)
        (builtins.attrNames merged)
    );
    jsonLen = builtins.stringLength (builtins.toJSON (builtins.mapAttrs (_: v: v.slug) mapped));
  });
in
builtins.fromJSON (builtins.toJSON {
  inherit (stats) count enabled sum;
  inherit (pkgsScope) derived jsonLen;
  labelCount = builtins.length (builtins.filter builtins.isString (builtins.split ";" pkgsScope.labels));
  topName = (builtins.head sorted).name;
})
