{
  pkgs,
  inputs,
  lib,
  config,
  ...
}:
{
  imports = [
    ./hunk.nix
    ./budget-tui.nix
    inputs.wallet-watcher.homeManagerModules.default
  ];

  programs.wallet-watcher.enable = true;
  programs.budget-tui.enable = true;

  home.packages =
    with pkgs;
    [
      # common applications
      git

      # nur repos
      pkgs.nur.repos.charmbracelet.glow
      pkgs.nur.repos.charmbracelet.mods
      pkgs.nur.repos.charmbracelet.skate
      pkgs.nur.repos.charmbracelet.crush
      pkgs.nur.repos.charmbracelet.pop
      pkgs.nur.repos.charmbracelet.gum

      # terminal utilities
      bat
      cowsay
      delta
      dua
      fastfetch
      fd
      fortune
      fzf
      gh
      jjui
      jujutsu
      sapling
      inputs.keybr-tui.packages.${pkgs.stdenv.hostPlatform.system}.default
      inputs.terminal-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
      nmap
      pandoc
      presenterm
      ripgrep
      russ
      socat
      sops
      spotify-player
      starship
      # pandoc's lualatex template (--pdf-engine=lualatex) needs these
      (texliveSmall.withPackages (ps: [
        ps.lualatex-math
        ps.selnolig
      ]))
      tmux
      ttyper
      yazi
      zellij
      zoxide

      # nix stuff
      nil
      nix-init
      nurl

      # fonts
      iosevka

      # mcp
      inputs.mcp-hub.packages.${pkgs.stdenv.hostPlatform.system}.default
      inputs.todo.packages.${pkgs.stdenv.hostPlatform.system}.default
    ]
    ++ [
      (import ../pkgs/scripts/crypto.nix { inherit pkgs; })
      (import ../pkgs/scripts/fzf-man.nix { inherit pkgs; })
      (import ../pkgs/scripts/hgrep.nix { inherit pkgs; })
      (import ../pkgs/scripts/sn-install.nix { inherit pkgs; })
      (import ../pkgs/scripts/system-copy.nix { inherit pkgs; })
      (import ../pkgs/scripts/test.nix { inherit pkgs; })
      (import ../pkgs/scripts/tmux-cht.nix { inherit pkgs; })
    ];

  # nh replaces sudo nixos-rebuild in the devshell's switch-<host> / test-<host>
  # scripts (nix/devshell.nix); the module installs the package and
  # exports NH_FLAKE so a bare `nh os switch` also works from outside the checkout.
  #
  # clean stays off on purpose: it collides with nix.gc.automatic and the module
  # warns when both are enabled.
  #
  # Not applied to hosts/filestore/home.nix, which does not import this file.
  programs.nh = {
    enable = true;
    flake = "${config.home.homeDirectory}/nixosConfig";
  };
}
