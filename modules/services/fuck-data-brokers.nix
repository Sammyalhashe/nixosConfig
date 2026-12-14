{
  config,
  options,
  lib,
  pkgs,
  ...
}:

# Opt-in: installs the fuck-data-brokers CLI and (optionally) runs the weekly
# `auto` cycle: refresh the list, write letters, send them and read replies.
let
  cfg = config.host.enableFuckDataBrokers;
  auto = config.host.fuckDataBrokersAutoWeekly;
  home = config.host.fuckDataBrokersHome;
  user = config.host.username;
  unwrapped = pkgs.callPackage ../../pkgs/fuck-data-brokers.nix { };

  # Every caller (shell, timer, Hermes) shares one state directory.
  pkg =
    if home == null then
      unwrapped
    else
      pkgs.symlinkJoin {
        name = "fuck-data-brokers-wrapped";
        paths = [ unwrapped ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/fuck-data-brokers --set-default FDB_HOME ${home}
        '';
      };

  # Fastmail. The letters' address (set in `fuck-data-brokers setup`) can be an
  # alias; logging in still needs the account's own login.
  mailEnv = lib.filterAttrs (_: v: v != null) {
    FDB_SMTP_HOST = "smtp.fastmail.com";
    FDB_SMTP_PORT = "465";
    FDB_SMTP_USER = config.host.fuckDataBrokersSmtpUser;
    FDB_IMAP_HOST = "imap.fastmail.com";
    FDB_IMAP_FOLDERS = "Brokers";
  };
in
{
  options.host.enableFuckDataBrokers = lib.mkEnableOption "the fuck-data-brokers CLI (data broker opt-out letters)";

  options.host.fuckDataBrokersAutoWeekly = lib.mkEnableOption "a weekly systemd timer running `fuck-data-brokers auto --send --inbox`";

  options.host.fuckDataBrokersSmtpUser = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Fastmail login the weekly run and Hermes sign in with (FDB_SMTP_USER).";
  };

  options.host.fuckDataBrokersHome = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "State directory (FDB_HOME); null keeps the tool's ~/.fuck_data_brokers.";
  };

  config = lib.mkIf cfg (
    lib.mkMerge [
      {
        environment.systemPackages = [ pkg ];

        assertions = [
          {
            assertion = !auto || config.host.fuckDataBrokersSmtpUser != null;
            message = "host.fuckDataBrokersAutoWeekly needs host.fuckDataBrokersSmtpUser (the Fastmail login).";
          }
        ];

        systemd.tmpfiles.rules = lib.optional (home != null) "d ${home} 0700 ${user} users - -";

        sops.secrets.fuck-data-brokers-fm-ap = { owner = user; };
        sops.templates."fuck-data-brokers.env" = lib.mkIf auto {
          owner = user;
          content = "FDB_SMTP_PASS=${config.sops.placeholder.fuck-data-brokers-fm-ap}";
        };

        # Runs as the user so it shares state with interactive use.
        systemd.services.fuck-data-brokers-auto = lib.mkIf auto {
          description = "Weekly fuck-data-brokers auto cycle (refresh, write, send, read replies)";
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          environment = mailEnv;
          serviceConfig = {
            Type = "oneshot";
            User = user;
            EnvironmentFile = config.sops.templates."fuck-data-brokers.env".path;
            ExecStart = "${pkg}/bin/fuck-data-brokers auto --send --inbox";
          };
        };

        systemd.timers.fuck-data-brokers-auto = lib.mkIf auto {
          description = "Weekly trigger for fuck-data-brokers auto";
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnCalendar = "Mon *-*-* 09:00:00";
            Persistent = true;
          };
        };
      }

      # Hermes drives the tool over MCP for replies and triage. Forms stay
      # manual: the tool never fills them in, and neither does Hermes.
      (lib.optionalAttrs (options ? services.hermes-agent) (
        lib.mkIf config.services.hermes-agent.enable {
          services.hermes-agent.settings.mcp_servers.fuck-data-brokers = {
            command = "${pkg}/bin/fuck-data-brokers";
            args = [ "mcp" ];
            env = mailEnv // {
              FDB_SMTP_PASS = "\${FDB_SMTP_PASS}";
            };
            timeout = 300;
          };
          sops.templates."hermes-agent-secrets.env".content = ''
            FDB_SMTP_PASS="${config.sops.placeholder.fuck-data-brokers-fm-ap}"
          '';
        }
      ))
    ]
  );
}
