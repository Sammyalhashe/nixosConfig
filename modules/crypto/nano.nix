{
  config,
  lib,
  ...
}:

let
  cfg = config.host;
  xmrig = lib.getExe config.services.xmrig.package;
  minerConfig = config.sops.templates."xmrig-nano.json".path;
in
{
  config = lib.mkIf cfg.enableNanoMining {
    assertions = [
      {
        assertion = !cfg.enableMoneroMining;
        message = "host.enableNanoMining and host.enableMoneroMining both drive the one xmrig service; enable only one.";
      }
    ];

    sops.secrets.NANO_ADDRESS = { };
    # services.xmrig.settings lands in the world-readable store, so sops renders the config instead.
    sops.templates."xmrig-nano.json" = {
      content = builtins.toJSON {
        autosave = false;
        cpu = {
          enabled = true;
          huge-pages = true;
          # About half the threads, so the desktop stays usable.
          max-threads-hint = 50;
        };
        opencl.enabled = false;
        cuda.enabled = false;
        # NanSwap pays out in XNO to the address used as the login.
        pools = [
          {
            url = "xmrig.nanswap.com:3333";
            algo = "rx/0";
            user = config.sops.placeholder.NANO_ADDRESS;
            pass = "x";
            keepalive = true;
          }
        ];
      };
      restartUnits = [ "xmrig.service" ];
    };

    services.xmrig.enable = true;

    systemd.services.xmrig.serviceConfig = {
      ExecStartPre = lib.mkForce "${xmrig} --config=${minerConfig} --dry-run";
      ExecStart = lib.mkForce "${xmrig} --config=${minerConfig}";
      Nice = 19;
      CPUSchedulingPolicy = "idle";
    };

    # RandomX's 2 GiB dataset plus per-thread scratchpads, in 2 MiB pages.
    boot.kernel.sysctl."vm.nr_hugepages" = 1280;
  };
}
