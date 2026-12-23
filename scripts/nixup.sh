#!/usr/bin/env bash
# shellcheck disable=SC2016

{ # Prevent execution if this script was only partially downloaded
  set -euo pipefail

  append_once() {
    local file="$1"
    local line="$2"
    mkdir -p "$(dirname "$file")"
    touch "$file"
    if ! grep -qxF "$line" "$file"; then
      printf '%s\n' "$line" >>"$file"
    fi
  }

  sh <(curl -fsSL https://nixos.org/nix/install) --daemon

  # configure nix, adding higher concurrency and some features that speed things up
  append_once "$HOME/.config/nix/nix.conf" 'max-jobs = auto'
  append_once "$HOME/.config/nix/nix.conf" 'experimental-features = nix-command flakes'

  nix_profile=/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
  # shellcheck source=/dev/null
  . "$nix_profile"

  # install direnv, jix
  nix-env -f 'https://github.com/jpetrucciani/nix/archive/main.tar.gz' -iA direnv jix
  append_once "$HOME/.direnvrc" 'export JIX_OVERRIDE_DIRENV=1'
  append_once "$HOME/.direnvrc" 'source "$HOME/.nix-profile/share/jix-direnv/direnvrc"'

  append_once "$HOME/.bashrc" ". $nix_profile"
  append_once "$HOME/.bashrc" 'eval "$(direnv hook bash)"'
  append_once "$HOME/.zshrc" ". $nix_profile"
  append_once "$HOME/.zshrc" 'eval "$(direnv hook zsh)"'
} # End of wrapping
