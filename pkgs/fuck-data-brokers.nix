{
  lib,
  python3Packages,
  fetchFromGitHub,
}:

# Pinned to a specific commit of gary23w/f-ck_data_brokers (zero runtime deps).
# To update: bump `rev`, set `hash = lib.fakeHash;`, rebuild, copy the real hash.
python3Packages.buildPythonApplication rec {
  pname = "fuck-data-brokers";
  version = "unstable-2026-12-14";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "gary23w";
    repo = "f-ck_data_brokers";
    rev = "0f3228765c540602406c6ed24dc95cb68cf69aaa";
    hash = "sha256-DVm/J9ZLtnpIxCD5VH5x2H0iNdic4O7pcVxj/nxbhBU=";
  };

  build-system = [
    python3Packages.hatchling
    python3Packages.hatch-fancy-pypi-readme
  ];

  # Upstream has no runtime dependencies; tests are run by upstream CI.
  doCheck = false;

  meta = {
    description = "Makes data brokers delete you: legal deletion letters, form help, reply reading and chasing";
    homepage = "https://github.com/gary23w/f-ck_data_brokers";
    license = lib.licenses.mit;
    mainProgram = "fuck-data-brokers";
    platforms = lib.platforms.linux;
  };
}
