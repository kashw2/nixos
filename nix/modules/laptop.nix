{ self, inputs, ... }:
{
  flake.nixosModules.laptopTemplate =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      # Chrome claims these otherwise; Firefox's desktop file doesn't list them.
      viewer = lib.genAttrs [
        "application/pdf"
        "image/png"
        "image/jpeg"
        "image/gif"
        "image/webp"
        "image/svg+xml"
        "image/avif"
      ] (_: "firefox-devedition.desktop");
    in
    {

      imports = [
        self.nixosModules.environment
        self.nixosModules.desktopEnvironment
        self.nixosModules.audio
        self.nixosModules.virtualisation
      ];

      isLaptop = true;
      isDesktop = false;
      isServer = false;

      fonts.packages = [
        # Plain family name used by kitty, hyprlock and the island; the Nerd
        # Font variant is named "JetBrainsMono Nerd Font".
        pkgs.jetbrains-mono
        pkgs.nerd-fonts.jetbrains-mono
        pkgs.nerd-fonts.symbols-only
      ];

      xdg = {
        mime = {
          enable = true;
          addedAssociations = {
            "text/html" = "firefox-devedition.desktop";
            "x-scheme-handler/http" = "firefox-devedition.desktop";
            "x-scheme-handler/https" = "firefox-devedition.desktop";
            "x-scheme-handler/about" = "firefox-devedition.desktop";
            "x-scheme-handler/unknown" = "firefox-devedition.desktop";
          }
          // viewer;
          defaultApplications = {
            "text/html" = "firefox-devedition.desktop";
            "x-scheme-handler/http" = "firefox-devedition.desktop";
            "x-scheme-handler/https" = "firefox-devedition.desktop";
            "x-scheme-handler/about" = "firefox-devedition.desktop";
            "x-scheme-handler/unknown" = "firefox-devedition.desktop";
          }
          // viewer;
        };
      };

      services = {
        gvfs.enable = true; # Nautilus requires this for certain locations (Trash etc)
        thermald.enable = lib.elem "kvm-intel" config.boot.kernelModules; # Intel only.
        tlp = {
          enable = true;
          settings = {
            CPU_SCALING_GOVERNOR_ON_AC = "powersave";
            CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
            CPU_ENERGY_PERF_POLICY_ON_AC = "performance";
            CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
            CPU_BOOST_ON_AC = 1;
            CPU_BOOST_ON_BAT = 0;
            CPU_HWP_DYN_BOOST_ON_BAT = 0;
            PCIE_ASPM_ON_BAT = "powersupersave";
            SATA_LINKPWR_ON_BAT = "min_power";
            WIFI_PWR_ON_BAT = "on";
            USB_AUTOSUSPEND = 1;
          };
        };
      };

    };
}
