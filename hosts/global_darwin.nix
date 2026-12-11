{ config, lib, pkgs, ... }:
let
  jix =
    if (pkgs ? jix-static) && lib.meta.availableOn pkgs.stdenv.hostPlatform pkgs.jix-static
    then pkgs.jix-static
    else pkgs.jix;
in
{
  environment.systemPackages = with pkgs; [
    aq
    curl
    ghostty-bin.terminfo
    jq
    lsof
    ncdu
    openssh
    ripgrep
  ];

  nix.settings = lib.mkIf config.nix.enable {
    keep-going = lib.mkDefault true;
    extra-experimental-features = lib.mkDefault [ "nix-command" "flakes" ];
    substituters = [ "https://cache.g7c.us" ];
    trusted-public-keys = [ "cache.g7c.us:dSWpE2B5zK/Fahd7npIQWM4izRnVL+a4LiCAnrjdoFY=" ];
  };

  system.activationScripts = {
    system-diff.text = lib.mkDefault ''
      if [ -e /run/current-system ]; then
        ${lib.getExe jix} diff-closures /run/current-system "$systemConfig"
      fi
    '';
    preActivation.text = lib.mkBefore config.system.activationScripts.system-diff.text;
  };
}
