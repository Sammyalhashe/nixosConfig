{ config, ... }:
{
  # Local metasearch for RoleRadar's AI discovery and interview research.
  # Set RoleRadar's "SearXNG URL" setting to http://127.0.0.1:8888.
  sops.secrets.searxng_secret_key = { };
  sops.templates."searxng-env" = {
    content = "SEARX_SECRET_KEY=${config.sops.placeholder.searxng_secret_key}";
    restartUnits = [ "searx.service" ];
  };

  services.searx = {
    enable = true;
    environmentFile = config.sops.templates."searxng-env".path;
    settings = {
      server = {
        bind_address = "127.0.0.1";
        port = 8888;
        secret_key = "$SEARX_SECRET_KEY";
        limiter = false;
      };
      search.formats = [
        "html"
        "json"
      ];
      # Brave returns host-less redirect links ("http:///go/v1/...") from here.
      engines = [
        {
          name = "brave";
          disabled = true;
        }
      ];
    };
  };
}
