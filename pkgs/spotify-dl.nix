{
  lib,
  rustPlatform,
  fetchFromGitHub,
  cmake,
  perl,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "spotify-dl";
  version = "0.9.2";

  src = fetchFromGitHub {
    owner = "GuillemCastro";
    repo = "spotify-dl";
    tag = "v${finalAttrs.version}";
    hash = "sha256-hSL2EI3VltrysPVPACc65R6RJUKTSG4S/PulMvf3Ci8=";
  };

  cargoHash = "sha256-hg1LtJFQ3txdM31NkHuscM8txUm8OaCTAk0QBW74DiY=";

  # aws-lc-sys drives cmake from its build script, not from this derivation.
  nativeBuildInputs = [
    cmake
    perl
  ];
  dontUseCmakeConfigure = true;

  meta = {
    description = "Command-line utility to download songs and playlists from Spotify";
    homepage = "https://github.com/GuillemCastro/spotify-dl";
    license = lib.licenses.mit;
    mainProgram = "spotify-dl";
  };
})
