{ self, inputs, ... }:
{
  flake.nixosModules.thinkpad =
    { pkgs, lib, ... }:
    let
      batteryChargeLimit = false;
    in
    {

      imports = [
        self.nixosModules.thinkpadHardwareConfiguration
        self.nixosModules.thinkpadDiskoConfiguration
        self.nixosModules.impermanence
        self.nixosModules.laptopTemplate
        self.nixosModules.keanu
      ];

      impermanence.enable = true;

      networking = {
        hostName = "thinkpad";
        networkmanager = {
          enable = true;
          ensureProfiles.profiles = {
            wlp4s0 = {
              connection = {
                id = "wlp4s0";
                interface-name = "wlp4s0";
                type = "wifi";
                autoconnect = true;
              };
              ipv4 = {
                address1 = "192.168.1.9";
                gateway = "192.168.1.1";
                method = "auto";
              };
            };
          };
        };
      };

      hardware = {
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

      services.tlp.settings = lib.mkIf batteryChargeLimit {
        START_CHARGE_THRESH_BAT0 = 75;
        STOP_CHARGE_THRESH_BAT0 = 80;
      };

    };
}
