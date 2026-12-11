{ config, inputs, ... }:
{
  imports = [ inputs.roleradar.nixosModules.default ];

  sops.secrets.roleradar_secret_key = { };
  sops.templates."roleradar-env".content = ''
    ROLERADAR_SECRET_KEY=${config.sops.placeholder.roleradar_secret_key}
    ROLERADAR_VAPID_SUBJECT=mailto:sammy@salh.xyz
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
  };
}
