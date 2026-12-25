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

  # Fork on librespot 0.8: upstream v0.9.2 reports every track unavailable.
  src = fetchFromGitHub {
    owner = "Sammyalhashe";
    repo = "spotify-dl";
    rev = "35c68dcd2af943456d160561802ffcd3a69e933f";
    hash = "sha256-D1lItUPxhzJuQOo64XJIpfDBCFF+W5vsVkEzSjr+3bc=";
  };

  cargoHash = "sha256-y7IBWkjMdkD20iIMZ3DKx6xaSgCpGHyPMJ9TPPUT6ZU=";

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
