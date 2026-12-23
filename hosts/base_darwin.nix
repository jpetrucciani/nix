{ config, flake, lib, machine-name, pkgs, ... }:
let
  common = import ./common.nix { inherit config flake machine-name pkgs; };
  configPath = "/Users/jacobi/cfg/hosts/${machine-name}/configuration.nix";
  username = "jacobi";
in
{
  imports = [
    "${common.home-manager}/nix-darwin"
  ];

  conf.jix = {
    enable = lib.mkDefault true;
    enableDirenv = lib.mkDefault true;
    overrideDirenv = lib.mkDefault true;
    comma = lib.mkDefault true;
  };

  environment = {
    darwinConfig = lib.mkDefault configPath;
    variables = {
      NIX_HOST = lib.mkDefault machine-name;
      NIXDARWIN_CONFIG = lib.mkDefault configPath;
    };
  };

  home-manager = {
    useGlobalPkgs = true;
    users.jacobi = common.jacobi;
  };

  nix.nixPath = lib.mkOverride 900 [
    "darwin=${common.nix-darwin}"
    "darwin-config=${configPath}"
  ];

  time.timeZone = lib.mkDefault common.timeZone;

  users.users.jacobi = {
    name = lib.mkDefault username;
    home = lib.mkDefault "/Users/${username}";
  };
}
