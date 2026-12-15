# NixOS Configuration Repository

Multi-host NixOS configuration for my home machines, managed via Nix flakes,
home-manager, sops-nix and stylix. The work Mac is not here; it lives in the
separate bbNixosConfig repo. See [README.md](README.md) for the human-facing
overview.

## Hosts

Host metadata (LAN IP, real hostname, architecture, comin opt-out) is in
`hosts.nix`, the single source of truth consumed by the flake, deploy-rs and
the devshell.

| Host | Arch | Role | Deploys |
|------|------|------|---------|
| homebase | x86_64 | Desktop, RTX 3070: KDE, plus a Ryoku specialisation; Monero node | Manual (`comin = false`) |
| starship | x86_64 | ASUS laptop: KDE, plus Mango and Ryoku specialisations | Manual (no LAN IP) |
| mothership | x86_64 | Headless: Bitcoin/LND, Kaspa, LLM serving (llama.cpp, LiteLLM), Cachix builder | comin |
| oldboy | x86_64 | Headless: Cloudflare tunnel, Prometheus/Grafana/Loki, Hermes agent, self-hosted apps, data-broker opt-out (forms page on LAN :8099) | comin |
| filestore | aarch64 | Raspberry Pi 4: Nextcloud | comin |
| starshipwsl | x86_64 | WSL | Manual |
| homebasewsl | x86_64 | WSL | Manual |
| ryoku | x86_64 | Standalone home-manager (`homeConfigurations.ryoku`) | Manual |

## AI Agents

When working on this repo, use the **nix-ninja** agent for Nix-related tasks
(pin updates, module changes, builds).

## VCS

This repo uses **jujutsu (jj)** for version control.

- The primary bookmark is **`unstable`**. Commit as
  `Sammyalhashe <sammy@salh.xyz>`.
- Always describe commits before pushing.
- Sync workflow:
  ```
  jj git fetch
  jj describe -m "area: message"
  jj bookmark set unstable -r @
  jj git push
  ```

## Deploy pipeline

Pushing `unstable` deploys, so push only when the change is meant to go live.

1. mothership's `push-to-cachix` timer (every 15 minutes) builds every host
   and pushes the closures to Cachix.
2. It then advances the `deployed` bookmark. Never move `deployed` by hand.
3. comin on each host with a LAN IP (and no `comin = false`) pulls `deployed`
   and switches.

Watch progress with `ssh mothership journalctl -u push-to-cachix`. homebase
must be rebuilt on the machine:
`sudo nixos-rebuild switch --flake github:Sammyalhashe/nixosConfig/unstable#homebase`.

## Pins (tack)

Inputs are tack pins in `.tack/pins.toml`, locked in `.tack/pins.lock.json`;
there is no `flake.lock` to update. `flake.nix` reads them via
`import ./.tack`.

- Update by group or pin, never with a bare `tack update`:
  `tack update <group>`, `tack update <pin>`; preview with `tack look <group>`.
- Groups: `base`, `tooling`, `desktop`, `cli`, `ai`, `homelab`, `finance`
  (membership and rationale in the README).
- `nix-bitcoin` is frozen and in no group; move it only when asked.
- `hermes-agent` is pinned to a tag, and the Bloomberg proxy blocks its
  download, so update the `ai` group from a home machine.
- New files must be tracked (`jj` snapshots them) before flake evaluation sees them.

## Building & Validation

### Check the flake
```
nix flake check
```

### Build or switch a host
```
nix eval .#nixosConfigurations.<host>.config.system.build.toplevel.drvPath
sudo nixos-rebuild test --flake .#<host>
sudo nixos-rebuild switch --flake .#<host>
```

`<host>` is one of `starship`, `starshipwsl`, `mothership`, `homebase`,
`homebasewsl`, `oldboy`, `filestore`. The standalone profile is
`home-manager switch --flake .#ryoku`.

### DevShell commands
numtide/devshell; `nix develop` prints the menu, `menu` shows it again.
```
check, fmt          - nix flake check, nix fmt
eval-<host>, checkX - Evaluate one host, or every host
build-<host>, buildX - Build one host, or every host
switch-<host>       - Switch locally via nh (refuses on the wrong machine)
test-<host>         - Test locally via nh
switch-ryoku        - Switch ryoku's standalone home-manager config via nh
push-<host>, push-all - Build and push to Cachix
deploy .#<host>     - deploy-rs: build locally, push closure, activate with rollback
```

## Formatting

Run `nix fmt` before committing to ensure all files are formatted correctly.

## Key Components

- **flake.nix**: outputs for every host; inputs come from `.tack`
- **hosts.nix**: host metadata (IP, hostname, system, comin opt-out)
- **hosts/**: per-host `configuration.nix` (NixOS), `home.nix` (the host's
  home-manager entrypoint) and `home-modules.nix` (its HM module bundle, also
  exported as `homeModules.<host>`). `hosts/ryoku/` is home-manager only
- **modules/**: reusable NixOS modules, toggled through `host.*` options in
  `modules/options.nix`
- **homeManagerModules/**: reusable home-manager modules; `base.nix`,
  `desktop-base.nix` and `wsl-base.nix` are the shared bases
- **nix/**: flake plumbing: `home-manager.nix` (NixOS↔HM glue) and `devshell.nix`
- **pkgs/**, **overlays/**: local packages (including `pkgs/scripts/`) and overlays
- **deploy.nix**: deploy-rs nodes for hosts with a LAN IP
- **push-to-cachix.nu**: the build-and-push script mothership's timer runs
- **secrets.yaml**, **secrets/**: sops-nix secrets (age); see `SOPS.md`
- **CLAUDE.md**: points here

## Environment Variables

Claude Code and other agents are routed to mothership's LiteLLM via
`ANTHROPIC_BASE_URL` (`http://11.125.37.101:4000`), set in
`homeManagerModules/claude-code.nix`.

For WSL hosts, `environments.wsl.enable = true` is set with the Windows username.
