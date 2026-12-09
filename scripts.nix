final: prev:
let
  inherit (final.hax) writeBashBinChecked;
  jix = final.jix-static or final.jix;
  # pin GNU tools so these behave the same on macOS and NixOS
  gnuPath = ''export PATH="${final.lib.makeBinPath (with final; [ coreutils findutils gnugrep gnused git ])}:$PATH"'';
in
{
  scripts = {
    check_doc_links = writeBashBinChecked "check-doc-links" ''
      set -euo pipefail
      ${gnuPath}

      broken_links=0

      markdown_files() {
        if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
          git ls-files | grep -E '\.md$' || true
        else
          find . -type f -name '*.md'
        fi
      }

      is_docs_markdown() {
        case "''${1#./}" in
          docs/*)
            return 0
            ;;
          *)
            return 1
            ;;
        esac
      }

      file_exists() {
        [ -f "$1" ] || [ -L "$1" ]
      }

      docs_generated_route_exists() {
        local route="$1"

        [ -f "docs/scripts/generate-docs.mjs" ] || return 1

        route="''${route#/}"
        route="''${route%/}"

        grep -qF "file: '$route.md'" "docs/scripts/generate-docs.mjs"
      }

      docs_route_exists() {
        local route="$1"

        route="''${route#/}"
        route="''${route%/}"

        if [ -z "$route" ]; then
          file_exists "docs/index.md"
          return
        fi

        file_exists "docs/public/$route" \
          || file_exists "docs/$route" \
          || file_exists "docs/$route.md" \
          || file_exists "docs/$route/index.md" \
          || docs_generated_route_exists "$route"
      }

      docs_relative_exists() {
        local dir="$1"
        local target="$2"
        local route="$target"

        route="''${route%/}"
        if [ -z "$route" ]; then
          route="."
        fi

        file_exists "$dir/$target" \
          || file_exists "$dir/$route.md" \
          || file_exists "$dir/$route/index.md"
      }

      link_exists() {
        local md="$1"
        local target="$2"
        local dir resolved

        dir="$(dirname "$md")"

        if is_docs_markdown "$md"; then
          case "$target" in
            /*)
              docs_route_exists "$target"
              return
              ;;
            *)
              docs_relative_exists "$dir" "$target"
              return
              ;;
          esac
        fi

        if [ "''${target#/}" != "$target" ]; then
          resolved=".$target"
        else
          resolved="$dir/$target"
        fi

        [ -e "$resolved" ]
      }

      while IFS= read -r md; do
        [ -z "$md" ] && continue

        while IFS= read -r match; do
          target="$(printf '%s\n' "$match" | sed -E 's#^.*\(([^)]*)\)$#\1#')"
          target="''${target%%#*}"
          target="''${target%%\?*}"

          case "$target" in
            ""|mailto:*|*://*|\#*)
              continue
              ;;
          esac

          if ! link_exists "$md" "$target"; then
            printf '%s -> %s\n' "$md" "$target"
            broken_links=$((broken_links + 1))
          fi
        done < <(grep -oE '\[[^]]+\]\(([^)]+)\)' "$md" || true)
      done < <(markdown_files)

      if [ "$broken_links" -ne 0 ]; then
        printf '\nFound %d broken local markdown link(s).\n' "$broken_links" >&2
        exit 1
      fi

      echo "No broken local markdown links found."
    '';
    check_readme_index = writeBashBinChecked "check-readme-index" ''
      set -euo pipefail
      ${gnuPath}

      exhaustive_limit="''${README_INDEX_EXHAUSTIVE_LIMIT:-0}"
      issues=0
      tmp_dir="$(mktemp -d)"
      trap 'rm -rf "$tmp_dir"' EXIT
      idx=0

      if ! printf '%s\n' "$exhaustive_limit" | grep -Eq '^[0-9]+$'; then
        printf 'README_INDEX_EXHAUSTIVE_LIMIT must be an integer, got: %s\n' "$exhaustive_limit" >&2
        exit 1
      fi

      readme_files() {
        if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
          git ls-files | grep -E '(^|/)README\.md$' || true
        else
          find . -type f -name 'README.md'
        fi
      }

      while IFS= read -r readme; do
        [ -z "$readme" ] && continue
        if ! grep -q '^## In this directory' "$readme"; then
          continue
        fi

        dir="$(dirname "$readme")"
        doc_entries="$tmp_dir/doc.$idx"
        fs_entries="$tmp_dir/fs.$idx"
        idx=$((idx + 1))

        grep -oE '\[[^]]+\]\(\./[^)]+\)' "$readme" \
          | sed -E 's#^.*\(\./([^)]*)\)$#\1#' \
          | sed 's#/$##' \
          | sed 's#^\./##' \
          | cut -d/ -f1 \
          | sort -u >"$doc_entries" || true

        find "$dir" -mindepth 1 -maxdepth 1 \( -type f -o -type d \) -printf '%f\n' \
          | grep -v '^README\.md$' \
          | grep -v '^\.' \
          | while IFS= read -r entry; do
            if git check-ignore -q -- "$dir/$entry" 2>/dev/null; then
              continue
            fi
            printf '%s\n' "$entry"
          done \
          | sort -u >"$fs_entries"

        entry_count="$(wc -l < "$fs_entries")"
        if [ "$exhaustive_limit" -gt 0 ] && [ "$entry_count" -gt "$exhaustive_limit" ]; then
          continue
        fi

        docs_only="$(comm -23 "$doc_entries" "$fs_entries" || true)"
        missing_from_docs="$(comm -13 "$doc_entries" "$fs_entries" || true)"

        if [ -n "$docs_only" ] || [ -n "$missing_from_docs" ]; then
          echo "index drift: $readme"
          if [ -n "$docs_only" ]; then
            while IFS= read -r line; do
              printf '  docs-only: %s\n' "$line"
            done <<<"$docs_only"
          fi
          if [ -n "$missing_from_docs" ]; then
            while IFS= read -r line; do
              printf '  missing-doc: %s\n' "$line"
            done <<<"$missing_from_docs"
          fi
          issues=$((issues + 1))
        fi
      done < <(readme_files)

      if [ "$issues" -ne 0 ]; then
        printf '\nFound %d README index drift issue(s).\n' "$issues" >&2
        exit 1
      fi

      if [ "$exhaustive_limit" -gt 0 ]; then
        echo "No README index drift issues for directories with <= $exhaustive_limit entries."
      else
        echo "No README index drift issues found."
      fi
    '';
    check_vale = writeBashBinChecked "check-vale" ''
      set -euo pipefail

      mapfile -d "" markdown_files < <(${final.git}/bin/git ls-files -z -- '*.md')
      if [ "''${#markdown_files[@]}" -eq 0 ]; then
        echo "no tracked Markdown files found" >&2
        exit 1
      fi

      ${final.lib.getExe final.vale-ci} "''${markdown_files[@]}"
    '';
    ci_cache = writeBashBinChecked "ci_cache" ''
      set -euo pipefail
      ${gnuPath}

      credentials_file="$(mktemp)"
      private_key_file="$(mktemp /tmp/cache.priv.pem.XXXXXX)"
      cleanup() {
        rm -f -- "$credentials_file" "$private_key_file"
      }
      trap cleanup EXIT

      printf '%s' "$S3_CREDS" | base64 --decode >"$credentials_file"
      printf '%s' "$PRIVKEY" | base64 --decode >"$private_key_file"
      chmod 600 "$credentials_file" "$private_key_file"
      export AWS_SHARED_CREDENTIALS_FILE="$credentials_file"

      if [[ "$POG_URI" == *"secret-key=/tmp/cache.priv.pem"* ]]; then
        POG_URI="''${POG_URI//secret-key=\/tmp\/cache.priv.pem/secret-key=$private_key_file}"
      elif [[ "$POG_URI" != *"secret-key="* ]]; then
        separator="?"
        if [[ "$POG_URI" == *"?"* ]]; then
          separator="&"
        fi
        POG_URI="''${POG_URI}''${separator}secret-key=$private_key_file"
      else
        echo "POG_URI contains an unexpected secret-key path" >&2
        exit 1
      fi
      export POG_URI

      if (( $# == 0 )); then
        shopt -s nullglob
        set -- ./result*
        shopt -u nullglob
        if (( $# == 0 )); then
          echo "no build outputs matched ./result*" >&2
          exit 1
        fi
      fi
      "${final.nixcache}/bin/nixcache" "$@"
      if [[ "''${CI_ARCHIVE_FLAKE:-true}" == true ]]; then
        TIMEFORMAT='Flake archive took %3R seconds'
        time "${jix}/bin/jix" flake archive --to "$POG_URI" --jobs 8 --progress auto
      fi
    '';
  };
}
