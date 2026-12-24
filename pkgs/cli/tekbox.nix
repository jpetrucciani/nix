# [tekbox](https://github.com/jpetrucciani/tekbox) is a 130-applet static Unix toolkit and injectable POSIX shell
# written in Tektite (`.tek`), shipping shell completions, a roff manpage, isolated symlinks in
# `$out/libexec/tekbox/bin`, and a `passthru.withApplets` derivation exposing all 130 symlinks in `bin/`.
{ lib
, stdenv
, buildTektite
, fetchFromGitHub
, installShellFiles
, nix-update-script
, runCommandLocal
}:
let
  version = "0.2.1";
  canExecute = stdenv.buildPlatform.canExecute stdenv.hostPlatform;

  pkg = buildTektite {
    pname = "tekbox";
    inherit version;

    src = fetchFromGitHub {
      owner = "jpetrucciani";
      repo = "tekbox";
      tag = "v${version}";
      hash = "sha256-lE4CzFMDhhaZlSOxSbynj6wXIudOdYql0vjjtdsGLH4=";
    };

    bin = "tekbox";
    nativeBuildInputs = [ installShellFiles ];

    # Tektite 0.2.1 compiles the networking tests without main.tek's imports.
    postPatch = ''
      sed -i '1iimport native_proc' src/native_net.tek
      sed -i '1iimport native_sys\nimport native_more' src/native_proc.tek
    '';

    postInstall =
      lib.optionalString canExecute ''
        installShellCompletion --cmd tekbox \
          --bash <("$out/bin/tekbox" --completions bash) \
          --fish <("$out/bin/tekbox" --completions fish) \
          --zsh <("$out/bin/tekbox" --completions zsh)

        "$out/bin/tekbox" --manpage > "$TMPDIR/tekbox.1"
        installManPage "$TMPDIR/tekbox.1"

        mkdir -p "$out/libexec/tekbox/bin"
        while IFS= read -r applet; do
          [ -n "$applet" ] || continue
          ln -s ../../../bin/tekbox "$out/libexec/tekbox/bin/$applet"
        done < <("$out/bin/tekbox" --list)
      ''
      + ''
        for doc in LICENSE README.md DOCS.md CHANGELOG.md; do
          if [ -f "$doc" ]; then
            install -Dm644 "$doc" "$out/share/doc/tekbox/$doc"
          fi
        done
      '';

    doInstallCheck = canExecute;
    installCheckPhase = ''
      runHook preInstallCheck
      "$out/bin/tekbox" --version | grep -F "${version}"
      "$out/bin/tekbox" ls --version | grep -F "ls (tekbox ${version})"
      "$out/libexec/tekbox/bin/ls" --version | grep -F "ls (tekbox ${version})"
      test "$("$out/bin/tekbox" --list | wc -l | tr -d ' ')" -eq 130
      test "$(find "$out/libexec/tekbox/bin" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')" -eq 130
      test -s "$out/share/bash-completion/completions/tekbox.bash"
      test -s "$out/share/fish/vendor_completions.d/tekbox.fish"
      test -s "$out/share/zsh/site-functions/_tekbox"
      test -s "$out/share/man/man1/tekbox.1.gz"
      runHook postInstallCheck
    '';

    passthru = {
      updateScript = nix-update-script { };

      # Low-priority derivation exposing `tekbox` plus all 130 BusyBox-style applet symlinks
      # directly in `bin/` (intended for `FROM scratch` containers, rescue images, or `nix shell`).
      withApplets = runCommandLocal "tekbox-with-applets-${version}"
        {
          meta = pkg.meta // {
            description = "${pkg.meta.description} (with all 130 applet symlinks in bin/)";
            priority = 10;
          };
        }
        ''
          mkdir -p "$out/bin"
          ln -s "${pkg}/bin/tekbox" "$out/bin/tekbox"
          for link in "${pkg}"/libexec/tekbox/bin/*; do
            ln -s "${pkg}/bin/tekbox" "$out/bin/$(basename "$link")"
          done
          if [ -d "${pkg}/share" ]; then
            ln -s "${pkg}/share" "$out/share"
          fi
        '';
    };

    meta = {
      description = "130-applet static Unix toolkit and injectable POSIX shell written in Tektite";
      homepage = "https://github.com/jpetrucciani/tekbox";
      changelog = "https://github.com/jpetrucciani/tekbox/blob/v${version}/CHANGELOG.md";
      license = lib.licenses.mit;
      maintainers = with lib.maintainers; [ jpetrucciani ];
      mainProgram = "tekbox";
    };
  };
in
pkg
