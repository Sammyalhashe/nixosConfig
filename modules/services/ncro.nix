{
  config,
  inputs,
  lib,
  ...
}:

{
  imports = [ inputs.ncro.nixosModules.default ];

  services.ncro = {
    enable = true;
    # oldboy and filestore already publish containers on ncro's default 8080.
    port = 8381;
    settings.upstreams = [
      {
        url = "https://cache.nixos.org";
        priority = 10;
        public_key = "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=";
      }
      {
        url = "https://vicinae.cachix.org";
        priority = 20;
        public_key = "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc=";
      }
      {
        url = "https://cache.numtide.com";
        priority = 20;
        public_key = "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=";
      }
      {
        url = "https://cache.manic.systems";
        priority = 20;
        public_key = "cache.manic.systems-1:s6OZanN8Us8vRi0jVivP3qlMn0cYHBjBALKrNe5nH8s=";
      }
      {
        url = "https://starllama.cachix.org";
        priority = 20;
        public_key = "starllama.cachix.org-1:Gvd60irid30WSACw6W3DhEwItKXqG5gGvdZy7bw+VbI=";
      }
    ];
  };

  nix.settings.substituters = lib.mkForce [
    "http://localhost:${toString config.services.ncro.port}"
  ];
}
