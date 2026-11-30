{ config, flake, lib, machine-name, pkgs, ... }:
let
  cfg = config.conf.wsl-nvidia;
  common = import ../../common.nix { inherit config flake machine-name pkgs; };
  cuda = pkgs.cudaPackages.cudatoolkit;
  CUDA_PATH = cuda.outPath;
  CUDA_LDPATH = "${
      lib.concatStringsSep ":" [
        pkgs.hax.nvidiaLdPath
        "/run/opengl-drivers/lib"
        "${cuda}/lib"
      ]
    }:${
      lib.makeLibraryPath [ pkgs.stdenv.cc.cc.lib cuda.lib ]
    }";
in
{
  imports = [
    flake.inputs.nixos-wsl.nixosModules.wsl
  ];

  options.conf.wsl-nvidia = {
    enable = lib.mkEnableOption "WSL2 + NVIDIA GPU host defaults";
  };

  config = lib.mkIf cfg.enable {
    boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

    environment = {
      etc."nixpkgs-path".source = common.pkgs.path;
      systemPackages = with pkgs; [
        nvidia-docker
      ];
      variables = {
        _CUDA_PATH = CUDA_PATH;
        _CUDA_LDPATH = CUDA_LDPATH;
        XLA_FLAGS = "--xla_gpu_cuda_data_dir=${CUDA_PATH}";
      };
    };

    wsl = {
      enable = true;
      defaultUser = "jacobi";
      startMenuLaunchers = true;
      useWindowsDriver = true;
      wslConf.automount.root = "/mnt";
      wslConf.network.generateHosts = false;
      interop.register = true;
    };

    networking.extraHosts = common.extraHosts.tailnet;

    nix = common.nix-cuda // {
      package = pkgs._nix;
      nixPath = [
        "nixpkgs=/etc/nixpkgs-path"
        "nixos-config=/home/jacobi/cfg/hosts/${machine-name}/configuration.nix"
        "/nix/var/nix/profiles/per-user/root/channels"
      ];
    };

    programs.nix-ld.enable = true;
    system.stateVersion = lib.mkDefault "26.05";

    users.users.jacobi = {
      description = lib.mkDefault "jacobi";
      extraGroups = [ "networkmanager" "wheel" "docker" ];
      openssh.authorizedKeys.keys = with common.pubkeys; [
        m1max
        nix-m1max
      ] ++ usual;
    };

    services.xserver.videoDrivers = [ "nvidia" ];

    virtualisation.docker = {
      enable = true;
      daemon.settings.features.cdi = true;
      daemon.settings.cdi-spec-dirs = [ "/etc/cdi" ];
      # https://github.com/nix-community/NixOS-WSL/issues/578
      # sudo sh -c 'mkdir -p /etc/cdi && LD_LIBRARY_PATH=/usr/lib/wsl/lib nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml --mode wsl --nvidia-ctk-path /run/current-system/sw/bin/nvidia-ctk'
    };

    hardware = {
      graphics = {
        enable = true;
        enable32Bit = true;
      };
      nvidia-container-toolkit = {
        enable = true;
        mount-nvidia-executables = false;
      };
      nvidia = {
        open = false;
        package = config.boot.kernelPackages.nvidiaPackages.stable;
      };
    };

    systemd.services.nvidia-container-toolkit-cdi-generator.serviceConfig.Environment =
      lib.mkForce "LD_LIBRARY_PATH=/usr/lib/wsl/lib";

    fileSystems."/mnt/jupiter" = {
      device = "100.84.224.73:/volume1/network";
      fsType = "nfs";
      options = [
        "nfsvers=4.1"
        "noauto"
        "x-systemd.automount"
        "x-systemd.idle-timeout=600"
      ];
    };
  };
}
