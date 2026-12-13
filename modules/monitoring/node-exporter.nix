{ config, lib, ... }:
let
  hosts = import ../../hosts.nix;
  exporters = config.services.prometheus.exporters;
  allowOnlyPrometheus = port: ''
    iptables -A nixos-fw -p tcp -s ${hosts.oldboy.ip} --dport ${toString port} -j nixos-fw-accept
  '';
in
lib.mkIf (!config.host.isWsl) {
  services.prometheus.exporters.node = {
    enable = true;
    port = 9100;
    # Added to node_exporter's defaults; drm reports AMD GPU busy and VRAM.
    enabledCollectors = [
      "systemd"
      "drm"
    ];
  };

  services.prometheus.exporters.nvidia-gpu = lib.mkIf config.host.enableNvidia {
    enable = true;
    port = 9835;
  };

  # Prometheus on oldboy is the only reader.
  networking.firewall.extraCommands =
    allowOnlyPrometheus exporters.node.port
    + lib.optionalString exporters.nvidia-gpu.enable (allowOnlyPrometheus exporters.nvidia-gpu.port);
}
