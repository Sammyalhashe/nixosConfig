{
  config,
  lib,
  ...
}:
{
  # Was byte-identical hosts/homebase/nvidia.nix and hosts/oldboy/nvidia.nix.
  config = lib.mkIf config.host.enableNvidia {
    # Load nvidia driver for Xorg and Wayland
    services.xserver.videoDrivers = [ "nvidia" ];

    hardware.nvidia = {
      # Modesetting is required.
      modesetting.enable = true;

      # Saves VRAM across suspend, avoiding a black or corrupted screen on resume.
      powerManagement.enable = true;

      # Fine-grained power management. Turns off GPU when not in use.
      # Experimental and only works on modern Nvidia GPUs (Turing or newer).
      powerManagement.finegrained = false;

      # NVIDIA's open kernel module, its recommended one for Turing and newer
      # (the 3070 is Ampere). Not nouveau.
      open = true;

      # Enable the Nvidia settings menu,
      # accessible via `nvidia-settings`.
      nvidiaSettings = true;

      # Optionally, you may need to select the appropriate driver version for
      # your specific GPU.
      package = config.boot.kernelPackages.nvidiaPackages.latest;
    };

    # Point VA-API at NVDEC, so browsers decode video on the GPU instead of the CPU.
    environment.sessionVariables = {
      LIBVA_DRIVER_NAME = "nvidia";
      NVD_BACKEND = "direct";
      # Firefox's decoder sandbox blocks the direct backend's device access.
      MOZ_DISABLE_RDD_SANDBOX = "1";
    };
  };
}
