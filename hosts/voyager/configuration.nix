{ config, flake, modulesPath, pkgs, ... }:
let
  remoteTools = [ pkgs.bubblewrap pkgs.git pkgs.openssh config.nix.package ];
in
{
  imports = [
    "${modulesPath}/profiles/minimal.nix"
    ../modules/conf/jix.nix
    ../modules/conf/wsl-nvidia.nix
    flake.nixosModules.agy-remote
    flake.nixosModules.codex-remote
    flake.nixosModules.claude-code-remote
  ];

  conf = {
    jix = {
      enable = true;
      enableDirenv = true;
      overrideDirenv = true;
      comma = true;
    };
    wsl-nvidia.enable = true;
  };
  boot.tmp.useTmpfs = false;

  programs.nix-ld.libraries = with pkgs; [
    libcap
    xz
    openssl
    zlib
  ];

  services = {
    agy-remote = {
      enable = true;
      user = "jacobi";
      extraPackages = remoteTools;
    };
    codex-remote = {
      enable = true;
      user = "jacobi";
      extraPackages = remoteTools;
    };
    claude-code-remote = {
      enable = true;
      user = "jacobi";
      workingDirectory = "/home/jacobi/dev";
      extraPackages = remoteTools;
    };
  };
}
