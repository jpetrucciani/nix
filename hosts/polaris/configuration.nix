{ config, flake, machine-name, pkgs, ... }:
let
  inherit (flake.inputs) nixos-hardware;
  common = import ../common.nix { inherit config flake machine-name pkgs; };
  # NixOS has no ld.so.cache; stub for tools that shell out to /sbin/ldconfig -p
  ldconfigShim = pkgs.writeShellScript "ldconfig-shim" ''
    exit 0
  '';
in
{
  imports = [
    ./hardware-configuration.nix
    ../modules/conf/nvidia-cuda.nix
    ../modules/conf/nvidia-smi-workaround.nix
    ../modules/servers/hermes-agent.nix
    ../modules/servers/hyperinkling.nix
    ../modules/servers/strata.nix
  ] ++ (with nixos-hardware.nixosModules; [
    common-pc
    common-pc-ssd
  ]);

  inherit (common) nix zramSwap swapDevices;

  boot = {
    loader = {
      systemd-boot = {
        enable = true;
        configurationLimit = 3;
      };
      efi.canTouchEfiVariables = true;
    };
    kernel.sysctl = { } // common.sysctl_opts;
    tmp.useTmpfs = true;
    zfs = {
      extraPools = [ "zroot" ];
      forceImportRoot = false;
      forceImportAll = false;
    };
  };

  systemd.tmpfiles.rules = [
    "d /sbin 0755 root root - -"
    "L+ /sbin/ldconfig 0755 root root - ${ldconfigShim}"
  ];

  systemd.services = {
    llama-cpp = {
      path = [ pkgs.ffmpeg-headless ];
      environment = {
        CUDA_VISIBLE_DEVICES = "0";
        SPEC_TREE_N = "32";
        SPEC_TREE_GROW = "0.01,0.5,0.8,0.1";
      };
    };
    qwen-image = {
      description = "Polaris qwen-image";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      path = [ config.nix.package pkgs.bash ];
      environment.HOME = "/home/jacobi";
      serviceConfig = {
        User = "jacobi";
        WorkingDirectory = "/home/jacobi/svc/prod";
        ExecStart = "${pkgs.direnv}/bin/direnv exec . run_qwen-image";
        Restart = "always";
        RestartSec = 10;
      };
    };
  };

  networking = {
    hostId = "9ff007b2"; # copied from first 8 chars of /etc/machine-id - https://discourse.nixos.org/t/how-to-set-the-hostid-when-migrating-to-flakes/25607
    useDHCP = true;
    interfaces.enp4s0f2.useDHCP = true;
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
    # strata = {
    #   enable = true;
    #   user = "jacobi";
    #   cudaArchitectures = [ "86" ];
    #   # GPU 1 serves Qwen-Image. Keep the experts and long-context KV in system RAM.
    #   gpuDevices = [ 0 ];
    #   family = "qwen";
    #   model = "IQ3_S";
    #   contextSize = 262144;
    #   kvCacheType = "int8";
    #   kvStreaming = "on";
    #   lowRam = "off";
    #   vramReserveMiB = 2048;
    #   mtp = true;
    #   address = "0.0.0.0";
    #   port = 8021;
    # };
    hyperinkling = {
      # Disabled so GPU 0 serves Muse Glimmer 1.5 30B via glimmer-turbo.
      enable = false;
      # GPU 1 serves Qwen-Image.
      gpuDevice = "0";
      modelPath = "/srv/models/inkling2-hyperinkling-92de097";
      parallel = 8;
      cpuCacheGiB = 12;
      sharedMemoryGiB = 24;
      memoryLimitGiB = 64;
      address = "0.0.0.0";
      port = 8021;
    };
    # Muse Glimmer 1.5 30B INT4 with DFlash-2 speculative draft trees and GPU vision on GPU 0 (48 GB RTX A6000).
    # GPU 1 serves Qwen-Image. The model, DFlash-2 drafter, and mmproj download into /var/cache/llama-cpp on first start.
    llama-cpp = {
      enable = true;
      package = pkgs.glimmer-turbo;
      settings = {
        host = "0.0.0.0";
        port = 8021;
        alias = "muse-glimmer-1.5-30b";
        hf-repo = "meta-models/Muse-Glimmer-1.5-30B-GGUF";
        hf-file = "Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf";
        n-gpu-layers = 999;
        n-gpu-layers-draft = 999;
        flash-attn = "on";
        # glimmer-turbo draft trees require a single slot; -np >= 2 falls back to linear drafts.
        parallel = 1;
        ctx-size = 1048576;
        cache-type-k = "q8_0";
        cache-type-v = "q8_0";
        batch-size = 1536;
        spec-type = "draft-dflash";
        spec-draft-n-max = 15;
        image-max-tokens = 4096;
        jinja = true;
        temp = 1.0;
        top-p = 0.95;
        top-k = 64;
      };
    };
    hermes-agent = {
      enable = true;
      instances.ava = {
        uid = 32001;
        enableNix = true;
        # SLATE_TOKEN comes from the instance's .env; hermes expands it when it loads this.
        settings = {
          mcp_servers.slate = {
            url = "https://slate.cobi.dev/mcp";
            headers.Authorization = "Bearer \${SLATE_TOKEN}";
          };
        };
        packages = with pkgs; [
          aq
          chrome-devtools-mcp-headless
          claude-code
          codex-latest
          curl
          duckdb
          fd
          gh
          git
          glab
          jq
          mcp-grafana
          nano
          openssh
          ripgrep
          swi-prolog
          unzip
          uv
          yq-go
          zip
        ];
      };
    };
    k3s = {
      enable = true;
      role = "server";
      extraFlags = "--disable traefik --tls-san='100.65.145.59'";
    };
    prometheus.exporters = common.templates.prometheus_exporters { };
  };

  system.stateVersion = "24.05";
  security.pam.loginLimits = [
    { domain = "*"; item = "nofile"; type = "-"; value = "131072"; }
    { domain = "*"; item = "memlock"; type = "-"; value = "419430400"; }
  ];
}
