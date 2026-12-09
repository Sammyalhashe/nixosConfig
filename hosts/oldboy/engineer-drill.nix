{ config, inputs, ... }:
let
  port = 8765;
in
{
  # Shared study server; other hosts' TUIs connect to it (homeManagerModules/engineer-drill.nix).
  # Unauthenticated on the LAN; drill.salh.xyz (tunnel) requires a Cloudflare Access service token.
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
      # Models clients can pick, all routed through mothership's LiteLLM. The server reads this config too.
      settings.agent = {
        default_model = "local";
        models = {
          local = "qwen4";
          venice = "deepseek-v4-pro";
        };
      };
    };
  };
}
