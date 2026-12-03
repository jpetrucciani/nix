{ nixpkgs, pkgs, modules }:
let
  inherit (pkgs) lib;
  account = {
    isNormalUser = true;
    uid = 1100;
    home = "/home/developer";
  };
  base = {
    system.stateVersion = "26.05";
    users.users.developer = account;
  };
  eval = module: (nixpkgs.lib.nixosSystem {
    inherit pkgs;
    modules = builtins.attrValues modules ++ [ base module ];
  }).config;
  enabled = eval {
    services.agy-remote = {
      enable = true;
      user = "developer";
    };
    services.codex-remote = {
      enable = true;
      user = "developer";
    };
    services.claude-code-remote = {
      enable = true;
      user = "developer";
      workingDirectory = "/home/developer/work";
      instances.project = {
        workingDirectory = "/home/developer/project";
        spawn = "worktree";
      };
    };
  };
  disabled = eval { };
  failed = cfg: lib.any (check: !check.assertion && lib.hasInfix "remote" check.message) cfg.assertions;
  invalidAgyUser = user: eval { services.agy-remote = { inherit user; enable = true; }; };
  invalidCodexUser = user: eval { services.codex-remote = { inherit user; enable = true; }; };
  invalidClaude = options: eval { services.claude-code-remote = { enable = true; user = "developer"; } // options; };
  unit = cfg: name: cfg.systemd.user.services.${name};
  vmPkgs = nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};

  # These fixtures implement only the service-facing CLI contract.
  agy = vmPkgs.writeShellScriptBin "agy" ''
    set -eu
    trap 'touch stopped; exit 0' TERM
    printf '%s\n' "$@" "$(id -un)" "$(command -v git)" "$INJECTED" "$AGY_CLI_DISABLE_AUTO_UPDATE" > started
    while sleep 0.1; do :; done
  '';
  codex = (vmPkgs.writeShellScriptBin "codex" ''
    set -eu
    pidFile="$CODEX_HOME/test.pid"
    case "$*" in
      serve)
        trap 'touch "$CODEX_HOME/stopped"; exit 0' TERM
        while sleep 0.1; do :; done
        ;;
      'app-server daemon version')
        test -r "$pidFile" && kill -0 "$(cat "$pidFile")"
        ;;
      'app-server daemon start')
        "$0" serve </dev/null >/dev/null 2>&1 &
        pid=$!
        printf '%s\n' "$pid" > "$pidFile"
        printf '{"status":"started","backend":"pid","managedCodexPath":"%s","managedCodexVersion":"test","appServerVersion":"test","pid":%d}\n' "$0" "$pid"
        ;;
      *) exit 1 ;;
    esac
  '').overrideAttrs { passthru.nixManagedDaemon = true; };
  claude = vmPkgs.writeShellScriptBin "claude" ''
    set -eu
    trap 'touch stopped; exit 0' TERM
    printf '%s\n' "$@" "$(id -un)" "$(command -v git)" "$INJECTED" "$DISABLE_AUTOUPDATER" > started
    while sleep 0.1; do :; done
  '';
