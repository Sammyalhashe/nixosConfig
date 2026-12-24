{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.host;
in
{
  config = lib.mkIf cfg.enableAvalanchego {
    # Ports (mainnet defaults):
    #   9651  staking P2P -- opened below; validators must be reachable inbound
    #   9650  HTTP API    -- loopback only (--http-host default), never opened
    #
    # The staking identity (staker.crt, staker.key, signer.key) is generated on
    # first start in /var/lib/avalanchego/staking; back it up before staking.
    systemd.services.avalanchego = {
      description = "Avalanche node (avalanchego)";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        ExecStart = lib.concatStringsSep " " [
          "${pkgs.avalanchego}/bin/avalanchego"
          "--network-id=mainnet"
          "--data-dir=/var/lib/avalanchego"
          "--public-ip-resolution-service=opendns"
        ];

        DynamicUser = true;
        StateDirectory = "avalanchego";
        Restart = "on-failure";
        RestartSec = "10s";
        LimitNOFILE = 65536;

        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        NoNewPrivileges = true;
      };
    };

    networking.firewall.allowedTCPPorts = [ 9651 ];

    environment.systemPackages = [ pkgs.avalanchego ];
  };
}
