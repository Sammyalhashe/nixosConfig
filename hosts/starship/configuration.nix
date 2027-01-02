{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
let
  user = config.host.username;
in
{
  imports = [
    ./hardware-configuration.nix
    ./asus.nix
    # ./graphics.nix
  ];

  specialisation.mango.configuration = {
    host.enableMango = lib.mkForce true;
    host.enableKDE = lib.mkForce false;
    host.enableGreetd = lib.mkForce true;
  };

  # Ryoku (niri or Hyprland + Quickshell) as its own boot entry, defaulting to
  # niri; both sessions are offered at login. Normal boot stays KDE.
  # Ryoku themes SDDM but leaves enabling it to the host, which on starship is
  # otherwise the KDE module's job, so turn it on here (Wayland, since nothing
  # starts X without KDE).
  specialisation.ryoku.configuration = {
    host.useRyokuDesktop = true;
    host.enableKDE = lib.mkForce false;
    services.displayManager.sddm = {
      enable = true;
      wayland.enable = true;
    };
    services.displayManager.defaultSession = "niri";
  };

  host.enableBluetooth = true;
  host.enableKaspaNg = true;
  host.enableWalletWatcherConfig = true;
  host.enableGreetd = false;
  host.homeManagerHostname = "starship";
  home-manager.users.${config.host.username}.imports = [ ./home.nix ];
  host.enableHardwareWallets = true;
  host.enableSparrow = true;
  host.enableLiana = true;

  # auto upgrade
  system.autoUpgrade.enable = true;
  system.autoUpgrade.allowReboot = true;
  # Without a flake it falls back to channels and fails on the missing <nixos-config>.
  system.autoUpgrade.flake = "github:Sammyalhashe/nixosConfig/deployed#starship";

  # Bootloader.
  boot = {
    loader = {
      systemd-boot = {
        enable = true;
        configurationLimit = 1;
      };
      efi.canTouchEfiVariables = true;
    };
    binfmt.emulatedSystems = [ "aarch64-linux" ];

    # splashscreen
    plymouth = {
      enable = true;
      # This uses the UEFI-provided logo (ASUS) as the base
      theme = "bgrt";
    };

    # kernel parameters
    kernelParams = [
      "quiet" # Reduces kernel log output
      "splash" # Enables the splash screen
      "boot.shell_on_fail=false" # Prevents shell popping up on boot failure
      "loglevel=3" # Only show errors and above
      "rd.systemd.show_status=false" # Hides systemd status messages in initrd
      "rd.udev.log_level=3" # Reduces udev logging
      "udev.log_priority=3" # Further reduces udev noise
    ];

    consoleLogLevel = 0;
  };

  fileSystems."/home" = {
    device = "/dev/disk/by-uuid/fbef9932-35a9-4509-a025-ad1a128c1b1c";
    fsType = "ext4";
  };

  networking.hostName = "starship";

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.

  # Select internationalisation properties.

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
    options = "caps:swapescape";
  };

  users.users.${user} = {
    isNormalUser = true;
    description = "Sammy Al Hashemi";
    extraGroups = [
      "networkmanager"
      "docker"
      "wheel"
      "video"
      "input"
    ];
    packages = with pkgs; [ ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPx5JBI3FNtugjdVeb1Gg4lUEJvGa/eiZ6rnsIN/oC3f sammy@salh.xyz"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIO2hNthWiWeNoxH848/Vhdkc8jWNJw7690ZNAh8RVE9d sammy@salh.xyz"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFZKrkpzxAf0u3+fn59xouUtVHtklRuGwCwfPpR0Y8nc sammy.alhashemi@mail.utoronto.ca"
    ];
  };

  programs.mango.enable = true;

  environment.systemPackages = with pkgs; [
    git
    (vivaldi.overrideAttrs (oldAttrs: {
      dontWrapQtApps = false;
      dontPatchELF = true;
      nativeBuildInputs = oldAttrs.nativeBuildInputs ++ [ pkgs.kdePackages.wrapQtAppsHook ];
    }))
  ];

  # xdg env variables
  environment.sessionVariables = {
    XDG_CONFIG_HOME = "$HOME/.config";
    XDG_DATA_HOME = "$HOME/var/lib";
    XDG_CACHE_HOME = "$HOME/var/cache";
  };

  fonts.packages = with pkgs; [
    monoid
    source-code-pro
    inter
    jetbrains-mono
    noto-fonts
    fira-code
    nerd-fonts.jetbrains-mono
    nerd-fonts.symbols-only
  ];

  fonts.fontDir.enable = true;

  services.openssh.enable = true;
  services.flatpak.enable = true;
  services.flatpak.packages = [
    "com.thincast.client"
  ];
  services.flatpak.remotes = [
    {
      name = "flathub";
      location = "https://dl.flathub.org/repo/flathub.flatpakrepo";
    }
  ];
  xdg.portal.enable = true;
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  services.openssh.settings.X11Forwarding = true;

  services.udev.packages = with pkgs; [
    platformio-core.udev
    openocd
  ];

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 11434 ];
  };

  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];

  security.pki.certificateFiles = [
    (builtins.toFile "wildcard.picloud.crt" (builtins.readFile ../../certs/wildcard.picloud.crt))
    (builtins.toFile "wildcard.rpi.cripz.crt" (builtins.readFile ../../certs/wildcard.rpi.cripz.crt))
  ];

  system.stateVersion = "24.11";
}
