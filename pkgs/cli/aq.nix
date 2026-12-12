{ lib
, stdenv
, rustPlatform
, rustc
, llvmPackages
, fetchFromGitHub
, installShellFiles
, enablePgo ? stdenv.buildPlatform.canExecute stdenv.hostPlatform && stdenv.hostPlatform.isLinux
}:
let
  canExecute = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  llvmPkg = rustc.llvmPackages.llvm or llvmPackages.llvm;
  rustTarget = stdenv.hostPlatform.rust.rustcTargetSpec;
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "aq";
  version = "0.3.0";

  src = fetchFromGitHub {
    owner = "jpetrucciani";
    repo = "aq";
    tag = "v${finalAttrs.version}";
    hash = "sha256-mhVNSZV/ksIy2On0jIGpqZZA4o5N5u1NkfrWD08uLtk=";
  };

  cargoHash = "sha256-egJjCOfmQkB+CziWMpgzIIRcEadTNnOc8miPDwI0FtM=";

  nativeBuildInputs = [ installShellFiles ] ++ lib.optionals enablePgo [ llvmPkg ];

  preBuild = lib.optionalString enablePgo ''
    pgoDir="$TMPDIR/aq-pgo-data"
    pgoDataDir="$TMPDIR/aq-pgo-corpus"
    pgoTargetDir="$TMPDIR/aq-pgo-target"
    mkdir -p "$pgoDir" "$pgoDataDir"

    echo "PGO stage 1: building instrumented aq binary..."
    CARGO_PROFILE_RELEASE_STRIP=false \
      CARGO_PROFILE_RELEASE_LTO=false \
      RUSTFLAGS="''${RUSTFLAGS:-} -Cprofile-generate=$pgoDir" \
      cargo build --release --offline --frozen -j "$NIX_BUILD_CORES" \
        --target "${rustTarget}" --target-dir "$pgoTargetDir"

    pgoBin="$pgoTargetDir/${rustTarget}/release/aq"

    echo "PGO stage 2: collecting profiles on self-contained multi-format workload..."
    (
      export LLVM_PROFILE_FILE="$pgoDir/aq-%p-%m.profraw"

      "$pgoBin" -n -c '[range(0; 5000) | {
        id: .,
        name: "user_\(.)",
        email: "user\(. % 97).\(. % 53)\(.)@example.\(if . % 2 == 0 then "com" else "org" end)",
        age: (18 + (. * 7 % 75)),
        score: ((. * 13 % 1000) / 10),
        active: (. % 3 != 0),
        tags: ["alpha", "beta_\(. % 11)", "gamma"],
        addr: { city: "city_\(. % 25)", zip: "\(10000 + .)", geo: { lat: (30 + (. % 20)), lon: (-120 + (. % 40)) } },
        notes: "hello world number \(.) with \"quotes\" and \\ slash"
      }]' > "$pgoDataDir/records.json"

      "$pgoBin" -c '.[]' "$pgoDataDir/records.json" > "$pgoDataDir/records.jsonl"
      cat \
        "$pgoDataDir/records.jsonl" \
        "$pgoDataDir/records.jsonl" \
        "$pgoDataDir/records.jsonl" \
        "$pgoDataDir/records.jsonl" \
        > "$pgoDataDir/records-large.jsonl"
      "$pgoBin" -o yaml . "$pgoDataDir/records.json" > "$pgoDataDir/records.yaml"
      "$pgoBin" -o toml '{items: .}' "$pgoDataDir/records.json" > "$pgoDataDir/records.toml"
      "$pgoBin" -o csv '["id","name","age","score","city"], (.[] | [.id, .name, .age, .score, .addr.city])' \
        "$pgoDataDir/records.json" > "$pgoDataDir/records.csv"

      "$pgoBin" length "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" . "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -c . "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -S -c . "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -c 'map(with_entries(.key |= ascii_upcase))' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -c 'walk(if type == "string" then ascii_downcase else . end)' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -c 'map(to_entries | from_entries)' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -c 'map(del(.notes, .addr.geo))' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -c 'group_by(.addr.city) | map({city: .[0].addr.city, n: length})' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -c 'sort_by(.score) | map(.id)' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -c 'reduce .[] as $r ({}; .[$r.addr.city] += 1)' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" '[.[] | select(.email | test("^[a-z]+[0-9]+\\.[0-9]+@example\\.(com|org)$"))] | length' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" '[.[] | tojson | fromjson | .score] | add' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -r '.[] | "\(.id): \(.name) score=\(.score)"' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -c 'map(.age * 2 + .score / 3 - 1)' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" '[paths] | length' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" '[paths(scalars)] | length' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" 'first(.[] | select(.score > 95) | .id)' "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -c 'select(.age > 60) | .id' "$pgoDataDir/records.jsonl" > /dev/null
      "$pgoBin" -c 'select(.age > 85) | .id' "$pgoDataDir/records-large.jsonl" > /dev/null
      "$pgoBin" --line-stream -c 'select(.age > 60) | .id' "$pgoDataDir/records.jsonl" > /dev/null
      "$pgoBin" -o json -c . "$pgoDataDir/records.yaml" > /dev/null
      "$pgoBin" -o yaml . "$pgoDataDir/records.json" > /dev/null
      "$pgoBin" -o json -c . "$pgoDataDir/records.toml" > /dev/null
      "$pgoBin" -o json -c . "$pgoDataDir/records.csv" > /dev/null
      "$pgoBin" --tabular-coercion infer-scalars -o json -c . "$pgoDataDir/records.csv" > /dev/null
      "$pgoBin" --starlark 'len([r for r in data if r["age"] > 60])' "$pgoDataDir/records.json" > /dev/null
    )

    echo "PGO stage 3: merging profile data with llvm-profdata..."
    llvm-profdata merge -o "$pgoDir/merged.profdata" "$pgoDir"/*.profraw
    rm -rf "$pgoTargetDir" "$pgoDataDir"

    echo "PGO stage 4: handing off merged profile to cargoBuildHook (-Cprofile-use)..."
    export RUSTFLAGS="''${RUSTFLAGS:-} -Cprofile-use=$pgoDir/merged.profdata"
  '';

  postInstall = lib.optionalString canExecute ''
    installShellCompletion --cmd aq \
      --bash <("$out/bin/aq" --generate-completions bash) \
      --fish <("$out/bin/aq" --generate-completions fish) \
      --zsh <("$out/bin/aq" --generate-completions zsh)
  '';

  doInstallCheck = canExecute;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/aq" --version | grep -F "${finalAttrs.version}"
    test "$("$out/bin/aq" -n '1 + 1')" = "2"
    test "$("$out/bin/aq" -n --starlark '1 + 2')" = "3"
    test -s "$out/share/bash-completion/completions/aq.bash"
    test -s "$out/share/fish/vendor_completions.d/aq.fish"
    test -s "$out/share/zsh/site-functions/_aq"
    runHook postInstallCheck
  '';

  meta = {
    description = "Multi-format data processing tool";
    homepage = "https://github.com/jpetrucciani/aq";
    changelog = "https://github.com/jpetrucciani/aq/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ jpetrucciani ];
    mainProgram = "aq";
  };
})
