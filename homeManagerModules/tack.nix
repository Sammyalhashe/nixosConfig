{ inputs, pkgs, ... }:
let
  # From the flake rather than nixpkgs, which lags upstream releases.
  tack = inputs.tack.packages.${pkgs.stdenv.hostPlatform.system}.tack;

  # tack's ancestry check fails on anonymous GitHub API access, so borrow gh's
  # github.com login when no token is set; without one tack runs as before.
  tackWithGhToken = pkgs.symlinkJoin {
    name = "tack-with-gh-token";
    paths = [ tack ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/tack --run '
        if [ -z "''${GH_TOKEN:-}''${GITHUB_TOKEN:-}" ]; then
          GH_TOKEN=$(${pkgs.lib.getExe pkgs.gh} auth token -h github.com 2>/dev/null) && export GH_TOKEN || unset GH_TOKEN
        fi'
    '';
  };
in
{
  home.packages = [ tackWithGhToken ];
}