in
{
  eval =
    assert !(disabled.systemd.user.services ? agy-remote);
    assert !(disabled.systemd.user.services ? codex-remote);
    assert !(disabled.systemd.user.services ? claude-code-remote);
    assert disabled.users.users.developer.linger != true;
    assert !failed enabled;
    assert enabled.users.users.developer.linger;
    assert (unit enabled "agy-remote").serviceConfig.WorkingDirectory == account.home;
    assert (unit enabled "agy-remote").unitConfig.ConditionUser == "developer";
    assert (unit enabled "codex-remote").serviceConfig.WorkingDirectory == account.home;
    assert (unit enabled "claude-code-remote-project").unitConfig.ConditionUser == "developer";
    assert failed (invalidAgyUser "missing");
    assert failed (invalidAgyUser "root");
    assert failed (invalidCodexUser "missing");
    assert failed (invalidCodexUser "root");
    assert failed (invalidClaude { });
    assert failed
      (invalidClaude {
        defaultInstance.enable = false;
        instances."project@other".workingDirectory = "/project";
      });
    assert failed
      (invalidClaude {
        workingDirectory = "/same";
        instances.project.workingDirectory = "/same";
      });
    assert !(builtins.tryEval (invalidClaude { capacity = 0; }).services.claude-code-remote.capacity).success;
    let
      namedOnly = invalidClaude {
        linger = false;
        defaultInstance.enable = false;
        instances.project.workingDirectory = "/project";
      };
    in
    assert !failed namedOnly;
    assert namedOnly.users.users.developer.linger != true;
    assert !(namedOnly.systemd.user.services ? claude-code-remote);
    pkgs.runCommand "agent-remote-eval" { } "touch $out";

  vm = vmPkgs.testers.runNixOSTest {
    name = "agent-remote";
    nodes.machine = {
      imports = builtins.attrValues modules ++ [ base ];
      users.users.other = { isNormalUser = true; uid = 1101; linger = true; };
      systemd.tmpfiles.rules = [
        "d /home/developer/agy-work 0700 developer users -"
        "d '/home/developer/General Work' 0700 developer users -"
        "d /home/developer/project 0700 developer users -"
        "f /run/agent-remote.env 0400 developer users - INJECTED=from-file"
      ];
      services.agy-remote = {
        enable = true;
        user = "developer";
        package = agy;
        workingDirectory = "/home/developer/agy-work";
        extraPackages = [ vmPkgs.git ];
        environmentFiles = [ "/run/agent-remote.env" ];
      };
      services.codex-remote = {
        enable = true;
        user = "developer";
        package = codex;
        codeHome = "/home/developer/codex-state";
      };
      services.claude-code-remote = {
        enable = true;
        user = "developer";
        package = claude;
        workingDirectory = "/home/developer/General Work";
        extraPackages = [ vmPkgs.git ];
        environmentFiles = [ "/run/agent-remote.env" ];
        instances.project = {
          workingDirectory = "/home/developer/project";
          name = "Project 'quoted' 100%";
          spawn = "worktree";
          capacity = 8;
        };
      };
    };
    testScript = ''
      def userctl(action, user="developer"):
          return f"systemctl --user --machine={user}@.host {action}"

      machine.wait_for_unit("user@1100.service")
      machine.wait_for_unit("user@1101.service")
      machine.succeed("loginctl show-user developer -p Linger --value | grep -x yes")
      for unit in ["agy-remote", "codex-remote", "claude-code-remote", "claude-code-remote-project"]:
          machine.wait_until_succeeds(userctl(f"is-active {unit}"))
          machine.succeed(userctl(f"start {unit}", user="other"))
          assert machine.succeed(userctl(f"show {unit} -P ConditionResult", user="other")).strip() == "no"
          machine.fail(userctl(f"is-active {unit}", user="other"))

      machine.wait_until_succeeds("test -s /home/developer/agy-work/started")
      agy_started = machine.succeed("cat /home/developer/agy-work/started").splitlines()
      assert agy_started == ["remote-control", "serve", "developer", "${lib.getExe vmPkgs.git}", "from-file", "1"]
      agy_pid = machine.succeed(userctl("show agy-remote -P MainPID")).strip()
      machine.succeed(f"kill -KILL {agy_pid}")
      machine.wait_until_succeeds(
          userctl("is-active agy-remote") + f' && test "$({userctl("show agy-remote -P MainPID")})" != {agy_pid}'
      )
      assert machine.succeed(userctl("show agy-remote -P NRestarts")).strip() == "1"
      machine.succeed(userctl("stop agy-remote"))
      machine.succeed("test -f /home/developer/agy-work/stopped")
      machine.succeed("rm -f /home/developer/agy-work/started /home/developer/agy-work/stopped")
      machine.succeed("systemd-run --user --machine=developer@.host --unit=antigravity-cli-daemon ${lib.getExe' vmPkgs.coreutils "sleep"} 60")
      machine.wait_until_succeeds(userctl("is-active antigravity-cli-daemon.service"))
      machine.succeed(userctl("start agy-remote"))
      machine.wait_until_succeeds(userctl("show agy-remote -P SubState") + " | grep -x auto-restart")
      machine.fail("test -e /home/developer/agy-work/started")
      machine.succeed(userctl("stop agy-remote"))
      machine.succeed(userctl("stop antigravity-cli-daemon.service"))
      machine.succeed(userctl("start agy-remote"))
      machine.wait_until_succeeds(userctl("is-active agy-remote") + " && test -s /home/developer/agy-work/started")

      state = "/home/developer/codex-state"
      pid = machine.succeed(userctl("show codex-remote -P MainPID")).strip()
      assert pid == machine.succeed(f"cat {state}/test.pid").strip()
      assert machine.succeed(f"stat -c %U /proc/{pid}").strip() == "developer"
      machine.succeed(f"kill -KILL {pid}")
      machine.wait_until_succeeds(
          userctl("is-active codex-remote") + f' && test "$({userctl("show codex-remote -P MainPID")})" != {pid}'
      )
      assert machine.succeed(userctl("show codex-remote -P NRestarts")).strip() == "1"
      machine.succeed(userctl("stop codex-remote"))
      machine.succeed(f"test -f {state}/stopped")

      machine.wait_until_succeeds("test -s '/home/developer/General Work/started' && test -s /home/developer/project/started")
      general = machine.succeed("cat '/home/developer/General Work/started'").splitlines()
      assert general == ["remote-control", "--spawn", "same-dir", "--capacity", "32",
                         "developer", "${lib.getExe vmPkgs.git}", "from-file", "1"]
      project = machine.succeed("cat /home/developer/project/started").splitlines()
      assert project == ["remote-control", "--spawn", "worktree", "--name", "Project 'quoted' 100%",
                         "--capacity", "8", "--no-create-session-in-dir", *general[-4:]]
      machine.succeed(userctl("stop claude-code-remote-project"))
      machine.succeed("test -f /home/developer/project/stopped")
      machine.succeed(userctl("is-active claude-code-remote"))
    '';
  };
}
