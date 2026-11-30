{ config, flake, machine-name, pkgs, ... }:
let
  inherit (import ../constants.nix) subs;
  common = import ../common.nix { inherit config flake machine-name pkgs; };
  linuxBuilderPkgs = import flake.inputs.nix-darwin.inputs.nixpkgs {
    localSystem = pkgs.stdenv.hostPlatform;
  };
in
{
  imports = [
    "${common.nix-darwin}/modules/security/pam.nix"
  ];

  conf.work.enable = true;

  security.pam.services.sudo_local.touchIdAuth = true;

  users.users.jacobi.openssh.authorizedKeys.keys = with common.pubkeys; [
    galaxyboss
    milkyway
    voyager
    pluto
  ];

  services =
    let
      modelPath = name: "/opt/box/models/${name}";
    in
    {
      llama-server.servers = {
        qwen3-4b = {
          enable = true;
          package = pkgs.llama-cpp-latest;
          port = 8013;
          model = modelPath "Qwen3-4B-UD-Q6_K_XL.gguf";
          ngl = 99;
          extraFlags = ''--ctx-size 32768 --seed 420 --prio 2 --temp 0.6 --min-p 0.0 --top-k 20 --top-p 0.95'';
        };
      };
      # prometheus.exporters.node.enable = true;
      _3proxy = {
        servers = {
          socks = {
            enable = true;
            type = "socks";
            # unauthenticated, so keep it off whatever network the laptop is on
            bindAddress = "127.0.0.1";
            auth = [ "none" ];
          };
        };
      };
    };

  system.stateVersion = 4;
  nix = {
    buildMachines = [
      {
        hostName = "neptune";
        maxJobs = 8;
        protocol = "ssh";
        sshUser = "jacobi";
        supportedFeatures = [ "big-parallel" ];
        system = "x86_64-linux";
      }
    ];
    extraOptions = ''
      extra-experimental-features = nix-command flakes
      extra-substituters = ${subs.medable.url} ${subs.g7c.url}
      extra-trusted-public-keys = ${subs.medable.key} ${subs.g7c.key}
      keep-outputs = true
    '';
    linux-builder = {
      enable = true;
      package = linuxBuilderPkgs.darwin.linux-builder;
      config = {
        virtualisation = {
          cores = 8;
          darwin-builder = {
            diskSize = 128 * 1024;
            memorySize = 32 * 1024;
          };
        };
      };
    };
    settings = {
      trusted-users = [ "root" "jacobi" ];
    };
  };
}
