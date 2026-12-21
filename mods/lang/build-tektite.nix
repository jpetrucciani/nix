# First-class Nix builder (`buildTektite`) for Tektite packages and workspaces.
# Resolves locked git dependencies from `tektite.lock` without IFD when `lockFile` is
# passed (or when `src` is a local path), and enforces capability ceilings at eval time.
{ lib
, stdenv
, pkgsStatic
, tektite
, fetchgit
}:

{ pname
, version
, src
, lockFile ? null
, bin ? null
, bins ? null
, target ? null
, static ? stdenv.hostPlatform.isLinux
, standalone ? false
, doCheck ? true
, allowCapabilities ? [ ]
, extraBuildArgs ? [ ]
, extraCheckArgs ? [ ]
, nativeBuildInputs ? [ ]
, buildInputs ? [ ]
, meta ? { }
, ...
}@args:
let
  inherit (stdenv.hostPlatform) isAarch64 isLinux;
  # Preserve `pname`, `version`, and `src` in `passthroughArgs` so Nix keeps their
  # caller attribute positions (`unsafeGetAttrPos` / `meta.position`) for `nix-update`.
  passthroughArgs = removeAttrs args [
    "lockFile"
    "bin"
    "bins"
    "target"
    "static"
    "standalone"
    "allowCapabilities"
    "extraBuildArgs"
    "extraCheckArgs"
    "nativeBuildInputs"
    "meta"
  ];
  resolvedLockPath =
    if lockFile != null then lockFile
    else if builtins.isPath src && builtins.pathExists (src + "/tektite.lock") then src + "/tektite.lock"
    else null;
  lock =
    if resolvedLockPath != null
    then builtins.fromTOML (builtins.readFile resolvedLockPath)
    else { package = [ ]; };
  lockedPackages = lock.package or [ ];

  # Enforce capability ceilings at Nix evaluation time against `allowCapabilities`.
  disallowedCaps = lib.flatten (builtins.map
    (pkg:
      builtins.map
        (cap: "${pkg.name}:${cap}")
        (builtins.filter (cap: !(builtins.elem cap allowCapabilities)) (pkg.capabilities or [ ]))
    )
    lockedPackages);
  checkedPackages =
    assert lib.assertMsg (disallowedCaps == [ ])
      "buildTektite(${pname}-${version}): locked dependencies require ungranted capabilities: ${lib.concatStringsSep ", " disallowedCaps} (grant via allowCapabilities)";
    lockedPackages;

  gitPackages = builtins.filter
    (pkg: lib.hasPrefix "git+" (pkg.source or ""))
    checkedPackages;
  extractRev = srcStr:
    let
      parts = lib.splitString "rev=" srcStr;
      after = if builtins.length parts > 1 then builtins.elemAt parts 1 else "";
    in
    builtins.head (lib.splitString "&" after);
  depFlags = builtins.map
    (pkg:
      let
        nixHash = pkg.nix_hash or pkg.hash;
        fetched =
          assert lib.assertMsg (lib.hasPrefix "sha256-" nixHash)
            "buildTektite(${pname}-${version}): locked git dependency `${pkg.name}` is missing a `sha256-...` Nix NAR hash (`nix_hash`); re-run `tektite add` without `--no-fetch`";
          fetchgit {
            url = lib.removePrefix "git+" (builtins.head (lib.splitString "?" pkg.source));
            rev = extractRev pkg.source;
            hash = nixHash;
          };
      in
      "--dep ${lib.escapeShellArg "${pkg.name}=${fetched}"}"
    )
    gitPackages;

  binList =
    if bins != null then bins
    else if bin != null then [ bin ]
    else [ ];
  targetFlag = lib.optionalString (target != null) "--target=${lib.escapeShellArg target}";
  staticFlag = lib.optionalString (static && !standalone) "--static";
  standaloneFlag = lib.optionalString standalone "--standalone";
  depFlagsStr = lib.concatStringsSep " " depFlags;
  extraBuildStr = lib.concatStringsSep " " (builtins.map lib.escapeShellArg extraBuildArgs);
  extraCheckStr = lib.concatStringsSep " " (builtins.map lib.escapeShellArg extraCheckArgs);
  buildCmds =
    if binList == [ ] then
      ''tektite build --release ${standaloneFlag} ${targetFlag} ${staticFlag} ${depFlagsStr} ${extraBuildStr}''
    else
      lib.concatMapStringsSep "\n"
        (b: ''tektite build --release --bin ${lib.escapeShellArg b} ${standaloneFlag} ${targetFlag} ${staticFlag} ${depFlagsStr} ${extraBuildStr}'')
        binList;

  # On Linux, the packaged `tektite` toolchain ships musl runtime archives; pair it with
  # `pkgsStatic.stdenv.cc` so release builds link cleanly into 100% static musl binaries.
  useLinuxMuslCc = isLinux && !standalone && target == null;
  muslCcEnv = lib.optionalAttrs useLinuxMuslCc (
    let
      ccPath = "${pkgsStatic.stdenv.cc}/bin/${pkgsStatic.stdenv.cc.targetPrefix}cc";
      envName =
        if isAarch64
        then "TEKTITE_CC_AARCH64_UNKNOWN_LINUX_MUSL"
        else "TEKTITE_CC_X86_64_UNKNOWN_LINUX_MUSL";
    in
    { ${envName} = ccPath; }
  );
in
stdenv.mkDerivation ({
  inherit doCheck buildInputs;
} // passthroughArgs // muslCcEnv // {
  nativeBuildInputs = [ tektite ]
    ++ lib.optionals useLinuxMuslCc [ pkgsStatic.stdenv.cc ]
    ++ nativeBuildInputs;

  TEKTITE_OFFLINE = "1";
  TEKTITE_CPU = "generic";

  checkPhase = passthroughArgs.checkPhase or ''
    runHook preCheck
    export TEKTITE_CACHE_DIR="$TMPDIR/tektite-cache"
    tektite test . ${depFlagsStr} ${extraCheckStr}
    runHook postCheck
  '';

  buildPhase = passthroughArgs.buildPhase or ''
    runHook preBuild
    export TEKTITE_CACHE_DIR="$TMPDIR/tektite-cache"
    ${buildCmds}
    runHook postBuild
  '';

  installPhase = passthroughArgs.installPhase or ''
    runHook preInstall
    mkdir -p "$out/bin"
    for f in target/release/*; do
      if [ -f "$f" ] && [ -x "$f" ]; then
        cp "$f" "$out/bin/"
      fi
    done
    runHook postInstall
  '';

  meta =
    (lib.optionalAttrs (bin != null) { mainProgram = bin; })
      // { inherit (tektite.meta) platforms; }
      // meta;
})
