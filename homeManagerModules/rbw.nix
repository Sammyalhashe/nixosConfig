{
  pkgs,
  lib,
  osConfig ? { },
  ...
}:
let
  host = osConfig.host or { };
  graphical = !(host.isHeadless or false) && !(host.isWsl or false);
in
{
  programs.rbw = {
    enable = true;
    # Vaultwarden now rejects new items without `encryptedFor`, which rbw 1.15 omits.
    package = pkgs.rbw.overrideAttrs (_: rec {
      version = "1.20.0";
      src = pkgs.fetchFromGitHub {
        owner = "TimotheFCN";
        repo = "rbw-ng";
        rev = version;
        hash = "sha256-q2ackTZ+YGkiH3DIAHe2WSBxwYtBGCBgWSsm5pAUQiw=";
      };
      cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
        inherit src;
        hash = "sha256-0sTDFBICWTucpUQqWUT1G6lFL8eH+n23aY1lKjmxRAk=";
      };
    });
    settings = {
      email = "sammy@salh.xyz";
      base_url = "https://vault.salh.xyz";
      lock_timeout = 3600;
      sync_interval = 3600;
      pinentry = if graphical then pkgs.pinentry-qt else pkgs.pinentry-curses;
    };
  };
}
