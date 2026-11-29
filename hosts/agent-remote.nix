{ config, lib, pkgs }:
let
  inherit (lib) mkOption types;
  absolutePath = types.strMatching "/[^\r\n]*";
  environmentOptions = {
    environment = mkOption {
      type = types.attrsOf types.str;
      default = { };
      description = "Nonsecret environment variables for the service.";
    };
    environmentFiles = mkOption {
      type = types.listOf absolutePath;
      default = [ ];
      description = "Runtime systemd environment files readable by the service user.";
    };
    extraPackages = mkOption {
      type = types.listOf types.package;
      default = [ ];
      example = lib.literalExpression "with pkgs; [ git openssh nix ]";
      description = "Additional packages to put on the service PATH.";
    };
  };
  account = cfg: if cfg.user == null then null else config.users.users.${cfg.user} or null;
  validUser = cfg:
    let
      user = account cfg;
    in
    user != null
    && user.name == cfg.user
    && user.name != "root"
    && user.uid != 0
    && (user.isNormalUser || user.isSystemUser);
  literal = lib.replaceStrings [ "%" ] [ "%%" ];
in
{
  inherit absolutePath environmentOptions validUser;

  home = cfg: (account cfg).home;

  options = environmentOptions // {
    user = mkOption {
      type = types.nullOr (types.strMatching "[A-Za-z_][A-Za-z0-9_.-]*");
      default = null;
      description = "Existing non-root NixOS account that runs the service.";
    };
    linger = mkOption {
      type = types.bool;
      default = true;
      description = "Start the account's entire systemd user manager at boot and keep it running after logout.";
    };
  };

  ownerConfig = name: cfg: {
    assertions = [{
      assertion = validUser cfg;
      message = "services.${name}.user must name an existing non-root NixOS account.";
    }];
    users.users = lib.mkIf (cfg.linger && cfg.user != null && cfg.user != "root") {
      ${cfg.user}.linger = true;
    };
  };

  unit = cfg: instance:
    let
      inherit ((account cfg)) home;
      packages = instance.extraPackages ++ [ instance.package pkgs.bash pkgs.coreutils ];
    in
    {
      wantedBy = [ "default.target" ];
      enableDefaultPath = false;
      unitConfig.ConditionUser = cfg.user;
      environment = lib.mapAttrs (_: literal) ({
        HOME = home;
        PATH = lib.concatStringsSep ":" [
          (lib.makeBinPath packages)
          "/run/wrappers/bin"
          "/etc/profiles/per-user/${cfg.user}/bin"
          "${home}/.nix-profile/bin"
          "${home}/.local/state/nix/profile/bin"
          "/nix/var/nix/profiles/default/bin"
          "/run/current-system/sw/bin"
        ];
      } // instance.environment);
      serviceConfig = {
        WorkingDirectory = literal instance.workingDirectory;
        EnvironmentFile = map literal instance.environmentFiles;
        StandardInput = "null";
        KillMode = "mixed";
        Restart = "on-failure";
        RestartSec = "10s";
        RestartSteps = 4;
        RestartMaxDelaySec = "1min";
      };
    };
}
