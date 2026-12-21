{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  # Home directories on oldboy that the unprivileged `hermes` service user may
  # read and write, through the ownership-mapped views below.
  sharedDirs = [
    "/home/salhashemi2/nixosConfig"
    "/home/salhashemi2/projects"
  ];

  # bindfs view of a shared dir: salhashemi2's files appear as hermes's, and
  # whatever hermes writes lands on disk as salhashemi2:users, whatever its mode.
  hermesView = dir: "/var/lib/hermes-views${dir}";

  oldboyLanAddress = (import ../../../hosts.nix).oldboy.ip;

  # The same skills bundle the interactive harnesses get via the ai-skills
  # home-manager module. `<pkg>/claude` holds one directory per skill, each with
  # a SKILL.md; hermes walks the tree for SKILL.md files.
  aiSkills = inputs.ai-skills.packages.${pkgs.stdenv.hostPlatform.system}.ai-skills;

  # Hermes only needs `garmin <path>` (see skills/garmin-connect), never the API
  # key or the short-lived token, and requests can only reach Garmin's API host.
  garmin = pkgs.writeShellApplication {
    name = "garmin";
    runtimeInputs = [ pkgs.curl ];
    text = ''
      if [ $# -ne 1 ] || [[ $1 != /* ]]; then
        echo "usage: garmin '/service/path?query'" >&2
        exit 2
      fi
      base=https://personal.connectapi.garmin.com
      token=$(curl -sSf -X POST "$base/personalapitoken-service/personal-api/personal-api-key/token" \
        -H "Authorization: ApiKey $GARMIN_API_KEY")
      curl -sSf "$base$1" -H "Authorization: Bearer $token"
    '';
  };

  # Recurring jobs report through `notify` (see skills/ntfy-notify) instead of
  # Telegram; it can only publish to the hermes topic, and never shows the token.
  notify = pkgs.writeShellApplication {
    name = "notify";
    runtimeInputs = [ pkgs.curl ];
    text = ''
      if [ $# -lt 2 ] || [ $# -gt 3 ]; then
        echo "usage: notify TITLE MESSAGE [TAGS]" >&2
        exit 2
      fi
      curl -fsS --max-time 20 -H "Authorization: Bearer $NTFY_HERMES_TOKEN" -H "Markdown: yes" \
        --url-query "title=$1" --url-query "tags=''${3:-robot}" \
        --data-binary "$2" https://ntfy.salh.xyz/hermes > /dev/null
      echo "sent"
    '';
  };

  hermesCfg = config.services.hermes-agent;
  # Same derivation the module runs, so the CLI keeps the messaging extras.
  hermesPackage = hermesCfg.package.override {
    inherit (hermesCfg) extraPythonPackages extraDependencyGroups;
  };

  # Run as the service user: Hermes resets its home to 0700 and would leave files
  # owned by whoever ran the CLI, so sharing it through the group doesn't hold.
  hermesCli = pkgs.writeShellApplication {
    name = "hermes";
    text = ''
      [ -r . ] || cd ${hermesCfg.workingDirectory}
      exec /run/wrappers/bin/sudo -u ${hermesCfg.user} -- ${pkgs.coreutils}/bin/env \
        HOME=${hermesCfg.stateDir} HERMES_HOME=${hermesCfg.stateDir}/.hermes HERMES_MANAGED=true \
        ${hermesPackage}/bin/hermes "$@"
    '';
  };
in
{

  # 1. Tell sops-nix to decrypt your existing openrouter secret
  sops.secrets.openrouter_api_key = {
    # Automatically restarts the agent if you rotate the key in sops
    restartUnits = [ "hermes-agent.service" ];
  };

  # Kept for reference; clinepass is defined but no longer referenced (cost).
  sops.secrets.CLINE_HERMES_API_KEY = {
    restartUnits = [ "hermes-agent.service" ];
  };

  sops.secrets.VENICE_API_KEY = {
    restartUnits = [ "hermes-agent.service" ];
  };

  sops.secrets.telegram_bot_token = {
    # Automatically restarts the agent if you rotate the key in sops
    restartUnits = [ "hermes-agent.service" ];
  };

  sops.secrets.captain_of_mothership_token = {
    # Automatically restarts the agent if you rotate the key in sops
    restartUnits = [ "hermes-agent.service" ];
  };

  sops.secrets.brave_api_key = {
    # Automatically restarts the agent if you rotate the key in sops
    restartUnits = [ "hermes-agent.service" ];
  };

  # HA-MCP exposes its MCP endpoint as a secret webhook URL — the URL *is* the
  # credential, so it must not land in the world-readable Nix store via
  # `settings` below.
  sops.secrets.ha_mcp_webhook_url = {
    # Automatically restarts the agent if you rotate the key in sops
    restartUnits = [ "hermes-agent.service" ];
  };

  sops.secrets.fastmail_hermes_api_key = {
    # Automatically restarts the agent if you rotate the key in sops
    restartUnits = [ "hermes-agent.service" ];
  };

  sops.secrets.typesafe_hermes_api_key = {
    # Automatically restarts the agent if you rotate the key in sops
    restartUnits = [ "hermes-agent.service" ];
  };

  sops.secrets.garmin_api_key = {
    restartUnits = [ "hermes-agent.service" ];
  };

  sops.secrets.NTFY_HERMES_TOKEN = {
    restartUnits = [ "hermes-agent.service" ];
  };

  # Coinbase CDP credentials for hermes
  sops.templates."hermes-coinbase-key" = {
    content = ''
      {
        "name": "${config.sops.placeholder.cb_hardware_maker_org_name}",
        "privateKey": "${config.sops.placeholder.cb_hardware_maker_key}"
      }
    '';
    owner = "hermes";
    path = "/var/lib/hermes/coinbase_api_key.json";
    restartUnits = [ "hermes-agent.service" ];
  };

  sops.secrets.hermes_dashboard_password_hash = {
    restartUnits = [ "hermes-backend.service" ];
  };

  sops.secrets.hermes_dashboard_secret = {
    restartUnits = [ "hermes-backend.service" ];
  };

  # 2. Use a sops template to dynamically generate a systemd-compatible env file
  sops.templates."hermes-agent-secrets.env".content = ''
    OPENROUTER_API_KEY="${config.sops.placeholder.openrouter_api_key}"
    TELEGRAM_BOT_TOKEN="${config.sops.placeholder.captain_of_mothership_token}"
    # You can append other API keys here later (e.g., Alpaca, E-Trade, Finnhub)
    TELEGRAM_ALLOWED_USERS="8555669756"
    HERMES_MAX_TOKENS=8192
    BRAVE_SEARCH_API_KEY="${config.sops.placeholder.brave_api_key}"
    CLINEPASS_API_KEY="${config.sops.placeholder.CLINE_HERMES_API_KEY}"
    VENICE_API_KEY="${config.sops.placeholder.VENICE_API_KEY}"
    COMPOSIO_API_KEY="${config.sops.placeholder.composio_api_key}"
    HA_MCP_URL="${config.sops.placeholder.ha_mcp_webhook_url}"
    GATEWAY_ALLOW_ALL_USERS=true
    FASTMAIL_API_KEY="${config.sops.placeholder.fastmail_hermes_api_key}"
    TYPESAFE_API_KEY="${config.sops.placeholder.typesafe_hermes_api_key}"
    GARMIN_API_KEY="${config.sops.placeholder.garmin_api_key}"
    NTFY_HERMES_TOKEN="${config.sops.placeholder.NTFY_HERMES_TOKEN}"
    HERMES_DASHBOARD_BASIC_AUTH_USERNAME="salhashemi2"
    # Single quotes: the scrypt hash is full of `$`, which must not be expanded.
    HERMES_DASHBOARD_BASIC_AUTH_PASSWORD_HASH='${config.sops.placeholder.hermes_dashboard_password_hash}'
    HERMES_DASHBOARD_BASIC_AUTH_SECRET="${config.sops.placeholder.hermes_dashboard_secret}"
  '';

  # 3. Configure the Hermes Agent Service
  services.hermes-agent = {
    enable = true;

    package = inputs.hermes-agent.packages.${pkgs.stdenv.hostPlatform.system}.default;

    environmentFiles = [
      config.sops.templates."hermes-agent-secrets.env".path
    ];

    extraDependencyGroups = [ "messaging" ];

    # Backend for Hermes Desktop and the Android app. Binding the LAN address
    # engages the username/password gate; requests must use this exact host.
    backend = {
      mode = "dashboard";
      host = oldboyLanAddress;
      port = 9119;
    };

    settings = {
      # Active provider + model. `provider`/`model` are plain strings, matching
      # the shape used in fallback_providers / auxiliary below.
      # Venice (Pro subscription) is the active provider; OpenRouter and clinepass
      # are kept below as reference but unreferenced, since they bill per call.
      provider = "custom:venice";
      model = "claude-haiku-5-5";
      # provider = "openrouter";
      # model = "anthropic/claude-haiku-5.5";

      mcp_servers = {
        composio = {
          url = "https://connect.composio.dev/mcp";
          headers = {
            "x-consumer-api-key" = "\${COMPOSIO_API_KEY}";
          };
          connect_timeout = 60;
          timeout = 180;
        };
        robinhood-trading = {
          url = "https://agent.robinhood.com/mcp/trading";
          auth = "oauth"; # Automatically coordinates PKCE dynamic registration & background token refreshes
        };
        home-assistant = {
          # HA-MCP custom component (homeassistant-ai/ha-mcp), not HA's built-in
          # /api/mcp — the custom one also covers automations, dashboards,
          # traces and logs. Secret webhook URL comes from the env file.
          url = "\${HA_MCP_URL}";
          connect_timeout = 30;
          timeout = 180;
        };
        seats-aero = {
          # Anonymous access: cached award searches up to 60 days out.
          url = "https://seats.aero/mcp";
          connect_timeout = 30;
          timeout = 120;
        };
        fastmail = {
          url = "https://api.fastmail.com/mcp";
          headers = {
            # Note the literal "Bearer " string before the variable interpolation
            Authorization = "Bearer \${FASTMAIL_API_KEY}";
          };
        };
      };

      # Skills from the flake are read-only extras: hermes scans these dirs in
      # addition to /var/lib/hermes/.hermes/skills, so skills it installs at
      # runtime still land in the state dir and win on name collisions.
      skills = {
        external_dirs = [
          "${aiSkills}/claude"
          "${./skills}"
        ];
      };

      web = {
        backend = "brave-free";
      };

      fallback_providers = [
        {
          provider = "custom:venice";
          model = "deepseek-v4-pro";
        }
        {
          # Free local model on mothership's LiteLLM, last-resort fallback.
          provider = "custom:mothership";
          model = "qwen4";
        }
        # Kept for reference (billed per call, disabled):
        # {
        #   provider = "openrouter";
        #   model = "deepseek/deepseek-v4-flash";
        # }
        # {
        #   provider = "custom:clinepass";
        #   model = "cline-pass/qwen3.7-max";
        # }
      ];

      custom_providers = [
        {
          name = "venice";
          base_url = "https://api.venice.ai/api/v1";
          key_env = "VENICE_API_KEY";
          models = [
            "claude-haiku-5-5"
            "deepseek-v4-pro"
            "qwen3-coder-480b-a35b-instruct-turbo"
            "kimi-k3-1-pro"
            "qwen-3-8-flash"
          ];
        }
        # Kept for reference; unreferenced above, so it is never called (cost).
        {
          name = "clinepass";
          base_url = "https://api.cline.bot/api/v1";
          key_env = "CLINEPASS_API_KEY"; # Tells Hermes to pull CLINEPASS_API_KEY from .env
          models = [
            "cline-pass/qwen3.7-max"
            "cline-pass/deepseek-v4-pro"
            "cline-pass/glm-5.2"
          ];
        }
        {
          name = "mothership";
          base_url = "http://mothership.salh.xyz:4000/v1";
          api_key = "none";
          models = [
            "qwen4"
            "qwen4-fast"
          ];
        }
      ];

      # High-volume helper calls run on the free local model, not a paid API.
      auxiliary = {
        compression = {
          provider = "custom:mothership";
          model = "qwen4-fast";
        };
        web_extract = {
          provider = "custom:mothership";
          model = "qwen4-fast";
        };
        title_generation = {
          provider = "custom:mothership";
          model = "qwen4-fast";
        };
      };

      terminal = {
        backend = "local";
        # Canonical working-directory setting (replaces the deprecated
        # MESSAGING_CWD env var, which the module still sets and we unset below).
        cwd = config.services.hermes-agent.workingDirectory;
      };

      gateway = {
        platforms = {
          telegram = {
            enabled = true;
          };
        };
      };
    };

    extraPackages = with pkgs; [
      python3
      python3Packages.pip
      nodejs
      jq
      garmin
      notify
    ];
  };

  # 4. Inject the generated environment file into the Hermes systemd service
  systemd.services.hermes-agent = {

    # config.yaml is written by the hermes module's activation script, which
    # deep-merges these settings into the existing file so keys hermes owns at
    # runtime (skills.disabled, streaming, …) survive. Copying the generated
    # file over it here would wipe those, so we only mirror the restart: the
    # unit has to change for systemd to pick up a settings edit.
    restartTriggers = [
      (builtins.hashString "sha256" (builtins.toJSON config.services.hermes-agent.settings))
    ];

    preStart = ''
      # Set up Coinbase CLI default environment from the hardware maker key
      if [ ! -f /var/lib/hermes/.config/coinbase/config.json ]; then
        ${pkgs.nodejs}/bin/npx -y @coinbase/coinbase-cli env hermes \
          --key-file /var/lib/hermes/coinbase_api_key.json \
          --url https://api.coinbase.com \
          --allow-plaintext-secrets || true
      fi
    '';

    environment.PYTHONPATH = "${pkgs.python3Packages.python-telegram-bot}/${pkgs.python3.sitePackages}";

    # The hermes-agent module still sets the deprecated MESSAGING_CWD env var;
    # unset it (the value now lives in settings.terminal.cwd → config.yaml).
    environment.MESSAGING_CWD = lib.mkForce null;

    serviceConfig = {
      EnvironmentFile = [ config.sops.templates."hermes-agent-secrets.env".path ];
      TimeoutStopSec = "240s";
      # The hermes-agent module sets ProtectSystem=strict, which makes the whole
      # filesystem read-only except a few paths — so POSIX ACLs alone won't allow
      # writes. These entries merge with the module's ReadWritePaths
      # (/var/lib/hermes*) to permit writes into the shared home directories.
      ReadWritePaths = sharedDirs;
      # Inside the service only, each shared dir is replaced by its mapped view.
      BindPaths = map (dir: "${hermesView dir}:${dir}") sharedDirs;
    };
    unitConfig.RequiresMountsFor = map hermesView sharedDirs;

  };

  # Agent commands started from the app must see the same shared dirs as the gateway.
  systemd.services.hermes-backend = {
    serviceConfig = {
      EnvironmentFile = [ config.sops.templates."hermes-agent-secrets.env".path ];
      ReadWritePaths = sharedDirs;
      BindPaths = map (dir: "${hermesView dir}:${dir}") sharedDirs;
    };
    unitConfig.RequiresMountsFor = map hermesView sharedDirs;
  };

  networking.firewall.allowedTCPPorts = [ config.services.hermes-agent.backend.port ];

  environment.systemPackages = [ hermesCli ];

  system.fsPackages = [ pkgs.bindfs ];
  fileSystems = lib.listToAttrs (
    map (
      dir:
      lib.nameValuePair (hermesView dir) {
        device = dir;
        fsType = "fuse.bindfs";
        noCheck = true;
        options = [
          "map=salhashemi2/hermes:@users/@hermes"
          "x-systemd.requires-mounts-for=${dir}"
          "nofail"
        ];
      }
    ) sharedDirs
  );

  # 5. Let hermes reach the shared dirs (now bind-mounted views) without
  #    exposing the rest of the home directory.
  systemd.tmpfiles.rules = [
    # Enforce 0711 mode so the ACL mask permits directory traversal
    "z /home/salhashemi2 0711 salhashemi2 users - -"
    # Ensure the shared projects dir exists (nixosConfig already does).
    "d /home/salhashemi2/projects 0755 salhashemi2 users - -"
    # Traverse-only into the home root: descend to the shared subdirs without
    # being able to list or read anything else in the home directory.
    "a+ /home/salhashemi2 - - - - u:hermes:x"
  ];
}
