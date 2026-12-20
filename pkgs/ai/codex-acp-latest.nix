{ buildNpmPackage
, codex-latest
, fetchFromGitHub
, git
, jq
, lib
, makeBinaryWrapper
, runCommand
, stdenv
, versionCheckHook
, writableTmpDirAsHomeHook
}:
buildNpmPackage (finalAttrs: {
  pname = "codex-acp";
  version = "2.16.1";

  src = fetchFromGitHub {
    owner = "agentclientprotocol";
    repo = "codex-acp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-IOLXnXv6hpwXykY0aVdMEUZykaMUgTKtkP0+Md58wxY=";
  };

  npmDepsHash = "sha256-peBRlTNhDgoioSaTMyTkpOpI1pEvKRgSLjpYg4Z4upI=";

  nativeBuildInputs = [ makeBinaryWrapper ];

  env.CODEX_PATH = lib.getExe codex-latest;

  postInstall = ''
    # Use the source-built codex-latest package instead of npm's bundled Codex binaries.
    rm -r $out/lib/node_modules/@agentclientprotocol/codex-acp/node_modules/@openai/codex*
    rm $out/lib/node_modules/@agentclientprotocol/codex-acp/node_modules/.bin/codex
    wrapProgram $out/bin/codex-acp \
      --set-default CODEX_PATH ${lib.getExe codex-latest}
  '';

  # Codex's managed preferences sync fails for Darwin build users with /var/empty homes.
  # https://github.com/openai/codex/issues/50072
  doCheck = !stdenv.hostPlatform.isDarwin;

  nativeCheckInputs = [ git ];

  checkPhase = ''
    runHook preCheck
    # `mcp-config-merge.test.ts` expects an HTTP MCP `tools/list` callback within vitest's 1s
    # default waitFor timeout while spawning `codex-latest` in the Nix build sandbox.
    npx vitest run --no-file-parallelism --retry=2 \
      --exclude 'src/__tests__/integration/**' \
      --exclude 'src/__tests__/CodexACPAgent/mcp-config-merge.test.ts' \
      --exclude '**/node_modules/**' \
      --exclude '**/.git/**'
    runHook postCheck
  '';

  postCheck = ''
    rm -r node_modules/.vite
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  passthru = {
    tests.e2e =
      runCommand "check-codex-acp-latest"
        {
          nativeBuildInputs = [
            jq
            writableTmpDirAsHomeHook
          ];
        }
        ''
          coproc ACP { timeout 30s ${lib.getExe finalAttrs.finalPackage}; }
          acpPid=$ACP_PID
          acpInput=''${ACP[1]}

          printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{}}}' >&"$acpInput"
          while IFS= read -r line; do
            printf '%s\n' "$line" >> "$out"
            if jq --exit-status '.id == 1' <<< "$line" > /dev/null; then
              break
            fi
          done <&"''${ACP[0]}"
          exec {acpInput}>&-
          wait "$acpPid"

          jq --exit-status --slurp '
            any(.[];
              .id == 1 and
              .result.protocolVersion == 1 and
              .result.agentInfo.name == "@agentclientprotocol/codex-acp"
            )
          ' "$out"
        '';
  };

  meta = {
    description = "ACP adapter for Codex CLI, tied to codex-latest";
    homepage = "https://github.com/agentclientprotocol/codex-acp";
    changelog = "https://github.com/agentclientprotocol/codex-acp/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.asl20;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    mainProgram = "codex-acp";
    skipBuild = true; # Depends on codex-latest, which is too heavy for GitHub Actions.
  };
})
