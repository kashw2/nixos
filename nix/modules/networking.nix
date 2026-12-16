{ self, inputs, ... }:
{
  flake.nixosModules.networking =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "no";
        };
      };

      services.tailscale = {
        enable = true;
        openFirewall = true;
        extraSetFlags = [
          "--accept-dns=true"
        ];
        authKeyFile = config.sops.secrets."tailscale".path;
        # The secret is an OAuth client secret, which never expires. Nodes it
        # registers are tagged, and tagged nodes have key expiry disabled, so
        # hosts never re-register and their tailscale IPs stay stable.
        authKeyParameters = {
          ephemeral = false;
          preauthorized = true;
        };
        extraUpFlags = [ "--advertise-tags=tag:nixos" ];
      };

      # Bandwidth tests between any two hosts.
      services.iperf3 = {
        enable = true;
        openFirewall = true;
      };

      networking = {
        networkmanager.dns = lib.mkIf (!config.isServer) "dnsmasq";
        hosts = {
          "100.77.4.43" = [ "home.tailscale" ];
          "100.65.188.7" = [ "family.tailscale" ];
          "100.92.159.22" = [ "homelab.tailscale" ];
          "100.79.68.16" = [ "laptop.tailscale" ];
          "100.114.180.17" = [ "thinkpad.tailscale" ];
          "100.91.81.100" = [ "macmini.tailscale" ];
          "100.116.38.8" = [
            "media.tailscale"
            "radarr.media.tailscale"
            "sonarr.media.tailscale"
            "bazarr.media.tailscale"
            "jellyfin.media.tailscale"
            "prowlarr.media.tailscale"
            "alloy.media.tailscale"
            "flood.media.tailscale"
            "flaresolverr.media.tailscale"
          ];
          "192.168.1.5" = [ "home.local" ];
          "192.168.1.6" = [ "laptop.local" ];
          "192.168.1.7" = [ "homelab.local" ];
          "192.168.1.9" = [ "thinkpad.local" ];
          "192.168.1.10" = [ "family.local" ];
          "192.168.1.11" = [ "macmini.local" ];
        };
        firewall = {
          enable = true;
          allowedTCPPorts = lib.optionals config.services.openssh.enable config.services.openssh.ports;
          logReversePathDrops = false;
          logRefusedUnicastsOnly = false;
          logRefusedPackets = false;
          logRefusedConnections = false;
        };
      };

      environment = {
        etc."NetworkManager/dnsmasq.d/azure-postgres.conf" = lib.mkIf (!config.isServer) {
          text = "server=/postgres.database.azure.com/10.1.2.4\n";
        };
        persistence = lib.mkIf config.impermanence.enable {
          "/persist".directories =
            lib.optionals config.services.tailscale.enable [ "/var/lib/tailscale" ]
            ++ lib.optionals config.networking.networkmanager.enable [
              "/var/lib/NetworkManager"
              "/etc/NetworkManager/system-connections"
            ];
        };
        systemPackages = [
          pkgs.dstp
          pkgs.dig
          pkgs.traceroute
          pkgs.iperf3
          pkgs.inetutils
          pkgs.unixtools.netstat
          (inputs.netwatch.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs {
            doCheck = false;
            doInstallCheck = false;
          })
        ]
        ++ lib.optionals (!config.isServer) [
          pkgs.whois
          pkgs.nmap
        ];
      };
    };
}
