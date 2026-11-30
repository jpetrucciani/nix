{ config, flake, machine-name, pkgs, ... }:
let
  ts_ip = "100.116.153.116";
  common = import ../common.nix { inherit config flake machine-name pkgs; };
in
{
  imports = [
    ./hardware-configuration.nix
    ../modules/games/palworld.nix
    ../modules/games/valheim.nix
  ];

  inherit (common) nix zramSwap swapDevices;

  boot = {
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
    kernel.sysctl = { } // common.sysctl_opts;
    tmp.useTmpfs = true;
  };

  networking = {
    useDHCP = false;
    interfaces.eth0.useDHCP = true;
    firewall.enable = false;
  };

  users = {
    mutableUsers = false;
    users = {
      root.hashedPassword = "!";
      jacobi = {
        hashedPasswordFile = "/etc/passwordFile-jacobi";
        openssh.authorizedKeys.keys = with common.pubkeys; usual;
      };
    };
  };

  services = {
    k3s = {
      enable = true;
      role = "server";
      extraFlags = "--disable traefik --tls-san '${ts_ip}'";
    };
    valheim = {
      enable = true;
      # worldName = "trello_gold";
      # worldName = "RPGWorld";
      # worldName = "jack_and_leb";
      worldName = "kek";
    };
    palworld.enable = false;
    prometheus.exporters = common.templates.prometheus_exporters { };
  };
  virtualisation.docker.enable = true;

  system.stateVersion = "23.11";
}
