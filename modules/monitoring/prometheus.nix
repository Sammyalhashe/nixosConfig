{ config, lib, ... }:
let
  hosts = import ../../hosts.nix;
  scrapedHosts = lib.filterAttrs (_: h: h.ip != null) hosts;
  gpuHosts = [ "homebase" ];
  target = port: name: {
    targets = [ "${hosts.${name}.ip}:${toString port}" ];
    labels.host = name;
  };
in
lib.mkIf config.host.enableMonitoring {
  services.prometheus = {
    enable = true;
    port = 9090;
    retentionTime = "30d";

    scrapeConfigs = [
      {
        job_name = "node";
        static_configs = map (target 9100) (lib.attrNames scrapedHosts);
      }
      {
        job_name = "nvidia_gpu";
        static_configs = map (target 9835) gpuHosts;
      }
    ];
  };
}
