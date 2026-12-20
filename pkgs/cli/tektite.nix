# [tektite](https://github.com/jpetrucciani/tektite) is the Tektite systems programming language
# compiler, standard library, and bundled cross-target runtime sysroots.
{ lib
, stdenvNoCC
, fetchurl
, installShellFiles
, mkGitHubReleaseUpdater
}:
let
  release = lib.importJSON ./tektite.json;
  inherit (stdenvNoCC.hostPlatform) isDarwin isLinux system;
  canExecute = stdenvNoCC.buildPlatform.canExecute stdenvNoCC.hostPlatform;
  artifact = release.artifacts.${system} or (throw "tektite: unsupported system ${system}");
  inherit (release) version;
in
stdenvNoCC.mkDerivation {
  pname = "tektite";
  inherit version;

  src = fetchurl {
    url = "https://github.com/jpetrucciani/tektite/releases/download/v${version}/${artifact.name}";
    inherit (artifact) sha256;
  };

  strictDeps = true;
  sourceRoot = lib.removeSuffix ".tar.gz" artifact.name;
  nativeBuildInputs = [ installShellFiles ];
  dontConfigure = true;
  dontBuild = true;
  # Preserve Apple Silicon code signature on macOS and foreign-arch staticlibs in lib/<triple>/.
  dontFixup = isDarwin;
  dontPatchELF = isLinux;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 bin/tektite "$out/bin/tektite"
    mkdir -p "$out/lib" "$out/std" "$out/share/doc/tektite"
    cp -r lib/. "$out/lib/"
    cp -r std/. "$out/std/"
    if [ -d share ]; then
      cp -r share/. "$out/share/"
    fi
    rm -f \
      "$out/share/bash-completion/completions/tektite" \
      "$out/share/bash-completion/completions/tektite.bash" \
      "$out/share/fish/vendor_completions.d/tektite.fish" \
      "$out/share/zsh/site-functions/_tektite"
  '' + (if canExecute then ''
    installShellCompletion --cmd tektite \
      --bash <("$out/bin/tektite" completions bash) \
      --fish <("$out/bin/tektite" completions fish) \
      --zsh <("$out/bin/tektite" completions zsh)
  '' else ''
    installShellCompletion --cmd tektite \
      --bash share/bash-completion/completions/tektite \
      --fish share/fish/vendor_completions.d/tektite.fish \
      --zsh share/zsh/site-functions/_tektite
  '') + ''
    for doc in LICENSE README.md CHANGELOG.md; do
      if [ -f "$doc" ]; then
        install -Dm644 "$doc" "$out/share/doc/tektite/$doc"
      fi
    done
    runHook postInstall
  '';

  doInstallCheck = canExecute;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/tektite" --version | grep -F "${version}"
    test -f "$out/lib/libtektite_runtime_core.a"
    test -d "$out/std"
    test -s "$out/share/bash-completion/completions/tektite.bash"
    test -s "$out/share/fish/vendor_completions.d/tektite.fish"
    test -s "$out/share/zsh/site-functions/_tektite"

    export TEKTITE_CACHE_DIR="$TMPDIR/tektite-cache"
    cat > "$TMPDIR/smoke.tek" <<'EOF'
    import std::math

    pub fn main() -> i64 {
        let _ = str_print("tektite-nix-ok")
        return 0
    }
    EOF
    "$out/bin/tektite" check "$TMPDIR/smoke.tek"
    "$out/bin/tektite" build --standalone --release "$TMPDIR/smoke.tek" -o "$TMPDIR/smoke_bin"
    test "$("$TMPDIR/smoke_bin")" = "tektite-nix-ok"
    runHook postInstallCheck
  '';

  passthru.updateScript = mkGitHubReleaseUpdater {
    pname = "tektite";
    owner = "jpetrucciani";
    repo = "tektite";
    dataFile = "pkgs/cli/tektite.json";
    assets = {
      aarch64-darwin = "tektite-v{version}-aarch64-apple-darwin.tar.gz";
      aarch64-linux = "tektite-v{version}-aarch64-unknown-linux-musl.tar.gz";
      x86_64-linux = "tektite-v{version}-x86_64-unknown-linux-musl.tar.gz";
    };
  };

  meta = {
    description = "Fast, memory-safe systems language compiler with static cross-compilation and zero-copy Python abi3 extensions";
    homepage = "https://tektite.gemologic.dev";
    changelog = "https://github.com/jpetrucciani/tektite/blob/v${version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "tektite";
    platforms = builtins.attrNames release.artifacts;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
