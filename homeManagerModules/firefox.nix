{
  config,
  pkgs,
  osConfig ? { },
  ...
}:
let
  # Not in rycee's set, so this pins the signed AMO build; bump version, url and
  # sha256 together (https://addons.mozilla.org/firefox/addon/send-to-ntfy/).
  send-to-ntfy = pkgs.nur.repos.rycee.firefox-addons.buildFirefoxXpiAddon {
    pname = "send-to-ntfy";
    version = "3.1.1";
    addonId = "{cad379db-edfe-4c5e-b936-27a19156b5dc}";
    url = "https://addons.mozilla.org/firefox/downloads/file/5174960/send_to_ntfy-3.1.1.xpi";
    sha256 = "60f998ea2a6c078e598870a95c8849b1d00612f7425f26f31f815066f2674858";
    meta = {
      license = pkgs.lib.licenses.gpl3Only;
      platforms = pkgs.lib.platforms.all;
    };
  };

  # Also not in rycee's set; same pinning rules as send-to-ntfy
  # (https://addons.mozilla.org/firefox/addon/volume-control-boost-volume/).
  volume-control = pkgs.nur.repos.rycee.firefox-addons.buildFirefoxXpiAddon {
    pname = "volume-control-boost-volume";
    version = "7.0";
    addonId = "{57e8684d-5ae8-47d6-93c9-f870ef0e40a3}";
    url = "https://addons.mozilla.org/firefox/downloads/file/5163052/volume_control_boost_volume-7.0.xpi";
    sha256 = "fe9c2658707e7c24dd91706ec64a1781af58627d74022dc118a00e4beeeac5fe";
    meta = {
      license = pkgs.lib.licenses.isc;
      platforms = pkgs.lib.platforms.all;
    };
  };

  # uBlock Origin: block remote fonts and disable JavaScript by default.
  # Re-enable either per site from the popup; that choice persists.
  policies."3rdparty".Extensions."uBlock0@raymondhill.net".userSettings = [
    [
      "noRemoteFonts"
      "true"
    ]
    [
      "noScripting"
      "true"
    ]
  ];

  nativeMessagingHosts = [
    pkgs.kdePackages.plasma-browser-integration
  ];

  # Shared by Firefox and LibreWolf (a Firefox fork; same home-manager module shape).
  profile = {
    name = "default";
    isDefault = true;
    # containersForce is required: home-manager overwrites containers.json,
    # so containers made in the browser UI are discarded.
    containersForce = true;
    containers = {
      Personal = {
        id = 1;
        color = "blue";
        icon = "fingerprint";
      };
      Work = {
        id = 2;
        color = "orange";
        icon = "briefcase";
      };
    };
    settings = {
      "privacy.userContext.enabled" = true;
    }
    # Firefox blocklists NVIDIA for hardware decoding; force it through VA-API.
    // pkgs.lib.optionalAttrs (osConfig.host.enableNvidia or false) {
      "media.hardware-video-decoding.force-enabled" = true;
      "media.ffmpeg.vaapi.enabled" = true;
      "widget.dmabuf.force-enabled" = true;
    };
    extensions.packages = with pkgs.nur.repos.rycee.firefox-addons; [
      ublock-origin
      bitwarden
      sponsorblock
      darkreader
      metamask
      floccus
      send-to-ntfy
      sidebery
      stylus
      volume-control
    ];
    search = {
      force = true;
      default = "Brave";
      privateDefault = "Brave";

      engines = {
        "Nix Packages" = {
          urls = [
            {
              template = "https://search.nixos.org/packages";
              params = [
                {
                  name = "channel";
                  value = "unstable";
                }
                {
                  name = "query";
                  value = "{searchTerms}";
                }
              ];
            }
          ];
          icon = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
          definedAliases = [
            "@nix"
            "@np"
          ];
        };
        "Nix Options" = {
          urls = [
            {
              template = "https://search.nixos.org/options";
              params = [
                {
                  name = "channel";
                  value = "unstable";
                }
                {
                  name = "query";
                  value = "{searchTerms}";
                }
              ];
            }
          ];
          icon = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
          definedAliases = [ "@no" ];
        };

        "NixOS Wiki" = {
          urls = [
            {
              template = "https://wiki.nixos.org/w/index.php";
              params = [
                {
                  name = "search";
                  value = "{searchTerms}";
                }
              ];
            }
          ];
          icon = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
          definedAliases = [ "@nw" ];
        };
        "Brave" = {
          urls = [
            {
              template = "https://search.brave.com/search?q={searchTerms}";
              definedAliases = [
                "@br"
                "@brave"
              ];
            }
          ];
        };
      };
    };
  };
in
{
  programs.firefox = {
    enable = true;
    # Pin the pre-26.05 default; the XDG path would need the profiles moved.
    configPath = ".mozilla/firefox";
    inherit policies nativeMessagingHosts;
    profiles.default = profile;
  };

  programs.librewolf = {
    enable = true;
    inherit policies nativeMessagingHosts;
    profiles.default = profile;
  };
}
