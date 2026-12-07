{ inputs, pkgs, ... }:
{
  # From the flake rather than nixpkgs, which lags upstream releases.
  home.packages = [ inputs.tack.packages.${pkgs.stdenv.hostPlatform.system}.tack ];
}
