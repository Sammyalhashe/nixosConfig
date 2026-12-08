{ config, ... }:
let
  port = 8080;
in
{
  # Aggregates Nextcloud/Fastmail calendars and tasks into one CalDAV feed (/radicale).
  # Accounts, service credentials and its encryption key live in /var/lib/task-hub.
  virtualisation.oci-containers.containers.task-hub = {
    image = "ghcr.io/sparkinman/task-hub:1.0.5";
    log-driver = "journald";
    ports = [ "${toString port}:8080" ];
    volumes = [ "/var/lib/task-hub:/data:rw" ];
    environment.TZ = config.time.timeZone;
  };

  systemd.tmpfiles.rules = [ "d /var/lib/task-hub 0700 root root -" ];

  networking.firewall.allowedTCPPorts = [ port ];
}
