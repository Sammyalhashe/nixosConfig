{
  config,
  lib,
  pkgs,
  inputs,
  options,
  ...
}:

let
  cfg = config.host;
  # Conditionally import Stylix HM module if not already present in NixOS/Darwin options
  # to avoid "read-only option set multiple times" error.
  # Its overlays are switched off because useGlobalPkgs forbids HM-level
  # nixpkgs.overlays (stylix's own NixOS integration does the same).
  stylixModule =
    if (options ? stylix) then
      [ ]
    else
      [
        inputs.stylix.homeModules.stylix
        { stylix.overlays.enable = false; }
      ];
  hmHasStylix =
    stylixModule != [ ] || (config.stylix.enable && config.stylix.homeManagerIntegration.autoImport);
in
{
  config = {
    # Standard home-manager setup
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      extraSpecialArgs = {
        inherit inputs;
        user = cfg.username;
        homeDir =
          if pkgs.stdenv.hostPlatform.isDarwin then "/Users/${cfg.username}" else "/home/${cfg.username}";
        hostname = cfg.homeManagerHostname;
      };

      # Shared across all modules
      sharedModules = [
      ];

      users.${cfg.username} = {
        imports =
          stylixModule
          ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
            inputs.plasma-manager.homeModules.plasma-manager
          ]
          ++ [
            inputs.home-modules.homeManagerModules.default
            inputs.todo.homeManagerModules.default
          ];
        services.todo.enable = false;
      }
      # Nothing here uses rofi, and stylix's target still sets the renamed programs.rofi.font.
      // lib.optionalAttrs hmHasStylix { stylix.targets.rofi.enable = false; };

      backupFileExtension = "backup";
      # Tools like Claude and Codex rewrite their managed files, so a stale .backup must not block activation.
      overwriteBackup = true;
    };
  };
}
