{ config, inputs, pkgs, ... }:
{
  imports = [ inputs.roleradar.nixosModules.default ];

  sops.secrets.roleradar_secret_key = { };
  sops.secrets.roleradar_mcp_token = { };
  sops.secrets.roleradar_fcm = { };
  sops.templates."roleradar-env".content = ''
    ROLERADAR_SECRET_KEY=${config.sops.placeholder.roleradar_secret_key}
    ROLERADAR_VAPID_SUBJECT=mailto:sammy@salh.xyz
    ROLERADAR_MCP_TOKEN=${config.sops.placeholder.roleradar_mcp_token}
    ROLERADAR_ACCESS_TEAM_DOMAIN=salh
    ROLERADAR_ACCESS_AUD=08143409590f1611a727f7c1574b748ae54c7b35360af874f0c04ad8fdb753d9
    ROLERADAR_ADMIN_EMAILS=sammy@salh.xyz
  '';

  # Published by the remote-managed picloud tunnel: its public hostname
  # roleradar.salh.xyz must point at http://localhost:8420, behind a Cloudflare Access policy.
  services.roleradar = {
    enable = true;
    host = "127.0.0.1";
    allowedHosts = [
      "roleradar.salh.xyz"
      "localhost"
      "127.0.0.1"
    ];
    environmentFile = config.sops.templates."roleradar-env".path;
    fcmCredentialsFile = config.sops.secrets.roleradar_fcm.path;
    cliProviders = [ "claude" "codex" ];
    extraPath = [ pkgs.claude-code pkgs.codex ];
  };
}
