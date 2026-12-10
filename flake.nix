{
  description = "Sammy Al Hashemi's multi-host NixOS configuration flake";

  # Inputs are tack pins (.tack/pins.toml); update with `tack update [pin|group]`.
  outputs =
    { self, ... }:
    let
      inputs = import ./.tack // {
        inherit self;
      };
      inherit (inputs)
        nixpkgs
        home-manager
        hyprlock
        mangowc
        fromscratch
        nixos-wsl
        stylix
        treefmt-nix
        nur
        sops-nix
        nixos-hardware
        flake-utils
        llama-cpp
        mcp-hub
        ai-skills
        todo
        hermes-agent
        llm-agents
        jj-starship
        kaspa-ng
        nix-bitcoin
        ;

      # Define overlays that should be available on all systems
      overlays = [
        nur.overlays.default
        llm-agents.overlays.shared-nixpkgs
        jj-starship.overlays.default
      ]
      ++ import ./overlays;

      # flake-utils' default systems minus x86_64-darwin, which nixpkgs 26.11
      # refuses to evaluate
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      # Helper to initialize pkgs for a specific architecture with all overlays applied
      getPkgs =
        system:
        import nixpkgs {
          system = system;
          overlays = overlays;
          config.allowUnfree = true;
        };

      # --- BASE CONFIG: Shared settings across all NixOS hosts ---
      # Overlays come from getPkgs alone: nixpkgs.overlays here would be applied
      # a second time on top of the passed-in pkgs.
      baseConfig = {
        nix.settings.experimental-features = [
          "nix-command"
          "flakes"
        ];
        nix.gc = {
          automatic = true;
          dates = "weekly";
          options = "--delete-older-than 7d";
        };
      };

      # Extra binary caches (vicinae launcher, numtide's llm-agents, tack). NixOS hosts
      # only: on ryoku these would land in the user's nix.conf, which the Arch
      # nix-daemon ignores for untrusted users -- set them in /etc/nix/nix.conf
      # there instead.
      binaryCaches = {
        nix.settings.extra-substituters = [
          "https://vicinae.cachix.org"
          "https://cache.numtide.com"
          "https://cache.manic.systems"
        ];
        nix.settings.extra-trusted-public-keys = [
          "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc="
          "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
          "cache.manic.systems-1:s6OZanN8Us8vRi0jVivP3qlMn0cYHBjBALKrNe5nH8s="
        ];
      };

      # Modules shared by every host.
      commonModules = [
        binaryCaches
        baseConfig
        ./modules
        sops-nix.nixosModules.sops
        home-manager.nixosModules.home-manager
        ./nix/home-manager.nix
      ];

      # nixpkgs ships programs.mango now, so the mangowc flake's own NixOS module
      # would declare it twice. Use nixpkgs' module with the flake's package, the
      # same build homeManagerModules/mangowc.nix installs.
      mangoModule =
        { pkgs, ... }:
        {
          programs.mango.package = mangowc.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };

      # Stylix theming, opted into per-host (see `modules`).
      stylixModules = [
        stylix.nixosModules.stylix
        ./modules/theming/stylix.nix
      ];

      # Factory for a NixOS host: assembles the common modules with the host's
      # own configuration and any extra modules it needs.
      mkHost =
        {
          name,
          system ? "x86_64-linux",
          modules ? [ ],
        }:
        nixpkgs.lib.nixosSystem {
          specialArgs = { inherit inputs sops-nix; };
          pkgs = getPkgs system;
          modules =
            commonModules
            ++ nixpkgs.lib.optionals (builtins.elem name cominHostNames) [
              inputs.comin.nixosModules.comin
              ./modules/services/comin.nix
            ]
            ++ [ ./hosts/${name}/configuration.nix ]
            ++ modules;
        };

      # Shared host table (hostname -> { ip, hostname, system }): single source
      # of truth for deploy-rs nodes and the devshell per-host scripts.
      hostsData = import ./hosts.nix;
      cominHostNames = builtins.attrNames (
        nixpkgs.lib.filterAttrs (_: host: host.ip != null && (host.comin or true)) hostsData
      );

    in
    {

      nixosConfigurations.filestore = mkHost {
        name = "filestore";
        system = "aarch64-linux";
        modules = stylixModules ++ [
          nixos-hardware.nixosModules.raspberry-pi-4
          {
            programs.stylix.enable = true;
            host.isHeadless = true;
          }
        ];
      };

      nixosConfigurations.homebase = mkHost {
        name = "homebase";
        modules = stylixModules ++ [
          mangoModule
          # Off by default; enabled in the `ryoku` specialisation.
          ./modules/desktop/ryoku.nix
          inputs.nix-flatpak.nixosModules.nix-flatpak
          inputs.mesh-llm.nixosModules.default
          {
            host.enableMango = false;
            host.enableHyprland = false;
            host.setNameservers = true;
          }
        ];
      };

      nixosConfigurations.mothership = mkHost {
        name = "mothership";
        modules = stylixModules ++ [
          mangoModule
          inputs.nix-flatpak.nixosModules.nix-flatpak
          inputs.mesh-llm.nixosModules.default
          {
            programs.stylix.enable = true;
          }
          (
            { pkgs, ... }:
            {
              nixpkgs.overlays = [ llama-cpp.overlays.default ];
            }
          )
        ];
      };

      nixosConfigurations.oldboy = mkHost {
        name = "oldboy";
        modules = [
          ./modules/ai/hermes/hermes.nix
          hermes-agent.nixosModules.default
          {
            host.isHeadless = true;
          }
        ];
      };

      nixosConfigurations.starshipwsl = mkHost {
        name = "starshipwsl";
        modules = stylixModules ++ [
          mangoModule
          nixos-wsl.nixosModules.default
          ./modules/wsl
          {
            environments.wsl.enable = true;
          }
          {
            programs.stylix.enable = true;
          }
        ];
      };

      nixosConfigurations.homebasewsl = mkHost {
        name = "homebasewsl";
        modules = stylixModules ++ [
          mangoModule
          {
            nixpkgs.overlays = [
              (final: prev: {
                wrapGAppsHook = prev.wrapGAppsHook3;
              })
            ];
          }
          nixos-wsl.nixosModules.default
          ./modules/wsl
          {
            environments.wsl.enable = true;
          }
          {
            programs.stylix.enable = true;
          }
        ];
      };

      nixosConfigurations.starship = mkHost {
        name = "starship";
        modules = stylixModules ++ [
          mangoModule
          # Off by default; enabled in the `ryoku` specialisation.
          ./modules/desktop/ryoku.nix
          inputs.nix-flatpak.nixosModules.nix-flatpak
          {
            host.enableKDE = true;
            host.enableMango = true;
            host.enableHyprland = false;
            programs.stylix.enable = true;
            host.enableCloudflareWarp = true;
          }
        ];
      };

      homeConfigurations.ryoku = home-manager.lib.homeManagerConfiguration {
        pkgs = getPkgs "x86_64-linux";
        extraSpecialArgs = {
          inherit inputs sops-nix;
          user = "salhashemi2";
          homeDir = "/home/salhashemi2";
        };
        modules = [
          baseConfig
          sops-nix.homeManagerModules.sops
          ./hosts/ryoku/home.nix
          ./homeManagerModules/cloudflare-warp.nix
          {
            environments.wsl = {
              enable = false;
            };
            networking.cloudflare-warp.enable = true;
          }
        ];
      };

      # Home-manager module mappings for different host types
      homeModules.default = ./homeManagerModules;
      homeModules.starship = ./homeManagerModules;
      homeModules.starshipwsl = ./hosts/starshipwsl/home-modules.nix;
      homeModules.homebasewsl = ./hosts/homebasewsl/home-modules.nix;
      homeModules.filestore = ./hosts/filestore/home-modules.nix;
      homeModules.mothership = ./hosts/mothership/home-modules.nix;

      # deploy-rs targets (build locally, copy over SSH, activate w/ rollback).
      # Node definitions live in ./deploy.nix; run `deploy .#<host>`.
      deploy = import ./deploy.nix {
        inherit self inputs;
        hosts = hostsData;
      };
    }
    // flake-utils.lib.eachSystem systems (
      system:
      let
        pkgs = getPkgs system;
        treefmtEval = treefmt-nix.lib.evalModule pkgs {
          projectRootFile = "flake.nix";
          programs.nixfmt.enable = true;
        };
      in
      {
        formatter = treefmtEval.config.build.wrapper;

        # No deploy-rs deployChecks: even its schema check embeds every node's
        # system path, so building it builds every host (aarch64 included).
        checks = {
          formatting = treefmtEval.config.build.check self;
        };

        # numtide/devshell prints a menu of `commands`, grouped by category, on
        # entry; run `menu` to see it again.
        devShells.default =
          let
            inherit
              (import ./nix/devshell.nix {
                inherit pkgs;
                hosts = hostsData;
              })
              mkHostScript
              mkBuildAllScript
              mkEvalAllScript
              buildTargets
              hosts
              hostNames
              pushHosts
              ;

            nu = "${pkgs.nushell}/bin/nu";

            # switch-<host> / test-<host> for every host (with hostname guard).
            hostCommands = builtins.concatMap (host: [
              {
                category = "switch";
                package = mkHostScript "switch-${host}" host hostNames.${host} "switch";
                help = "Switch ${host} locally via nh (no sudo)";
              }
              {
                category = "test";
                package = mkHostScript "test-${host}" host hostNames.${host} "test";
                help = "Test ${host} locally via nh (no sudo)";
              }
            ]) hosts;

            # Per-host build/eval convenience commands (build-<host>, eval-<host>).
            perHostCommands = builtins.concatMap (host: [
              {
                category = "build";
                name = "build-${host}";
                command = "nix build .#nixosConfigurations.${host}.config.system.build.toplevel --no-link";
                help = "Build ${host}'s top-level";
              }
              {
                category = "eval";
                name = "eval-${host}";
                command = "nix eval .#nixosConfigurations.${host}.config.system.build.toplevel.drvPath --raw";
                help = "Evaluate ${host}'s top-level (no build)";
              }
            ]) hosts;

            # push-<host> cachix commands.
            pushCommands = map (host: {
              category = "push";
              name = "push-${host}";
              command = "${nu} ${./push-to-cachix.nu} ${host}";
              help = "Build ${host}'s system config and push to cachix";
            }) pushHosts;
          in
          inputs.devshell.legacyPackages.${system}.mkShell {
            name = "nixosConfig";

            packages = [
              pkgs.nixfmt
              pkgs.treefmt
              pkgs.sops
              pkgs.age
              pkgs.ssh-to-age
              pkgs.cachix
              pkgs.jq
            ];

            commands = [
              {
                category = "checks";
                name = "check";
                command = "nix flake check";
                help = "Run nix flake check";
              }
              {
                category = "checks";
                name = "fmt";
                command = "nix fmt";
                help = "Run nix fmt";
              }
              {
                category = "checks";
                package = mkBuildAllScript "buildX" buildTargets;
                help = "Attempt to build the top-level of every host";
              }
              {
                category = "checks";
                package = mkEvalAllScript "checkX" buildTargets;
                help = "Attempt to evaluate the top-level of every host";
              }
              {
                category = "push";
                name = "push-all";
                command = "${nu} ${./push-to-cachix.nu}";
                help = "Build every host and push to cachix";
              }
              {
                category = "deploy";
                name = "deploy";
                package = inputs.deploy-rs.packages.${system}.default;
                help = "Deploy .#<host> (build locally, push + activate w/ rollback)";
              }
              # ryoku is Arch + standalone home-manager, so it has no switch-<host>
              {
                category = "switch";
                name = "switch-ryoku";
                command = "${pkgs.lib.getExe pkgs.nh} home switch . -c ryoku";
                help = "Switch ryoku's home-manager configuration via nh";
              }
            ]
            ++ hostCommands
            ++ perHostCommands
            ++ pushCommands;
          };
      }
    );
}
