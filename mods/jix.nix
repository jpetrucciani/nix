# Native `builtins.jix.*` acceleration overlay with safe upstream Nix fallbacks.
#
# Include in `~/cfg/overlays.nix` (e.g. right after `(import ./mods/hax.nix)`):
#   (import ./mods/jix.nix)
#
# Exposes `pkgs.jixLib` (works under both `jix` and upstream `nix`) and
# transparently accelerates `pkgs.lib.recursiveUpdate` and `pkgs.lib.generators.toTOML`
# when evaluating with `jix`.
final: prev:
let
  jix = builtins.jix or { };
  hasJix = builtins ? jix;
  inherit (prev) lib;

  # Pure-Nix fallbacks (used automatically when evaluating with upstream `nix`)
  fallbackToYAML = lib.generators.toYAML { };
  fallbackToYAMLDoc = x: "---\n${fallbackToYAML x}\n";
  fallbackToYAMLDocs = xs:
    lib.concatStringsSep "\n" (map fallbackToYAMLDoc xs);

  fallbackToTOML =
    let
      esc = builtins.toJSON;
      bareKey = k: builtins.match "[A-Za-z0-9_-]+" k != null;
      fmtKey = k: if bareKey k then k else esc k;
      fmtVal = v:
        if builtins.isBool v then (if v then "true" else "false")
        else if builtins.isInt v || builtins.isFloat v then toString v
        else if builtins.isString v then esc v
        else if builtins.isList v then "[ ${lib.concatStringsSep ", " (map fmtVal v)} ]"
        else if builtins.isAttrs v then
          "{ ${lib.concatStringsSep ", " (map (k: "${fmtKey k} = ${fmtVal v.${k}}") (builtins.attrNames v))} }"
        else throw "toTOML: unsupported value";
      emitTable = path: attrs:
        let
          names = builtins.attrNames attrs;
          scalars = builtins.filter (k: !builtins.isAttrs attrs.${k}) names;
          tables = builtins.filter (k: builtins.isAttrs attrs.${k}) names;
          hdr = if path == [ ] then "" else "[${lib.concatStringsSep "." (map fmtKey path)}]\n";
          kvLines = map (k: "${fmtKey k} = ${fmtVal attrs.${k}}\n") scalars;
          subTables = map (k: emitTable (path ++ [ k ]) attrs.${k}) tables;
        in
        (if hdr != "" && (kvLines != [ ] || tables == [ ]) then hdr else "")
        + lib.concatStrings kvLines
        + lib.concatStringsSep "\n" (builtins.filter (s: s != "") subTables);
    in
    if prev ? _std && prev._std ? serde && prev._std.serde ? toTOML then
      prev._std.serde.toTOML
    else
      emitTable [ ];

  fallbackToINI = lib.generators.toINI { };

  fallbackFromCSVRows = s:
    let
      lines = builtins.filter (l: l != "") (lib.splitString "\n" (lib.strings.trim s));
    in
    map (lib.splitString ",") lines;

  fallbackFromCSV = s:
    let
      rows = fallbackFromCSVRows s;
      hdr = builtins.head rows;
      body = builtins.tail rows;
      zipRow = row:
        builtins.listToAttrs (
          lib.zipListsWith (name: value: { inherit name value; }) hdr row
        );
    in
    if rows == [ ] then [ ] else map zipRow body;

  fallbackToCSV = rows:
    if rows == [ ] then ""
    else if builtins.isAttrs (builtins.head rows) then
      let
        cols = lib.unique (builtins.concatLists (map builtins.attrNames rows));
        hdr = lib.concatStringsSep "," cols;
        body = map (r: lib.concatStringsSep "," (map (c: toString (r.${c} or "")) cols)) rows;
      in
      lib.concatStringsSep "\n" ([ hdr ] ++ body) + "\n"
    else
      lib.concatStringsSep "\n" (map (r: lib.concatStringsSep "," (map toString r)) rows) + "\n";

  jixLib = {
    inherit hasJix;
    version = jix.version or null;

    # YAML (single-doc & multi-doc Kubernetes streams)
    toYAML = jix.toYAML or fallbackToYAML;
    toYAMLDoc = jix.toYAMLDoc or fallbackToYAMLDoc;
    toYAMLDocs = jix.toYAMLDocs or fallbackToYAMLDocs;
    fromYAML = jix.fromYAML or (_: throw "jixLib.fromYAML requires jix");
    fromYAMLDocs = jix.fromYAMLDocs or (_: throw "jixLib.fromYAMLDocs requires jix");

    # TOML, JSON, INI, .env, CSV
    fromTOML = jix.fromTOML or builtins.fromTOML;
    toTOML = jix.toTOML or fallbackToTOML;
    toJSONPretty = jix.toJSONPretty or builtins.toJSON;
    toINI = jix.toINI or fallbackToINI;
    fromINI = jix.fromINI or (_: throw "jixLib.fromINI requires jix");
    fromEnv = jix.fromEnv or (_: throw "jixLib.fromEnv requires jix");
    fromCSV = jix.fromCSV or fallbackFromCSV;
    fromCSVRows = jix.fromCSVRows or fallbackFromCSVRows;
    toCSV = jix.toCSV or fallbackToCSV;

    # Encodings & utilities
    toBase64 = jix.toBase64 or (_: throw "jixLib.toBase64 requires jix");
    fromBase64 = jix.fromBase64 or (_: throw "jixLib.fromBase64 requires jix");
    toHex = jix.toHex or (_: throw "jixLib.toHex requires jix");
    fromHex = jix.fromHex or (_: throw "jixLib.fromHex requires jix");
    urlEncode = jix.urlEncode or (_: throw "jixLib.urlEncode requires jix");
    urlDecode = jix.urlDecode or (_: throw "jixLib.urlDecode requires jix");
    deepMerge = jix.deepMerge or lib.recursiveUpdate;
    globMatch = jix.globMatch or (_: _: throw "jixLib.globMatch requires jix");
  };
in
{
  inherit jixLib;

  # Transparently accelerate `pkgs.lib` helpers when running under `jix`
  # (complete no-op under upstream `nix`, preserving exact compatibility)
  lib =
    if hasJix then
      prev.lib.extend
        (_lfinal: lprev: {
          recursiveUpdate = jix.deepMerge or lprev.recursiveUpdate;
          generators = lprev.generators // {
            toTOML = opts: val:
              if opts == { } && jix ? toTOML then jix.toTOML val
              else lprev.generators.toTOML opts val;
          };
        })
    else
      prev.lib;
}
