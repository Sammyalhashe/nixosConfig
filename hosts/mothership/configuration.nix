{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
let
  user = config.host.username;
in
{
  imports = [
    ./hardware-configuration.nix
    # --- TIERED LLM SERVICES ---
    # Import the modular service definitions (Gemma, Qwen, LiteLLM, etc.)
    ../../modules/ai/llm-services
    ./portfolio-report
    ./near-wallet
    ../../modules/ai/goose.nix
    # --- BITCOIN / LIGHTNING ---
    # Host-scoped: nix-bitcoin's secrets module asserts unconditionally, so
    # importing it from ../../modules would break every other host.
    ../../modules/crypto/lightning.nix
    ./cachix-push.nix
  ];

  # Headless AI machine: no desktop/GUI is ever built or installed.
  # Default to server/headless mode (what systemd-boot loads)
  host.enableBluetooth = true;
  host.isHeadless = true;
  host.enableGreetd = false;

  # The resident llama-server holds ~70G of RAM as GPU memory (GTT), so the
  # default 32 jobs x all cores OOM'd push-to-cachix building homebase.
  nix.settings = {
    max-jobs = 2;
    cores = 8;
    builders-use-substitutes = true;
  };

  # Build aarch64 (filestore) natively on the Pi.
  nix.distributedBuilds = true;
  nix.buildMachines = [
    {
      hostName = "filestore";
      sshUser = "nix-ssh";
      protocol = "ssh-ng";
      system = "aarch64-linux";
      sshKey = "/etc/ssh/ssh_host_ed25519_key";
      publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSU9BT2RTcDltdjhFTjdSM0VQV1B6cGx6OHMzN0dzN2lZN2x6bmltTlIxVmw=";
      maxJobs = 1;
      speedFactor = 2;
      supportedFeatures = [ "big-parallel" ];
    }
  ];
  # Without aarch64 here, Nix waits for filestore's slot instead of falling back to
  # hours of qemu; boot.binfmt below still registers the emulator for running binaries.
  nix.settings.extra-platforms = lib.mkForce [ "i686-linux" ];

  # The pipeline builds every host here, and those outputs are already on
  # Cachix, so collect daily rather than weekly (still keeping 7 days of rollback).
  nix.gc.dates = lib.mkForce "daily";

  # Let Sparrow on homebase/starship/ryoku use this node instead of a public
  # server. Firewall holes live in modules/crypto/lightning.nix.
  host.exposeBitcoinToLan = true;

  # Lightning wallets reach LND over the picloud tunnel's private-network route
  # for 11.125.37.0/24, so LND's TLS is end-to-end and nothing is published to
  # the internet. Run `lndconnect --host=11.125.37.101` on this host to pair.
  host.exposeLndToLan = true;
  host.lndLanAddress = "11.125.37.101";

  # Kaspa full node. This is the daemon, not the GTK wallet in kaspa-ng.nix,
  # which could not run on a headless host.
  host.enableKaspad = true;

  # Serve the DAG to Kaspa NG on homebase/starship/ryoku so they do not each
  # sync their own. Firewall holes live in modules/crypto/kaspad.nix.
  host.exposeKaspaToLan = true;

  # Avalanche node, the base for staking as a validator. P2P port is opened in
  # modules/crypto/avalanchego.nix; forward 9651 on the router.
  host.enableAvalanchego = false;

  # Liana. This host is headless, so modules/crypto/liana.nix installs lianad
  # (the daemon) rather than the GUI -- see the comment there.
  host.enableLiana = true;

  host.homeManagerHostname = "mothership";
  home-manager.users.${config.host.username}.imports = [ ./home.nix ];

  boot = {
    initrd.kernelModules = [ "amdgpu" ];
    kernelPackages = pkgs.linuxPackages_latest;
    kernelParams = [
      # GPU kernel params live with the backend module: amd_iommu=off and the
      # unified-memory sizing are shared in backend/default.nix, while the
      # KFD-only workarounds (amdgpu.cwsr_enable=0, amdgpu.runpm=0) are in
      # backend/rocm.nix and drop automatically under Vulkan.
      "amdgpu.gpu_recovery=1"
      "initcall_blacklist=simpledrm_platform_driver_init"

      # --- STRIX HALO HARDWARE FIXES (GFX 11.5.1) ---
      "amdgpu.sg_display=1" # Allows non-contiguous memory for display (Prevents -12 pin errors)
      "amdgpu.dcfeaturemask=0x0" # Disable PSR (Prevents pageflip timeouts on high-refresh panels)
      "amdgpu.dcdebugmask=0x10" # Disable unstable DC features
      "amdgpu.abmlevel=0" # Prevents panel backlight interference

      # Unified-memory sizing is owned by services.llm-services.backend.gttSizeMiB.
    ];
    kernel.sysctl = {
      "vm.swappiness" = 10;
      "vm.overcommit_memory" = 1;
      "vm.nr_hugepages" = 1024;
      "net.ipv4.tcp_fastopen" = 3;
      "vm.min_free_kbytes" = 1048576; # 1GB reserve to prevent fragmentation stalls during heavy inference
    };
  };

  environment.variables = {
    PLAYWRIGHT_BROWSERS_PATH = "${pkgs.playwright-driver.browsers}";
    PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "1";
  };

  # --- LOCAL AI STACK CONFIGURATION ---
  # These services provide local OpenAI-compatible endpoints for Open WebUI and OpenClaw
  # Local GPU inference backend (Strix Halo / gfx1151); these two switch the
  # whole llama.cpp stack. Vulkan (RADV) is upstream's recommended backend for
  # gfx1151 on stability grounds — see https://strix-halo-toolboxes.com/ — but
  # not the faster one: ROCm ties on token generation (1.00x) and leads on
  # prefill by 1.34x at depth 0, 1.41x at 32k, 2.37x at 64k. ROCm is selected
  # because agent harnesses send long prompts, where prefill dominates; flip
  # these two back if ROCm proves unstable.
  services.llm-services.backend.enableRocm = true;
  services.llm-services.backend.enableVulkan = false;

  # Models are declared in ../../modules/ai/llm-services/models/; each entry
  # generates its llama-server unit and its LiteLLM routes together.
  services.llm-services.models.qwen-flash.enable = false; # utility     - Port 8011
  services.llm-services.models.qwen3-8-flash-next.enable = false; # coding-agent - Port 8014 (replaced by qwen4)
  services.llm-services.models.qwen4-35b-a3b.enable = true; # coding-agent - Port 8014
  services.llm-services.models.qwen3-6-35b-a3b.enable = false; # coding-agent - Port 8015 (candidate replacement)

  services.llm-services.litellm.enable = true; # Proxy/Gateway - Port 4000

  # Client of the public mesh; nothing is served from this host. Peers see the
  # prompts sent to the mesh route, so use it only for non-sensitive work.
  services.mesh-llm = {
    enable = true;
    mode = "client";
    extraArgs = [ "--auto" ];
    # The LAN uses public addresses, so the private-range block misses it.
    extraBlockedNetworks = [ "11.125.37.0/24" ];
  };
  # Venice (Pro) key for the LiteLLM-routed venice models below. The service
  # reads it from the environment via os.environ/VENICE_API_KEY.
  sops.secrets.VENICE_API_KEY.restartUnits = [ "litellm.service" ];
  sops.templates."litellm-secrets.env" = {
    content = "VENICE_API_KEY=${config.sops.placeholder.VENICE_API_KEY}";
    restartUnits = [ "litellm.service" ];
  };
  systemd.services.litellm.serviceConfig.EnvironmentFile = [
    config.sops.templates."litellm-secrets.env".path
  ];

  services.llm-services.litellm.extraModels = [
    {
      # "mesh" lets the public mesh pick the model.
      model_name = "mesh";
      litellm_params = {
        model = "openai/mesh";
        api_base = "http://127.0.0.1:${toString config.services.mesh-llm.apiPort}/v1";
        api_key = "none";
      };
    }
  ]
  ++
    map
      (id: {
        model_name = id;
        litellm_params = {
          model = "openai/${id}";
          api_base = "https://api.venice.ai/api/v1";
          api_key = "os.environ/VENICE_API_KEY";
          # Venice prepends its own ~1.6k-token system prompt by default.
          extra_body.venice_parameters.include_venice_system_prompt = false;
        };
      })
      [
        "deepseek-v4-pro"
        "qwen3-coder-480b-a35b-instruct-turbo"
        "kimi-k3-1-pro"
        "claude-haiku-5-5"
        "venice-uncensored-1-2"
      ];

  powerManagement.cpuFreqGovernor = "performance";

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      vulkan-loader
      vulkan-validation-layers
    ];
  };

  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 20;
  };

  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 5;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  networking = {
    hostName = "mothership";
    networkmanager.enable = true;
    nameservers = [
      "11.125.37.98"
      "1.1.1.1"
    ];
  };

  services.resolved = {
    enable = true;
    settings = {
      Resolve = {
        DNS = "11.125.37.98";
        Domains = "~salh.xyz";
      };
    };
  };

  services.xserver.xkb = {
    layout = "us";
    options = "caps:swapescape";
  };

  users.users.${user} = {
    isNormalUser = true;
    description = "Sammy Al Hashemi";
    # Keeps the user's Rex server (home.nix) running while logged out.
    linger = true;
    extraGroups = [
      "networkmanager"
      "docker"
      "wheel"
      "video"
      "render"
      "input"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPx5JBI3FNtugjdVeb1Gg4lUEJvGa/eiZ6rnsIN/oC3f sammy@salh.xyz"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIO2hNthWiWeNoxH848/Vhdkc8jWNJw7690ZNAh8RVE9d sammy@salh.xyz"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFZKrkpzxAf0u3+fn59xouUtVHtklRuGwCwfPpR0Y8nc sammy.alhashemi@mail.utoronto.ca"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFvPyYg46ZjVElUNOR6KQOsS56Oytpn4ahgZ1Er7/lke sammy@salh.xyz"
    ];
  };

  services.getty.autologinUser = "${user}";

  environment.systemPackages = with pkgs; [
    git
    amdgpu_top
    nvtopPackages.amd
    rocmPackages.rocminfo
    vulkan-tools
    uv
    yq-go
    playwright-driver.browsers
    (python313.withPackages (
      ps: with ps; [
        litellm
        backoff
        fastapi
        uvicorn
        pydantic
        python-dotenv
        apscheduler
        uvloop
        orjson
        pyyaml
        rich
        python-multipart
        cryptography
        pyjwt
        boto3
        aiohttp
        httpx
        email-validator
      ]
    ))
    (import ../../pkgs/scripts/agent-chainer.nix { inherit pkgs; })
    gnome-keyring
    libsecret
  ];

  services.gnome.gnome-keyring.enable = true;
  services.openssh.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  virtualisation = {
    podman = {
      enable = true;
      dockerCompat = true;
      defaultNetwork.settings.dns_enabled = true;
    };
    oci-containers.backend = "podman";
  };

  networking.firewall.enable = false;
  system.stateVersion = "24.11";
}
