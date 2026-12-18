{ self, inputs, ... }:
{
  flake.nixosModules.desktopTemplate =
    { pkgs, lib, ... }:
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

      isDesktop = true;
      isLaptop = false;
      isServer = false;

      hardware.openrazer = {
        enable = true;
        # The daemon exits unless its user is in the openrazer group.
        users = [ "keanu" ];
      };

      fonts.packages = [
        # Plain family name used by kitty, hyprlock and the bar; the Nerd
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
      };

    };
}
