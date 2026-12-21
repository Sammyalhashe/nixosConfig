{
  config,
  pkgs,
  ...
}:
let
  tlsDir = "/var/lib/kanidm-tls";
  port = 8443;
in
{
  # Nginx Proxy Manager terminates public TLS; kanidm insists on its own, so it serves a self-signed cert.
  systemd.services.kanidm-selfsigned-cert = {
    description = "Generate kanidm's self-signed TLS certificate";
    requiredBy = [ "kanidm.service" ];
    before = [ "kanidm.service" ];
    unitConfig.ConditionPathExists = "!${tlsDir}/key.pem";
    serviceConfig.Type = "oneshot";
    path = [ pkgs.openssl ];
    script = ''
      install -d -m 0750 -o kanidm -g kanidm ${tlsDir}
      openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 3650 \
        -subj /CN=auth.salh.xyz \
        -addext subjectAltName=DNS:auth.salh.xyz,DNS:localhost \
        -addext basicConstraints=critical,CA:FALSE \
        -keyout ${tlsDir}/key.pem -out ${tlsDir}/chain.pem
      chown kanidm:kanidm ${tlsDir}/key.pem ${tlsDir}/chain.pem
      chmod 0400 ${tlsDir}/key.pem
    '';
  };

  sops.secrets.vaultwarden_sso_client_secret.owner = "kanidm";
  sops.secrets.roleradar_sso_client_secret.owner = "kanidm";
  sops.secrets.kanidm_idm_admin_password.owner = "kanidm";

  services.kanidm = {
    package = pkgs.kanidmWithSecretProvisioning_1_12;

    server = {
      enable = true;
      settings = {
        domain = "auth.salh.xyz";
        origin = "https://auth.salh.xyz";
        bindaddress = "0.0.0.0:${toString port}";
        tls_chain = "${tlsDir}/chain.pem";
        tls_key = "${tlsDir}/key.pem";
      };
    };

    # The CLI builds credential reset links from this uri, so it must be the public one.
    client = {
      enable = true;
      settings.uri = "https://auth.salh.xyz";
    };

    provision = {
      enable = true;
      # Without a fixed password, provisioning resets idm_admin's to a random one on every restart.
      idmAdminPasswordFile = config.sops.secrets.kanidm_idm_admin_password.path;
      persons.salhashemi2 = {
        displayName = "Sammy Al Hashemi";
        mailAddresses = [ "sammy@salh.xyz" ];
      };
      persons.yalhash = {
        displayName = "Yousef Al Hashemi";
        mailAddresses = [ "yousefalhashemi20@gmail.com" ];
      };
      groups.vaultwarden_users.members = [ "salhashemi2" ];
      systems.oauth2.vaultwarden = {
        displayName = "Vaultwarden";
        originUrl = "https://vaultwarden.salh.xyz/identity/connect/oidc-signin";
        originLanding = "https://vaultwarden.salh.xyz";
        basicSecretFile = config.sops.secrets.vaultwarden_sso_client_secret.path;
        preferShortUsername = true;
        scopeMaps.vaultwarden_users = [
          "openid"
          "email"
          "profile"
        ];
      };
      groups.roleradar_users.members = [
        "salhashemi2"
        "yalhash"
      ];
      systems.oauth2.roleradar = {
        displayName = "RoleRadar";
        originUrl = "https://salh.cloudflareaccess.com/cdn-cgi/access/callback";
        originLanding = "https://roleradar.salh.xyz";
        basicSecretFile = config.sops.secrets.roleradar_sso_client_secret.path;
        preferShortUsername = true;
        scopeMaps.roleradar_users = [
          "openid"
          "email"
          "profile"
        ];
      };
    };
  };

  # The Nginx Proxy Manager container reaches kanidm over the host's LAN address.
  networking.firewall.allowedTCPPorts = [ port ];
}
