{
  config,
  lib,
  pkgs,
  ...
}:

# Opt-in: installs the fuck-data-brokers CLI and (optionally) runs the
# weekly `auto` cycle, which refreshes the broker list and writes letters.
# Sending is left off: the tool only sends with an app password in
# FDB_SMTP_PASS, which this module does not provide.
let
  cfg = config.host.enableFuckDataBrokers;
  pkg = pkgs.callPackage ../../pkgs/fuck-data-brokers.nix { };
in
{
  options.host.enableFuckDataBrokers = lib.mkEnableOption "the fuck-data-brokers CLI (data broker opt-out letters)";

  options.host.fuckDataBrokersAutoWeekly = lib.mkEnableOption "a weekly systemd timer running `fuck-data-brokers auto` (writes letters, does not send)";

  config = lib.mkIf cfg {
    environment.systemPackages = [ pkg ];

    systemd.services.fuck-data-brokers-auto = lib.mkIf config.host.fuckDataBrokersAutoWeekly {
      description = "Weekly fuck-data-brokers auto cycle (refresh list, write letters)";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      serviceConfig = {
        Type = "oneshot";
        User = config.host.username;
        ExecStart = "${pkg}/bin/fuck-data-brokers auto";
      };
    };

    systemd.timers.fuck-data-brokers-auto = lib.mkIf config.host.fuckDataBrokersAutoWeekly {
      description = "Weekly trigger for fuck-data-brokers auto";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "Mon *-*-* 09:00:00";
        Persistent = true;
      };
    };
  };
}
