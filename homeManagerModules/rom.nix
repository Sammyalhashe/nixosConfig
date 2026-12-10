{ inputs, pkgs, ... }:
{
  home.packages = [ inputs.rom.packages.${pkgs.stdenv.hostPlatform.system}.rom ];

  # `nix develop`/`nix shell` go through rom's build graph; rom wants nix's own
  # flags (e.g. `-c cmd`) after `--`. Other subcommands reach nix unchanged.
  programs.nushell.extraConfig = ''
    def --wrapped nix [...args] {
      if ($args | is-not-empty) and ($args.0 in [develop shell]) {
        ^rom $args.0 -- ...($args | skip 1)
      } else {
        ^nix ...$args
      }
    }
  '';

  programs.zsh.initContent = ''
    nix() {
      case "$1" in
        develop|shell) local sub=$1; shift; command rom "$sub" -- "$@" ;;
        *) command nix "$@" ;;
      esac
    }
  '';

  programs.fish.functions.nix = ''
    switch "$argv[1]"
      case develop shell
        command rom $argv[1] -- $argv[2..]
      case '*'
        command nix $argv
    end
  '';
}
