{
  config,
  lib,
  pkgs,
  user,
  ...
}:
{
  imports = [
    ../../homeManagerModules/desktop-base.nix
    ../../homeManagerModules
  ];

  # The waybar unit starts in any Hyprland session, including Ryoku's, which
  # brings its own bar. Mango launches its own waybar, so it's unaffected.
  programs.waybar.systemd.enable = lib.mkForce false;

  programs.coinbase-cli.enable = true;

  home.username = "${user}";

  # Match the XDG_DATA_HOME/XDG_CACHE_HOME set in configuration.nix.
  xdg.dataHome = "${config.home.homeDirectory}/var/lib";
  xdg.cacheHome = "${config.home.homeDirectory}/var/cache";

  home.stateVersion = "24.05"; # Please read the comment before changing.

  home.packages = with pkgs; [
    (callPackage ../../pkgs/spotify-dl.nix { })
    onlyoffice-desktopeditors
    bambu-studio
    openscad
    cloudflare-warp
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
}
