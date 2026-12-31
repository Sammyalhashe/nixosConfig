{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Baseline every NixOS host converges on. Everything here is mkDefault, so a
  # host can still override it locally; the point is that a host should only
  # need to say something when it differs.
  #
  # These values were previously repeated verbatim across five to seven host
  # files -- time.timeZone in five, the nine-key extraLocaleSettings block
  # byte-identical in two, and the home-manager pair in four (where it was
  # already a no-op, since nix/home-manager.nix sets both).

  time.timeZone = lib.mkDefault "America/New_York";

  i18n.defaultLocale = lib.mkDefault "en_US.UTF-8";
  i18n.extraLocaleSettings = lib.mkDefault {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  services.guix.enable = lib.mkDefault true;

  # Weekly hard-linking of duplicate store files, alongside the weekly GC set
  # in flake.nix's baseConfig (which can't hold this: ryoku's home-manager
  # config shares it and has no nix.optimise).
  nix.optimise = {
    automatic = true;
    dates = [ "weekly" ];
  };

  # Keys only. oldboy's sshd is reachable from the internet via the
  # ssh.salh.xyz tunnel, and every other host is one ProxyJump behind it.
  services.openssh.settings = {
    PasswordAuthentication = false;
    KbdInteractiveAuthentication = false;
  };

  # git: needed on every host if only to evaluate this flake.
  # ghostty.terminfo: SSH sessions from Ghostty set TERM=xterm-ghostty, which
  # pagers like less reject as "not fully functional" without this entry.
  environment.systemPackages = [
    pkgs.git
    pkgs.ghostty.terminfo
  ];

  # LAN name resolution. Kept as a literal rather than derived from hosts.nix
  # because raspberrypi (11.125.37.99) is not a NixOS host and so has no entry
  # there; folding it in is a follow-up.
  # WSL generates /etc/hosts itself, which makes extraHosts a no-op there.
  networking.extraHosts = lib.mkIf (!config.host.isWsl) (
    lib.mkDefault ''
      11.125.37.101 mothership
      11.125.37.175 oldboy
      11.125.37.99  raspberrypi
      11.125.37.98  filestore
      11.125.37.135 homebase
    ''
  );
}
