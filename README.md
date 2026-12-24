# NixOS Configuration

Flake for my home machines: NixOS hosts, two WSL installs and a standalone
home-manager profile, built with home-manager, sops-nix and stylix. Inputs are
pinned with [tack](https://github.com/manic-systems/tack) rather than
`flake.lock`. The work Mac lives in a separate repo (bbNixosConfig).

## Hosts

Host metadata (LAN IP, hostname, architecture, comin opt-out) lives in
[`hosts.nix`](hosts.nix).

| Host | Arch | Role | Deploys |
| :--- | :--- | :--- | :--- |
| homebase | x86_64 | Desktop, RTX 3070: KDE, plus a Ryoku boot entry; Monero node | Manual (`comin = false`) |
| starship | x86_64 | ASUS laptop: KDE, plus Mango and Ryoku boot entries | Manual (no LAN IP) |
| mothership | x86_64 | Headless: Bitcoin/LND and Kaspa nodes, LLM serving, builds every host for Cachix | comin |
| oldboy | x86_64 | Headless: Cloudflare tunnel, Prometheus/Grafana/Loki, Hermes agent, self-hosted apps, data-broker opt-out (forms page on LAN :8099) | comin |
| filestore | aarch64 | Raspberry Pi 4: Nextcloud | comin |
| starshipwsl | x86_64 | WSL | Manual |
| homebasewsl | x86_64 | WSL | Manual |
| ryoku | x86_64 | Standalone home-manager (`homeConfigurations.ryoku`) | Manual |

## Layout

| Path | Contents |
| :--- | :--- |
| `flake.nix` | Outputs; inputs come from `.tack` |
| `hosts.nix` | Host metadata shared by the flake, deploy-rs and comin |
| `hosts/<host>/` | `configuration.nix`, `home.nix` and `home-modules.nix` per host |
| `modules/` | NixOS modules, toggled through `host.*` options in `modules/options.nix` |
| `homeManagerModules/` | home-manager modules; `base.nix`, `desktop-base.nix` and `wsl-base.nix` are the shared bases |
| `nix/` | Flake plumbing: home-manager glue and the devshell |
| `pkgs/`, `overlays/` | Local packages and overlays |
| `.tack/` | Pins (`pins.toml`) and their lock (`pins.lock.json`) |
| `secrets.yaml`, `secrets/` | sops-encrypted secrets, see [SOPS.md](SOPS.md) |

## Deploying

Pushing the `unstable` bookmark deploys:

1. mothership's `push-to-cachix` timer (every 15 minutes) builds every host and
   pushes the closures to Cachix.
2. It then moves the `deployed` bookmark to that commit. Don't move it by hand.
3. comin on each host with a LAN IP pulls `deployed` and switches.

homebase opts out of comin (it would tear down a live Ryoku session), so
rebuild it on the machine:

```nu
sudo nixos-rebuild switch --flake github:Sammyalhashe/nixosConfig/unstable#homebase
```

`nix develop` opens a devshell whose `menu` lists every command:

| Command | Does |
| :--- | :--- |
| `check`, `fmt` | `nix flake check`, `nix fmt` |
| `eval-<host>`, `checkX` | Evaluate one host, or every host |
| `build-<host>`, `buildX` | Build one host, or every host |
| `switch-<host>`, `test-<host>` | Switch or test locally via nh; refuses on the wrong machine |
| `switch-ryoku` | Switch the standalone ryoku home-manager profile |
| `push-<host>`, `push-all` | Build and push to Cachix |
| `deploy .#<host>` | deploy-rs: build here, copy and activate with rollback |

## Pins and update groups

Every input is a pin in [`.tack/pins.toml`](.tack/pins.toml). Pins are grouped
so an update moves one related area at a time:

```nu
tack look cli          # show what would move, without writing the lock
tack update cli        # update one group
tack update nixvim     # or a single pin
```

A bare `tack update` moves every pin, so always name a group or pin. tack
needs a GitHub token; the installed `tack` borrows `gh`'s github.com login
when `GH_TOKEN` is unset (`gh auth login -h github.com` once per machine).

Every input follows `nixpkgs` at every depth (`[all_follow]`), so there is one
nixpkgs to build against. Pins that need their own opt out with
`exclude_follow = ["nixpkgs"]`: `home-modules` (vicinae's cache), `llm-agents`
(numtide's cache), `ryoku`, `nix-bitcoin`, `hermes-agent` (own uv2nix stack) and
`nixvim` (tracks nixvim main, which can be a release ahead of this nixpkgs;
drop the opt-out once `base` catches up).

| Group | Pins | Why together |
| :--- | :--- | :--- |
| `base` | nixpkgs, home-manager, stylix, plasma-manager, nur, nixos-hardware, nixos-wsl, nix-flatpak, flake-utils | home-manager, stylix and plasma-manager track nixpkgs' options; bumping them apart breaks evaluation. Rebuilds everything. |
| `tooling` | comin, deploy-rs, sops-nix, tack, rom, devshell, treefmt-nix | Builds and delivers the configs; check a deploy still works after bumping |
| `desktop` | home-modules, vicinae-quick-notes, bloomberg-theme, hyprlock, mangowc, ryoku | Sessions and theme; vicinae-quick-notes follows `home-modules/vicinae` |
| `cli` | nixvim, jj-starship, lig, terminal-browser, todo, fromscratch, rex, keybr-tui, keybr-tui-nixpkgs, rust-overlay | Terminal apps; keybr-tui needs its own nixpkgs and rust-overlay |
| `ai` | hermes-agent, llama-cpp, nixpkgs-ai, flake-parts, mesh-llm, llm-agents, mcp-hub, ai-skills | Agents and the LLM stack; llama.cpp has its own nixpkgs so it moves without the system's |
| `homelab` | engineer-drill, terminus, roleradar | My self-hosted apps on oldboy |
| `finance` | trading-bot-flake, wallet-watcher, budget-backend, phar-liquidity-bot, kaspa-ng | Trading and wallet apps |

`nix-bitcoin` is deliberately in no group and frozen: it runs bitcoind and
LND, so even a bare `tack update` leaves it alone. Move it only by naming it
(`tack update nix-bitcoin`). `hermes-agent` is pinned to a tag;
edit its URL to upgrade it, and update the `ai` group from a home machine since
the work proxy blocks that download.

## Mango keybindings

Defined in [`homeManagerModules/mangowc.nix`](homeManagerModules/mangowc.nix);
`Super` + `Ctrl` + `K` shows the live list.

| Keybinding | Action |
| :--- | :--- |
| **Apps** | |
| `Super` + `Space` | App launcher (wofi) |
| `Super` + `T` / `Return` | Terminal (Alacritty) |
| `Super` + `B` | Firefox |
| `Super` + `A` | Perplexity in Firefox |
| `Super` + `Ctrl` + `K` | Show keybindings |
| **Windows** | |
| `Super` + `W` / `Backspace` | Close window |
| `Super` + `Shift` + `V` | Toggle floating |
| `Super` + `F` / `Super` + `Shift` + `F` / `Super` + `Shift` + `Return` | Toggle fullscreen |
| `Super` + `Arrows` / `h/j/k/l` | Move focus |
| `Super` + `Shift` + `Arrows` / `h/j/k/l` | Swap window |
| `Super` + `Alt` + `Left/Right` / `h/l` | Send window to the other monitor |
| `Super` + `Alt` + `V` / `X` | Create / destroy virtual outputs |
| **Layouts** | |
| `Super` + `Tab` | Next layout |
| `Super` + `I` / `S` / `M` / `G` / `D` / `C` / `R` | Tile / scroller / monocle / grid / deck / center tile / right tile |
| `Super` + `V` / `Z` / `X` / `Y` / `U` / `O` | Vertical tile / scroller / grid / spiral / deck, tgmix |
| `Super` + `,` / `.` | Fewer / more windows in the master area |
| `Super` + `Ctrl` + `H` / `L` | Shrink / grow the master area |
| **Workspaces** | |
| `Super` + `1-0` | Switch to workspace |
| `Super` + `Shift` + `1-0` | Move window to workspace |
| **Session** | |
| `Super` + `Escape` | Lock (hyprlock) |
| `Super` + `Shift` + `Escape` | Quit Mango |
| `Super` + `Ctrl` + `Escape` | Reboot |
| `Super` + `Shift` + `Ctrl` + `Escape` | Power off |
| `Super` + `Shift` + `P` | Logout menu (wlogout) |
| `Super` + `Ctrl` + `R` | Reload Mango config |
| `Super` + `Shift` + `R` | Rebuild NixOS (not on WSL) |
| **Screenshots** | |
| `Print` / `Shift` + `Print` / `Ctrl` + `Print` | Region / window / output (hyprshot) |
| `Super` + `P` | Region to clipboard |
| `Super` + `Shift` + `S` | Region to `~/Pictures/screenshots` |
| `Super` + `Print` | Color picker |
| **Media** | |
| Volume, mic, brightness and playback keys | wpctl, brightnessctl, playerctl |
| **Touchpad** | |
| 3-finger swipe | Move focus |
| 4-finger swipe left / right | Previous / next occupied workspace |
| 4-finger swipe up / down | Overview |
