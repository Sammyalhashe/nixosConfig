{ config, inputs, ... }:
let
  port = 8765;
in
{
  # Shared study server; other hosts' TUIs connect to it (homeManagerModules/engineer-drill.nix).
  # Unauthenticated like litellm on mothership: reachable only from the LAN and the tunnel.
  networking.firewall.allowedTCPPorts = [ port ];

  home-manager.users.${config.host.username} = {
    imports = [ inputs.engineer-drill.homeManagerModules.default ];
    services.engineer-drill-server = {
      enable = true;
      host = "0.0.0.0";
      allowUnauthenticated = true;
      inherit port;
    };
    programs.engineer-drill = {
      enable = true;
      server.url = "http://127.0.0.1:${toString port}";
    };
  };
}
