{ self, inputs, ... }:
{
  flake.nixosModules.home =
    { pkgs, lib, ... }:
    {

      imports = [
        self.nixosModules.homeHardwareConfiguration
        self.nixosModules.homeDiskoConfiguration
        self.nixosModules.impermanence
        self.nixosModules.desktopTemplate
        self.nixosModules.keanu
        self.nixosModules.llm
        self.nixosModules.pentagiHost
      ];

      impermanence.enable = false;

      # The PentAGI VM may only reach the internet through these.
      pentagi.host.uplinks = [
        "enp10s0"
        "wlp9s0"
      ];

      # DP-3's preferred mode is 4K; pin it to 1080p so plymouth renders the
      # 1080p splash frames without upscaling every frame.
      boot.kernelParams = [ "video=DP-3:1920x1080@60" ];
      # Only home dual-boots (Windows on the NVMe), so only it needs os-prober.
      boot.loader.grub.useOSProber = true;

      networking = {
        hostName = "home";
        networkmanager = {
          enable = true;
          ensureProfiles.profiles = {
            enp10s0 = {
              connection = {
                id = "enp10s0";
                # Without a lock this profile matches any ethernet device, including
                # the YoloCam S3's USB network interface, and steals the default route.
                interface-name = "enp10s0";
                type = "ethernet";
                autoconnect = true;
              };
              ethernet.wake-on-lan = 64; # Magic packet.
              ipv4 = {
                address1 = "192.168.1.5";
                gateway = "192.168.1.1";
                method = "auto";
              };
            };
            wlp9s0 = {
              connection = {
                id = "wlp9s0";
                type = "wifi";
                autoconnect = true;
              };
              ipv4 = {
                address1 = "192.168.1.15";
                gateway = "192.168.1.1";
                method = "auto";
              };
            };
          };
        };
      };

      # The YoloCam S3 webcam also exposes a USB network adapter (cdc_ncm) for its
      # vendor app; webcam video doesn't use it, so keep NetworkManager off it.
      services.udev.extraRules = ''
        ACTION!="remove", SUBSYSTEM=="net", ATTRS{idVendor}=="46f8", ATTRS{idProduct}=="0855", ENV{NM_UNMANAGED}="1"
      '';

      # Leave a quarter of the 9950X3D free during builds: pin the daemon (and
      # every build it spawns) to physical cores 0-11 plus their SMT siblings,
      # and size each build's NIX_BUILD_CORES to match.
      nix.settings.cores = 24;
      systemd.services.nix-daemon.serviceConfig.AllowedCPUs = "0-11,16-27";

      hardware = {
        graphics = {
          enable = true;
          extraPackages = [ pkgs.libvdpau-va-gl ];
        };
      };
    };
}
