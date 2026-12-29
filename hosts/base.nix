{ config, flake, lib, machine-name, pkgs, ... }:
let
  common = import ./common.nix { inherit config flake machine-name pkgs; };
  configPath = "/home/jacobi/cfg/hosts/${machine-name}/configuration.nix";
in
{
  imports = [
    "${common.home-manager}/nixos"
    ./modules/conf/jix.nix
    ./modules/servers/hermes-agent.nix
    ./modules/servers/palantir.nix
  ];

  conf.jix = {
    enable = lib.mkDefault true;
    enableDirenv = lib.mkDefault true;
    overrideDirenv = lib.mkDefault true;
    comma = lib.mkDefault true;
  };

  environment.variables = {
    NIX_HOST = lib.mkDefault machine-name;
    NIXOS_CONFIG = lib.mkDefault configPath;
  };

  home-manager = {
    useGlobalPkgs = true;
    users.jacobi = common.jacobi;
  };

  networking.hostName = lib.mkDefault machine-name;

  nix.nixPath = lib.mkOverride 900 [
    "nixpkgs=/nix/var/nix/profiles/per-user/root/channels/nixos"
    "nixos-config=${configPath}"
    "/nix/var/nix/profiles/per-user/root/channels"
  ];

  programs.ssh.setXAuthLocation = lib.mkForce true;

  inherit (common) security;

  services = common.services // {
    hermes-agent.extraOptions = lib.mkDefault [
      "--dns=${common.hostRecords.tailnet.cy1-nix-01}"
      "--dns=100.100.100.100"
    ];
    palantir.enable = lib.mkDefault true;
  };

  time.timeZone = lib.mkDefault common.timeZone;

  users.users.jacobi = {
    extraGroups = lib.mkDefault common.extraGroups;
    isNormalUser = lib.mkDefault true;
  };
}
