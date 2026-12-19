{ self, inputs, ... }:
{
  flake.nixosModules.laptop =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {

      imports = [
        self.nixosModules.laptopHardwareConfiguration
        self.nixosModules.laptopDiskoConfiguration
        self.nixosModules.laptopTemplate
        self.nixosModules.impermanence
        self.nixosModules.keanu
      ];

      impermanence.enable = true;

      networking = {
        hostName = "laptop";
        networkmanager = {
          enable = true;
          ensureProfiles.profiles = {
            enp4s0f1 = {
              connection = {
                id = "enp4s0f1";
                interface-name = "enp4s0f1";
                type = "ethernet";
                autoconnect = true;
              };
              ipv4 = {
                address1 = "192.168.1.6";
                gateway = "192.168.1.1";
                method = "auto";
              };
            };
            wlp3s0 = {
              connection = {
                id = "wlp3s0";
                interface-name = "wlp3s0";
                type = "wifi";
                autoconnect = true;
              };
              ipv4 = {
                address1 = "192.168.1.16";
                gateway = "192.168.1.1";
                method = "auto";
              };
            };
          };
        };
      };

      hardware = {
        # nouveau (not proprietary) so the Pascal GTX 1050 can D3cold when idle.
        # Slow reclocking; offload is DRI_PRIME=1.
        bluetooth = {
          enable = true;
          powerOnBoot = true;
          settings = {
            General = {
              Experimental = true;
            };
          };
        };
        graphics = {
          enable = true;
          # VA-API decode on the iGPU (iHD: Broadwell and newer).
          extraPackages = [
            pkgs.intel-media-driver
            pkgs.libvdpau-va-gl
          ];
        };
      };

      # Colon-free iGPU alias; AQ_DRM_DEVICES is colon-separated so by-path names break it.
      services.udev.extraRules = ''
        KERNEL=="card*", SUBSYSTEM=="drm", KERNELS=="0000:00:02.0", SYMLINK+="dri/igpu"
      '';

      # Pin the compositor to the iGPU so the dGPU stays idle. Session env, not
      # hl.env(): aquamarine reads it before the config parses.
      environment.sessionVariables.AQ_DRM_DEVICES = "/dev/dri/igpu";

      # TLP forces runtime PM off on AC (RUNTIME_PM_ON_AC=on). It skips the dGPU
      # (nouveau is denylisted) but not its HDMI audio function, which holds the
      # dGPU awake through its device link.
      services.tlp.settings.RUNTIME_PM_ENABLE = "01:00.1";

    };
}
