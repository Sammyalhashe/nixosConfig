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
  hosts = import ../../hosts.nix;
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

  webPort = config.host.fuckDataBrokersWebPort;
  webAddress = (hosts.${config.networking.hostName} or { }).ip or null;
  stateDir = if home != null then home else "${config.users.users.${user}.home}/.fuck_data_brokers";
  # The outbox also holds the letters and send.html, so only the forms page and
  # static assets are served.
  outboxDir = "${stateDir}/outbox";
  webCaddyfile = pkgs.writeText "fuck-data-brokers-web.Caddyfile" ''
    {
      admin off
      auto_https off
    }
    :${toString webPort} {
      bind ${webAddress}
      root * ${outboxDir}
      header Cache-Control no-cache
      redir / /forms.html
      @served path /forms.html *.css *.js *.svg *.png *.jpg *.webp *.ico *.woff2
      handle @served {
        file_server
      }
      handle {
        respond 404
      }
    }
  '';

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

  options.host.fuckDataBrokersWebPort = lib.mkOption {
    type = lib.types.nullOr lib.types.port;
    default = null;
    description = "Port serving the forms page on this host's LAN address; null keeps it off.";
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
          {
            assertion = webPort == null || webAddress != null;
            message = "host.fuckDataBrokersWebPort needs this host to have an ip in hosts.nix.";
          }
        ];

        systemd.tmpfiles.rules = lib.optional (home != null) "d ${home} 0700 ${user} users - -";

        sops.secrets.fuck-data-brokers-fm-ap = {
          owner = user;
        };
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

      # Caddy reads the files on every request and the page is no-cache, so a
      # rewrite by the tool shows on the next load. LAN only, no login.
      (lib.mkIf (webPort != null) {
        systemd.tmpfiles.rules = [ "d ${outboxDir} 0700 ${user} users - -" ];
        networking.firewall.allowedTCPPorts = [ webPort ];

        systemd.services.fuck-data-brokers-web = {
          description = "Serves the fuck-data-brokers forms page";
          wantedBy = [ "multi-user.target" ];
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          environment = {
            XDG_CONFIG_HOME = "/run/fuck-data-brokers-web";
            XDG_DATA_HOME = "/run/fuck-data-brokers-web";
          };
          serviceConfig = {
            User = user;
            ExecStart = "${lib.getExe pkgs.caddy} run --config ${webCaddyfile} --adapter caddyfile";
            Restart = "on-failure";
            RestartSec = 10;
            RuntimeDirectory = "fuck-data-brokers-web";
            # Home is hidden except the outbox, read-only.
            ProtectHome = "tmpfs";
            BindReadOnlyPaths = outboxDir;
            ProtectSystem = "strict";
            PrivateTmp = true;
            PrivateDevices = true;
            NoNewPrivileges = true;
            CapabilityBoundingSet = "";
            ProtectKernelTunables = true;
            ProtectKernelModules = true;
            ProtectControlGroups = true;
            RestrictAddressFamilies = [
              "AF_INET"
              "AF_INET6"
              "AF_UNIX"
            ];
          };
        };
      })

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
