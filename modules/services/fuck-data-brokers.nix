{
  config,
  lib,
  pkgs,
  ...
}:

# Opt-in: installs the fuck-data-brokers CLI and (optionally) runs the weekly
# `auto` cycle: refresh the list, write letters, send them and read replies.
let
  cfg = config.host.enableFuckDataBrokers;
  auto = config.host.fuckDataBrokersAutoWeekly;
  user = config.host.username;
  pkg = pkgs.callPackage ../../pkgs/fuck-data-brokers.nix { };

  # Fastmail. The letters' address (set in `fuck-data-brokers setup`) can be an
  # alias; logging in still needs the account's own login.
  mailEnv = {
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
    description = "Fastmail login the weekly run signs in with (FDB_SMTP_USER).";
  };

  config = lib.mkIf cfg {
    environment.systemPackages = [ pkg ];

    assertions = [
      {
        assertion = !auto || config.host.fuckDataBrokersSmtpUser != null;
        message = "host.fuckDataBrokersAutoWeekly needs host.fuckDataBrokersSmtpUser (the Fastmail login).";
      }
    ];

    sops.secrets.fuck-data-brokers-fm-ap = lib.mkIf auto { owner = user; };
    sops.templates."fuck-data-brokers.env" = lib.mkIf auto {
      owner = user;
      content = "FDB_SMTP_PASS=${config.sops.placeholder.fuck-data-brokers-fm-ap}";
    };

    # Runs as the user so it shares ~/.fuck_data_brokers with interactive use.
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
  };
}
