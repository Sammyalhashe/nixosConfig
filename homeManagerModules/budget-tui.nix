{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.programs.budget-tui;
  backend = cfg.backend;
  pkg = inputs.budget-backend.packages.${pkgs.stdenv.hostPlatform.system}.default;
  # main.exe writes budget.db in its working directory, which the unit sets to
  # the service state dir. PLAID_* come from the encrypted secrets file; the
  # age key is the user's SSH key, same as the budget repo's devenv.
  startBackend = pkgs.writeShellScript "budget-backend" ''
    set -euo pipefail
    key="$HOME/.ssh/id_ed25519"
    if [ ! -f "$key" ]; then
      echo "budget-backend: SSH key not found at $key" >&2
      exit 1
    fi
    export SOPS_AGE_KEY="$(${pkgs.ssh-to-age}/bin/ssh-to-age -private-key < "$key")"
    eval "$(
      ${pkgs.sops}/bin/sops -d --output-type json ${lib.escapeShellArg backend.secretsFile} \
        | ${pkgs.jq}/bin/jq -r 'to_entries[] | select(.key | test("^PLAID_")) | "export \(.key)=\(.value | @sh)"'
    )"
    unset SOPS_AGE_KEY
    export PLAID_ENV=${lib.escapeShellArg backend.plaidEnv}
    export PORT=${toString backend.port}
    ${lib.optionalString (backend.webhookUrl != null) ''
      export PLAID_WEBHOOK_URL=${lib.escapeShellArg backend.webhookUrl}
    ''}
    exec ${pkg}/bin/main.exe
  '';
  # The flake installs the lambda-term client as tui.exe next to the server.
  wrapped = pkgs.writeShellScriptBin "budget-tui" ''
    export BUDGET_BACKEND_URL=''${BUDGET_BACKEND_URL:-${lib.escapeShellArg cfg.backendUrl}}
    ${lib.optionalString backend.enable ''
      if ${pkgs.systemd}/bin/systemctl --user cat budget-backend.service >/dev/null 2>&1; then
        ${pkgs.systemd}/bin/systemctl --user start budget-backend.service
        i=0
        while [ "$i" -lt 25 ]; do
          if ${pkgs.curl}/bin/curl -sf -o /dev/null --max-time 1 "$BUDGET_BACKEND_URL/"; then
            break
          fi
          i=$((i + 1))
          sleep 0.2
        done
      fi
    ''}
    exec ${pkg}/bin/tui.exe "$@"
  '';
in
{
  options.programs.budget-tui = {
    enable = lib.mkEnableOption "budget TUI client";

    backendUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:5000";
      description = "Budget backend the TUI talks to. BUDGET_BACKEND_URL overrides this.";
    };

    backend = {
      enable = lib.mkEnableOption "user systemd service that runs the budget backend";

      port = lib.mkOption {
        type = lib.types.port;
        default = 5000;
        description = "Port the backend listens on. The server binds 0.0.0.0; the host firewall still blocks other machines.";
      };

      plaidEnv = lib.mkOption {
        type = lib.types.str;
        default = "sandbox";
        description = "PLAID_ENV passed to the backend. The budget repo's devenv uses sandbox.";
      };

      secretsFile = lib.mkOption {
        type = lib.types.path;
        default = inputs.budget-backend.outPath + "/secrets.yaml";
        description = "sops file with PLAID_CLIENT_ID and PLAID_SECRET. Decrypted at start with ~/.ssh/id_ed25519.";
      };

      webhookUrl = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional PLAID_WEBHOOK_URL. Without it, the TUI falls back to polling.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    programs.budget-tui.backendUrl = lib.mkIf backend.enable (
      lib.mkDefault "http://127.0.0.1:${toString backend.port}"
    );

    home.packages = [ wrapped ];

    systemd.user.services.budget-backend = lib.mkIf backend.enable {
      Unit = {
        Description = "Budget backend";
        After = [ "network-online.target" ];
        Wants = [ "network-online.target" ];
      };
      Service = {
        Type = "simple";
        Restart = "on-failure";
        RestartSec = "5s";
        StateDirectory = "budget-backend";
        WorkingDirectory = "%S/budget-backend";
        ExecStart = startBackend;
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
