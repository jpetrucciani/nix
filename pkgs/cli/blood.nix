# [blood](https://github.com/anomalyco/blood) is a store-backed, zero-GC systems programming language
# compiler with algebraic effects, linear ownership, and bundled stdlib store.
{ lib
, stdenvNoCC
, fetchurl
, fetchFromGitHub
, autoPatchelfHook
, makeWrapper
, clang
, lld
, apple-sdk_15
, darwinMinVersionHook
, mkGitHubReleaseUpdater
}:
let
  release = lib.importJSON ./blood.json;
  inherit (stdenvNoCC.hostPlatform) isDarwin isLinux system;
  canExecute = stdenvNoCC.buildPlatform.canExecute stdenvNoCC.hostPlatform;
  artifact = release.artifacts.${system} or (throw "blood: unsupported system ${system}");
  inherit (release) version;
  # Keep Darwin links going through the Nix Clang wrapper so it supplies SDK and linker flags.
  linkerArgs =
    if isDarwin then "--set-default BLOOD_DIRECT_LD 0"
    else ''--suffix PATH : "${lib.makeBinPath [ lld ]}"'';
  # On Linux, blood seals std-store/sysroot.k2 to the exact BLAKE3 hash of its own ELF binary.
  # Patching the ELF interpreter invalidates the shipped std-store, so we reseal std-store with
  # the patched compiler from the matching tagged source checkout.
  # Seal with one worker because the serialized query proofs depend on BLOOD_JOBS.
  sourceSrc = fetchFromGitHub {
    owner = "anomalyco";
    repo = "blood";
    tag = "v${version}";
    hash = release.source.sha256;
  };
in
stdenvNoCC.mkDerivation {
  pname = "blood";
  inherit version;

  src = fetchurl {
    url = "https://github.com/anomalyco/blood/releases/download/v${version}/${artifact.name}";
    inherit (artifact) sha256;
  };

  strictDeps = true;
  sourceRoot = ".";
  nativeBuildInputs = [ makeWrapper ]
    ++ lib.optionals isLinux [ autoPatchelfHook ]
    ++ lib.optionals (isLinux && canExecute) [ clang lld ];
  # Match the macOS deployment target of the shipped compiler and std-store archives.
  buildInputs = lib.optionals isDarwin [
    apple-sdk_15
    (darwinMinVersionHook "15.0")
  ];
  dontConfigure = true;
  dontBuild = true;
  # Preserve Apple Silicon code signature on macOS.
  # On Linux, patch blood/blood-dev explicitly before sealing std-store and prevent fixupPhase
  # from modifying blood or std-store/k2-std/.../libblood_rt_dev-*.so afterward.
  dontFixup = isDarwin;
  dontPatchELF = isLinux;
  dontAutoPatchelf = isLinux;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin" "$out/libexec/blood" "$out/share/doc/blood"
    install -Dm755 blood "$out/libexec/blood/blood"
    install -Dm755 blood-dev "$out/libexec/blood/blood-dev"
    if [ -d share ]; then
      cp -r share "$out/libexec/blood/share"
    fi
    for doc in LICENSE README.md THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt; do
      if [ -f "$doc" ]; then
        install -Dm644 "$doc" "$out/share/doc/blood/$doc"
      fi
    done
  '' + (if isLinux && canExecute then ''
    autoPatchelf -- "$out/libexec/blood/blood" "$out/libexec/blood/blood-dev"
    mkdir -p "$TMPDIR/blood-home" "$TMPDIR/blood-tmp"
    (
      cd "${sourceSrc}"
      HOME="$TMPDIR/blood-home" \
      TMPDIR="$TMPDIR/blood-tmp" \
      BLOOD_JOBS=1 \
      BLOOD_CC="${lib.getExe clang}" \
        "$out/libexec/blood/blood" build --std-store "$out/libexec/blood/std-store"
    )
  '' else ''
    ${lib.optionalString isLinux ''autoPatchelf -- "$out/libexec/blood/blood" "$out/libexec/blood/blood-dev"''}
    cp -r std-store "$out/libexec/blood/std-store"
  '') + ''
    makeWrapper "$out/libexec/blood/blood" "$out/bin/blood" \
      --set-default BLOOD_CC "${lib.getExe clang}" \
      ${linkerArgs}
    makeWrapper "$out/libexec/blood/blood-dev" "$out/bin/blood-dev" \
      --set-default BLOOD_CC "${lib.getExe clang}" \
      ${linkerArgs}
    runHook postInstall
  '';

  doInstallCheck = canExecute;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/blood-check-home"
    mkdir -p "$HOME"
    "$out/bin/blood" --version | grep -F "${version}"
    "$out/bin/blood-dev" --version
    work="$TMPDIR/blood-smoke"
    mkdir -p "$work"
    (
      cd "$work"
      "$out/bin/blood" new smoke
      cd smoke
      "$out/bin/blood" check
      "$out/bin/blood" test
      "$out/bin/blood" build --dev -o "$work/smoke_dev"
      test "$("$work/smoke_dev")" = "hello from smoke"
      "$out/bin/blood" build --release -o "$work/smoke_bin"
      test "$("$work/smoke_bin")" = "hello from smoke"
    )
    runHook postInstallCheck
  '';

  passthru.updateScript = mkGitHubReleaseUpdater {
    pname = "blood";
    owner = "anomalyco";
    repo = "blood";
    dataFile = "pkgs/cli/blood.json";
    includeSource = true;
    assets = {
      aarch64-darwin = "blood-{version}-macos-arm64.tar.gz";
      aarch64-linux = "blood-{version}-linux-arm64.tar.gz";
      x86_64-linux = "blood-{version}-linux-x86_64.tar.gz";
    };
  };

  meta = {
    description = "Store-backed, zero-GC systems programming language compiler with algebraic effects";
    homepage = "https://github.com/anomalyco/blood";
    changelog = "https://github.com/anomalyco/blood/releases/tag/v${version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "blood";
    platforms = builtins.attrNames release.artifacts;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
