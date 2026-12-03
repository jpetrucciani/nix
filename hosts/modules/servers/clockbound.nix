{ config, lib, pkgs, ... }:
let
  cfg = config.services.clockbound;
  settingsFormat = pkgs.formats.toml { };
  settingsFile = settingsFormat.generate "clockbound.toml" cfg.settings;
  competingServices = [ "systemd-timesyncd.service" "chronyd.service" "ntpd.service" "ntpd-rs.service" "openntpd.service" ];
in
{
  options.services.clockbound = {
    enable = lib.mkEnableOption "ClockBound system clock synchronization";
    package = lib.mkPackageOption pkgs "clockbound" { };

    settings = lib.mkOption {
      inherit (settingsFormat) type;
      default = { };
      example.sources.ntp = [{ server = "ntp.example.com"; }];
      description = ''
        Settings for ClockBound's TOML configuration file. An empty set uses the daemon defaults.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.timesyncd.enable = lib.mkDefault false;
    assertions = [{
      assertion = !(config.services.timesyncd.enable || config.services.chrony.enable
        || config.services.ntp.enable || config.services.ntpd-rs.enable || config.services.openntpd.enable);
      message = "ClockBound adjusts the system clock. Disable systemd-timesyncd, Chrony, ntpd, ntpd-rs, and OpenNTPD before enabling services.clockbound.";
    }];

    environment.systemPackages = [ cfg.package ];
    environment.etc."systemd/ntp-units.d/50-clockbound.list".text = "clockbound.service\n";

    # Clients also open the VMClock device when the daemon detects one.
    services.udev.extraRules = ''
      SUBSYSTEM=="misc", KERNEL=="vmclock0", MODE="0644"
    '';

    systemd.services.clockbound = {
      description = "ClockBound system clock synchronization";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" "nss-lookup.target" ] ++ competingServices;
      conflicts = competingServices;

      serviceConfig = {
        Type = "exec";
        ExecStart = lib.escapeShellArgs (
          [ (lib.getExe' cfg.package "clockbound") ]
          ++ lib.optionals (cfg.settings != { }) [ "--configuration" settingsFile ]
        );
        Restart = "always";
        RestartSec = "5s";
        RestartPreventExitStatus = 2;
        # The daemon handles SIGINT for a graceful shutdown.
        KillSignal = "SIGINT";
        RuntimeDirectory = "clockbound";
        UMask = "0022";
        CapabilityBoundingSet = [ "CAP_SYS_TIME" ];
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectSystem = "full";
      };
    };
  };
}
