{ inputs, ... }:
{
  imports = [ inputs.roleradar.nixosModules.default ];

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
  };
}
