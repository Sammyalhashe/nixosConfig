{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ../../homeManagerModules/desktop-base.nix
    ../../homeManagerModules
  ];

  # The TUI is a client. This user service is the server it dials on
  # 127.0.0.1:5000. The database lives in the service state directory.
  programs.budget-tui.backend.enable = true;

  home.packages = with pkgs; [
    (callPackage ../../pkgs/spotify-dl.nix { })
    bambu-studio
    openscad
    goose-desktop
    grok-build
    bisq2
    status-im
    (appimageTools.wrapType2 {
      pname = "zkas-wallet";
      version = "v1.0.51";
      src = fetchurl {
        url = "https://github.com/firecash/zkas-wallet/releases/download/v1.0.51/ZKas-Wallet-linux-x86_64.AppImage";
        name = "ZKas-Wallet-linux-x86_64.AppImage";
        hash = "sha256:ccbbefb3559d4c5d1c01dae32f8c80ed125226a4007f5cb27a2a1b56170f6286";
      };
    })
  ];

  # The waybar unit starts in any Hyprland session, including Ryoku's, which
  # brings its own bar.
  programs.waybar.systemd.enable = lib.mkForce false;

  # Ryoku composes ~/.config/starship.toml from its prompt layouts and theme
  # and rewrites it at login; home-manager writing it too blocked activation.
  # starship and jj-starship stay installed; only the file is Ryoku's.
  xdg.configFile."starship.toml".enable = lib.mkForce false;

  # Match the XDG_DATA_HOME/XDG_CACHE_HOME set in configuration.nix.
  xdg.dataHome = "${config.home.homeDirectory}/var/lib";
  xdg.cacheHome = "${config.home.homeDirectory}/var/cache";
}
