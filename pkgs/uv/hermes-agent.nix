# [hermes-agent](https://github.com/NousResearch/hermes-agent) is a self-improving AI agent CLI
{ stdenv
, lib
, python314
, rsync
, makeWrapper
, ffmpeg
, git
, libopus
, nodejs_22
, nodejs_26
, pnpm
, fetchPnpmDeps
, pnpmConfigHook
, ripgrep
, uv-nix
}:
let
  name = "hermes-agent";
  version = "1.0.0";

  src = uv-nix.fetchGitHubWorkspace {
    owner = "NousResearch";
    repo = name;
    rev = "refs/tags/v${version}";
    hash = "sha256-DAvIGKmC5QLYesRq8jNy/gkuBkl+O+XkZoCOc0BXlRo=";
  };

  uvEnv = uv-nix.mkEnv {
    inherit name;
    gitignore = false;
    python = python314;
    workspaceRoot = src;
    # Add common backends to upstream's runtime extras without pulling every opt-in stack and dev tools.
    _deps = { hermes-agent = [ "all" "messaging" "ddgs" "edge-tts" ]; };
    pyprojectOverrides = _: prev: {
      hermes-agent = prev.hermes-agent.overrideAttrs (_: {
        HERMES_NIX_BUILD = "1";
      });
    };
  };

  # PM workers must use their own locked dependencies, independently of the app environment.
  pmRuntime = (uv-nix.mkEnv {
    name = "hermes-pm-runtime";
    gitignore = false;
    python = python314;
    workspaceRoot = "${src}/pm";
    _deps = { hermes-pm-runtime = [ ]; };
  }).overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      printf '%s\n' ${lib.escapeShellArg (builtins.toJSON {
        python = "${python314}/bin/python3";
        sitePackages = site;
      })} > "$out/pm-runtime.json"
    '';
  });

  hermesDataDirs = [
    "skills"
    "optional-skills"
    "locales"
    "plugin-catalog"
  ];

  hermesSupportFiles = [
    ".env.example"
    "cli-config.yaml.example"
    "pyproject.toml"
    "uv.lock"
  ];

  installStamp = builtins.toJSON {
    schemaVersion = 2;
    commit = "2e0157dd930767521e3f9ed1a7f61a7b59a0576d";
    baseVersion = version;
    displayVersion = version;
    distance = 0;
    source = "nix";
    distribution = "nix";
    pmRuntime = toString pmRuntime;
    pythonPath = [ "@HERMES_SITE_PACKAGES@" ];
    updateMechanism = "external";
    payload = "bootstrap";
    tag = "v${version}";
    dirty = false;
  };

  site = python314.sitePackages;
  opusLibPath = "${lib.getLib libopus}/lib/libopus${stdenv.hostPlatform.extensions.sharedLibrary}";

  runtimePath = lib.makeBinPath [
    ffmpeg
    git
    nodejs_22
    ripgrep
  ];
  runtimeLibraryPath = lib.makeLibraryPath [ libopus ];

  webappDist = stdenv.mkDerivation (finalAttrs: {
    pname = "hermes-agent-webapp";
    inherit version src;

    pnpmWorkspaces = [ "{./apps/desktop}..." ];

    pnpmDeps = fetchPnpmDeps {
      inherit (finalAttrs) pname version src pnpmWorkspaces;
      inherit pnpm;
      fetcherVersion = 5;
      prePnpmInstall = ''
        export NIX_NPM_REGISTRY=''${NIX_NPM_REGISTRY:-https://registry.npmjs.org/}
        export PATH=${nodejs_26}/bin:$PATH
      '';
      hash = "sha256-NNBUCpLmbqEO+18Q2MIepELepAM8U4G2WuR90md4jZ0=";
    };

    ELECTRON_SKIP_BINARY_DOWNLOAD = 1;

    nativeBuildInputs = [
      nodejs_26
      pnpm
      pnpmConfigHook
    ];

    buildPhase = ''
      runHook preBuild
      node --input-type=module -e '
        import { buildWebapp } from "./scripts/build/webapp.mjs"
        await buildWebapp({ source: process.cwd(), workspace: process.cwd(), out: `''${process.env.TMPDIR}/webapp-product` })
      '
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -r "$TMPDIR/webapp-product/." "$out/"
      test -s "$out/index.html"
      runHook postInstall
    '';
  });
in
stdenv.mkDerivation {
  inherit version src;
  pname = name;

  nativeBuildInputs = [
    makeWrapper
    rsync
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    ${rsync}/bin/rsync -a --exclude='bin/' ${uvEnv}/ $out
    find $out/${site} -type d -exec chmod u+w '{}' +

    copy_source_dir() {
      local src_path="$1"
      local name
      name="$(basename "$src_path")"
      rm -rf "$out/${site}/$name"
      cp -r "$src_path" "$out/${site}/$name"
      find "$out/${site}/$name" -type d -exec chmod u+w '{}' +
    }

    for packagePath in ${src}/*; do
      packageName="$(basename "$packagePath")"
      case "$packageName" in
        tests|evals) continue ;;
      esac
      if [ -d "$packagePath" ] && [ -e "$packagePath/__init__.py" ]; then
        copy_source_dir "$packagePath"
      fi
    done

    for modulePath in ${src}/*.py; do
      moduleName="$(basename "$modulePath")"
      [ "$moduleName" = "setup.py" ] && continue
      rm -f "$out/${site}/$moduleName"
      install -Dm644 "$modulePath" "$out/${site}/$moduleName"
    done

    for dataDir in ${lib.escapeShellArgs hermesDataDirs}; do
      if [ -d "${src}/$dataDir" ]; then
        copy_source_dir "${src}/$dataDir"
      fi
    done

    for supportFile in ${lib.escapeShellArgs hermesSupportFiles}; do
      if [ -f "${src}/$supportFile" ]; then
        rm -f "$out/${site}/$supportFile"
        install -Dm644 "${src}/$supportFile" "$out/${site}/$supportFile"
      fi
    done

    chmod u+w "$out/${site}/plugins/platforms/discord/adapter_opus.py"
    substituteInPlace "$out/${site}/plugins/platforms/discord/adapter_opus.py" \
      --replace-fail \
      '        opus_path = ctypes.util.find_library("opus")' \
      '        opus_path = os.environ.get("HERMES_OPUS_LIBRARY") or ctypes.util.find_library("opus")'
    printf '%s\n' ${lib.escapeShellArg installStamp} > "$out/${site}/install-stamp.json"
    substituteInPlace "$out/${site}/install-stamp.json" \
      --replace-fail '@HERMES_SITE_PACKAGES@' "$out/${site}"
    for binName in hermes hermes-agent hermes-acp; do
      cp "${uvEnv}/bin/$binName" "$out/bin/$binName"
      wrapProgram "$out/bin/$binName" \
        --prefix PATH : ${runtimePath} \
        --prefix LD_LIBRARY_PATH : ${runtimeLibraryPath} \
        --set-default HERMES_BIN "$out/bin/hermes" \
        --set-default HERMES_NODE "${nodejs_22}/bin/node" \
        --set-default HERMES_BUNDLED_SKILLS "$out/${site}/skills" \
        --set-default HERMES_OPTIONAL_SKILLS "$out/${site}/optional-skills" \
        --set-default HERMES_BUNDLED_PLUGINS "$out/${site}/plugins" \
        --set-default HERMES_BUNDLED_LOCALES "$out/${site}/locales" \
        --set-default HERMES_OPUS_LIBRARY ${opusLibPath} \
        --set-default HERMES_WEBAPP_DIST "${webappDist}" \
        --prefix PYTHONPATH : $out/${site}
    done
    runHook postInstall
  '';

  doInstallCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/hermes-install-check"
    export HERMES_HOME="$HOME/.hermes"
    mkdir -p "$HOME"
    $out/bin/hermes --version
    $out/bin/hermes pm status
    $out/bin/hermes-acp --check
    runHook postInstallCheck
  '';

  passthru.webapp = webappDist;

  meta = {
    changelog = "https://github.com/NousResearch/hermes-agent/releases/tag/v${version}";
    description = "A self-improving AI agent CLI";
    homepage = "https://github.com/NousResearch/hermes-agent";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "hermes";
  };
}
