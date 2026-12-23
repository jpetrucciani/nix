{ codex
, fetchFromGitHub
, fetchurl
, lib
, refresh_codex_latest
, rustPlatform
, stdenv
}:
let
  version = "0.180.0";
  buildCommit = "cc8ab2ea5654c15673ca3095fee461c88429a0c3";
  v8Version = "152.2.0";
  v8ReleaseBase = "https://github.com/openai/codex/releases/download/rusty-v8-v${v8Version}";
  v8ArchiveHashes = {
    aarch64-darwin = "sha256-/qua4DhL66qZwdAAZURiydQhI9WHGFx4dqru99dv90k=";
    aarch64-linux = "sha256-EFRGSmIwBs314lriCHcAK/PtuaLC8+ZPRKhxR0KxXoc=";
    x86_64-linux = "sha256-s7SQ8qqAntp/ascn+FH7AM6DVb5ygnV3z6rCjHE3280=";
  };
  v8BindingHashes = {
    aarch64-darwin = "sha256-udVlLrylFesr9MLuSmVRslZxF7Wqcg9DDSAyYW3X47U=";
    aarch64-linux = "sha256-Pk1f7Nvg+YpgF+adfKglGad/sDLF615M2+zdPi7FGdU=";
    x86_64-linux = "sha256-Pk1f7Nvg+YpgF+adfKglGad/sDLF615M2+zdPi7FGdU=";
  };
  system = stdenv.hostPlatform.system;
  rustTarget = stdenv.hostPlatform.rust.rustcTarget;
  archiveHash = v8ArchiveHashes.${system}
    or (throw "Unsupported system for librusty_v8 ${v8Version}: ${system}");
  bindingHash = v8BindingHashes.${system}
    or (throw "Unsupported system for rusty_v8 binding ${v8Version}: ${system}");
  src = fetchFromGitHub {
    owner = "openai";
    repo = "codex";
    tag = "rust-v${version}";
    hash = "sha256-IrqQhxqJkGYSq58Ve0Tm8qFMx3lUIv/nmCOewzOuFM4=";
  };
  librustyV8 = fetchurl {
    name = "librusty_v8-${v8Version}";
    url = "${v8ReleaseBase}/librusty_v8_ptrcomp_sandbox_release_${rustTarget}.a.gz";
    hash = archiveHash;
    meta.sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
  rustyV8Binding = fetchurl {
    name = "rusty_v8_binding-${v8Version}";
    url = "${v8ReleaseBase}/src_binding_ptrcomp_sandbox_release_${rustTarget}.rs";
    hash = bindingHash;
  };
in
codex.overrideAttrs (old: {
  inherit version buildCommit src;

  patches = (old.patches or [ ]) ++ [ ./codex-nix-daemon.patch ];

  # The daemon must use this closure and leave executable updates to Nix.
  preBuild = (old.preBuild or "") + ''
    export CODEX_NIX_PACKAGE="$out"
  '';

  postPatch = ''
    substituteInPlace Cargo.toml \
      --replace-fail 'lto = "thin"' "" \
      --replace-fail 'codegen-units = 4' ""
  '';

  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit src;
    sourceRoot = "${src.name}/codex-rs";
    hash = "sha256-Es5DHPT3fowbo0voRp9+vQxUPLGrbb1qZt3cL8Y5PxM=";
  };

  env = builtins.removeAttrs (old.env or { }) [ "LK_CUSTOM_WEBRTC" ] // {
    RUSTY_V8_ARCHIVE = librustyV8;
    RUSTY_V8_SRC_BINDING_PATH = rustyV8Binding;
  };

  passthru = (old.passthru or { }) // {
    nixManagedDaemon = true;
    refreshScript = refresh_codex_latest;
    updateScript = lib.getExe refresh_codex_latest;
  };

  meta = old.meta // {
    skipBuild = true;
  };
})
