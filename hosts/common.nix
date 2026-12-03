{ pkgs
, flake
, machine-name
, isBarebones ? false
, ...
}:
let
  inherit (flake.inputs) home-manager nix-darwin;

  mms = flake.inputs.nixos-modded-minecraft-servers;

  jacobi = import ../home.nix {
    inherit flake machine-name pkgs isBarebones;
  };
  constants = import ./constants.nix;
  inherit (constants) ports;
in
{
  inherit (constants) defaultLocale emails extraHosts extraLocaleSettings hostRecords name nix nix-be nix-cuda ports pubkeys sysctl_opts templates timeZone tz;
  inherit home-manager jacobi nix-darwin mms pkgs;

  extraGroups = [ "wheel" "networkmanager" "docker" "podman" ];

  swapDevices = [{ device = "/swapfile"; size = 1024; }];

  # unauthenticated socks proxy bound to this host's tailnet ip. keeps retrying until tailscale has the ip up
  tailnetSocks = { ip, maxConnections ? 100 }: {
    services._3proxy = {
      enable = true;
      services = [{
        type = "socks";
        bindAddress = ip;
        auth = [ "none" ];
        inherit maxConnections;
      }];
    };
    systemd.services."3proxy" = {
      after = [ "tailscaled.service" ];
      wants = [ "tailscaled.service" ];
      serviceConfig.RestartSec = 5;
      unitConfig.StartLimitIntervalSec = 0;
    };
  };

  security.sudo = {
    extraRules = [
      {
        users = [ "jacobi" ];
        commands = [
          {
            command = "ALL";
            options = [ "NOPASSWD" ];
          }
        ];
      }
    ];
    extraConfig = ''
      Defaults env_keep+=NIX_HOST
      Defaults env_keep+=NIXOS_CONFIG
      Defaults env_keep+=NIXDARWIN_CONFIG
    '';
    wheelNeedsPassword = false;
  };

  _services = {
    blocky = {
      enable = true;
      # settings: https://0xerr0r.github.io/blocky/configuration
      settings = {
        blocking = {
          denylists = {
            ads = [
              "http://sysctl.org/cameleon/hosts"
              "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts"
              "https://s3.amazonaws.com/lists.disconnect.me/simple_ad.txt"
              "https://s3.amazonaws.com/lists.disconnect.me/simple_tracking.txt"
            ];
            special = [
              "https://raw.githubusercontent.com/StevenBlack/hosts/master/alternates/fakenews/hosts"
            ];
          };
          blockTTL = "1m";
          blockType = "zeroIp";
          clientGroupsBlock = {
            default = [
              "ads"
              "special"
            ];
          };
          downloadAttempts = 5;
          downloadCooldown = "10s";
          downloadTimeout = "4m";
          refreshPeriod = "4h";
          startStrategy = "failOnError";
          allowlists = {
            ads = [
              ''
                fc.yahoo.com
              ''
            ];
          };
        };
        bootstrapDns = "tcp+udp:1.1.1.1";
        caching = {
          cacheTimeNegative = "30m";
          maxItemsCount = 0;
          maxTime = "30m";
          minTime = "5m";
          prefetchExpires = "2h";
          prefetchMaxItemsCount = 0;
          prefetchThreshold = 5;
          prefetching = true;
        };
        clientLookup = {
          clients = {
            luna = [
              "192.168.1.44"
            ];
          };
          singleNameOrder = [
            2
            1
          ];
        };
        conditional = {
          fallbackUpstream = false;
          mapping = { };
          rewrite = { };
        };
        connectIPVersion = "dual";
        customDNS = {
          customTTL = "1h";
          filterUnmappedTypes = true;
          mapping =
            let
              terra = "100.88.176.6";
              terraEntries = pkgs.lib.listToAttrs (map (x: { name = x; value = terra; }) [
                "api.cobi.dev"
                "chat.cobi.dev"
                "llm.cobi.dev"
                "lobe.cobi.dev"
                "search.cobi.dev"
                "vault.cobi.dev"
              ]);
            in
            {
              "cobi" = "192.168.1.44";
              "milkyway.cobi" = "192.168.1.92";
              "titan.cobi" = "192.168.1.40";
              "luna.cobi" = "192.168.1.44";
              "jupiter.cobi" = "192.168.1.69";
              "pluto.cobi" = "192.168.1.100";
              "phobos.cobi" = "192.168.1.134";
              "neptune.cobi" = "100.101.139.41";
              "polaris.cobi" = "100.65.145.59";
            } // terraEntries;
          rewrite = { };
        };
        ede = {
          enable = true;
        };
        filtering = {
          queryTypes = [
            "AAAA"
          ];
        };
        hostsFile = {
          filePath = "/etc/hosts";
          filterLoopback = true;
          hostsTTL = "60m";
          refreshPeriod = "30m";
        };
        httpPort = 4000;
        logFormat = "text";
        logLevel = "info";
        logPrivacy = false;
        logTimestamp = true;
        minTlsServeVersion = 1.3;
        port = 53;
        prometheus = {
          enable = true;
          path = "/metrics";
        };
        # queryLog = {
        # creationAttempts = 1;
        # creationCooldown = "2s";
        # logRetentionDays = 28;
        # target = "/var/log/blocky/";
        # type = "console";
        # };
        startVerifyUpstream = true;
        upstream = {
          default = [
            "1.1.1.1"
          ];
        };
        upstreamTimeout = "2s";
      };
    };
  };
  services = {
    tailscale = {
      enable = true;
      useRoutingFeatures = "both";
    };
    # netdata.enable = true;
    openssh = {
      enable = true;
      hostKeys = pkgs.lib.mkDefault [
        {
          path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
          type = "mldsa44-ed25519";
        }
        {
          path = "/etc/ssh/ssh_host_ed25519_key";
          type = "ed25519";
        }
      ];
      settings = {
        PermitRootLogin = pkgs.lib.mkDefault "no";
        PasswordAuthentication = false;
        KexAlgorithms = pkgs.lib.mkDefault [
          "mlkem768x25519-sha256"
          "sntrup761x25519-sha512"
          "sntrup761x25519-sha512@openssh.com"
        ];
        Ciphers = [
          "chacha20-poly1305@openssh.com"
          "aes256-gcm@openssh.com"
        ];
        Macs = [
          "hmac-sha2-512-etm@openssh.com"
          "hmac-sha2-256-etm@openssh.com"
          "umac-128-etm@openssh.com"
        ];
        HostKeyAlgorithms = pkgs.lib.mkDefault (pkgs.lib.concatStringsSep "," [
          "ssh-mldsa44-ed25519"
          "ssh-mldsa44-ed25519-cert"
          "ssh-ed25519"
          "ssh-ed25519-cert-v01@openssh.com"
        ]);
        PubkeyAcceptedAlgorithms = pkgs.lib.mkDefault (pkgs.lib.concatStringsSep "," [
          "ssh-mldsa44-ed25519"
          "ssh-mldsa44-ed25519-cert"
          "ssh-ed25519"
          "ssh-ed25519-cert-v01@openssh.com"
          "sk-ssh-ed25519@openssh.com"
          "sk-ssh-ed25519-cert-v01@openssh.com"
        ]);
        X11Forwarding = true;
      };
    };
  };

  zramSwap = {
    enable = true;
    memoryPercent = 100;
  };

  minecraft = {
    conf = {
      jre8 = pkgs.temurin-bin-8;
      jre17 = pkgs.temurin-bin-17;
      jre18 = pkgs.temurin-bin-18;
      jre19 = pkgs.temurin-bin-19;

      jvmOpts = builtins.concatStringsSep " " [
        "-XX:+UseG1GC"
        "-XX:+ParallelRefProcEnabled"
        "-XX:MaxGCPauseMillis=200"
        "-XX:+UnlockExperimentalVMOptions"
        "-XX:+DisableExplicitGC"
        "-XX:+AlwaysPreTouch"
        "-XX:G1NewSizePercent=40"
        "-XX:G1MaxNewSizePercent=50"
        "-XX:G1HeapRegionSize=16M"
        "-XX:G1ReservePercent=15"
        "-XX:G1HeapWastePercent=5"
        "-XX:G1MixedGCCountTarget=4"
        "-XX:InitiatingHeapOccupancyPercent=20"
        "-XX:G1MixedGCLiveThresholdPercent=90"
        "-XX:G1RSetUpdatingPauseTimePercent=5"
        "-XX:SurvivorRatio=32"
        "-XX:+PerfDisableSharedMem"
        "-XX:MaxTenuringThreshold=1"
      ];

      defaults = {
        white-list = false;
        spawn-protection = 0;
        max-tick-time = 5 * 60 * 1000;
        allow-flight = true;
      };
    };
  };
}
