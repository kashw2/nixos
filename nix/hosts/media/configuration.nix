{ self, inputs, ... }:
{
  flake.nixosModules.media =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    {

      imports = [
        self.nixosModules.mediaHardwareConfiguration
        self.nixosModules.mediaDiskoConfiguration
        self.nixosModules.impermanence
        self.nixosModules.serverTemplate
        self.nixosModules.jellyfin
        self.nixosModules.arr-stack
        self.nixosModules.keanu
      ];

      telemetry.role = "host";

      # `/mnt/torrents` is owned `rtorrent:rtorrent`; group members can read the
      # tree. Jellyfin joins the `rtorrent` group (the shared media group) so it
      # can read downloads and import targets; the arr-stack module adds the
      # *arr services and nginx.
      users.users = {
        jellyfin.extraGroups = [ "rtorrent" ];
      };

      impermanence.enable = true;

      # persistence. For services that set `DynamicUser = true` in their
      # systemd unit, the real state lives at `/var/lib/private/<name>` —
      # persisting there avoids fighting the symlink systemd creates at
      # `/var/lib/<name>`. rTorrent is intentionally omitted: its `dataDir`
      # is set to `/mnt/torrents/.rtorrent`, which lives on a separate
      # (non-impermanent) disk.
      environment.persistence = lib.mkIf config.impermanence.enable {
        "/persist".directories =
          lib.optionals config.services.jellyfin.enable [ "/var/lib/jellyfin" ]
          ++ lib.optionals config.services.prowlarr.enable [ "/var/lib/private/prowlarr" ]
          ++ lib.optionals config.services.sonarr.enable [ "/var/lib/sonarr" ]
          ++ lib.optionals config.services.radarr.enable [ "/var/lib/radarr" ]
          ++ lib.optionals config.services.bazarr.enable [ "/var/lib/bazarr" ]
          ++ lib.optionals config.services.flood.enable [ "/var/lib/private/flood" ];
      };

      networking = {
        hostName = "media";
        defaultGateway = {
          address = "192.168.1.1";
          interface = "enp4s0";
        };
        useNetworkd = true;
        firewall.allowedTCPPorts = [
          80 # Nginx
          8096 # Jellyfin
          config.services.prowlarr.settings.server.port
          config.services.sonarr.settings.server.port
          config.services.radarr.settings.server.port
          config.services.bazarr.listenPort
          config.services.flaresolverr.port
          config.services.flood.port
          5201 # iperf3
        ];
        firewall.allowedUDPPorts = [ config.services.rtorrent.port ];
        interfaces = {
          enp4s0 = {
            useDHCP = false;
            ipv4.addresses = [
              {
                address = "192.168.1.12";
                prefixLength = 24;
              }
            ];
          };
          enp3s0 = {
            useDHCP = false;
            ipv4.addresses = [
              {
                address = "192.168.1.13";
                prefixLength = 24;
              }
            ];
          };
        };
      };

      systemd.network = {
        enable = true;
        networks = {
          "40-enp4s0" = {
            enable = true;
            name = "enp4s0";
            gateway = [ "192.168.1.1" ];
            address = [ "192.168.1.12" ];
            routes = [
              {
                Gateway = "192.168.1.1";
              }
            ];
            matchConfig = {
              Name = "enp4s0";
              Host = "media";
              MACAddress = "e0:51:d8:1c:eb:c8";
            };
            domains = [ "~local" ];
            networkConfig = {
              DHCP = "no";
              IPv6PrivacyExtensions = "kernel";
            };
            linkConfig.RequiredForOnline = "routable";
          };
          "40-enp3s0" = {
            enable = true;
            name = "enp3s0";
            gateway = [ "192.168.1.1" ];
            address = [ "192.168.1.12" ];
            routes = [
              {
                Gateway = "192.168.1.1";
              }
            ];
            matchConfig = {
              Name = "enp3s0";
              Host = "media";
              MACAddress = "e0:51:d8:1c:eb:c7";
            };
            networkConfig = {
              DHCP = "no";
              IPv6PrivacyExtensions = "kernel";
            };
            linkConfig.RequiredForOnline = "routable";
          };
        };
      };

      # rTorrent keeps its session and downloads on the dedicated torrents disk
      # (see disko.nix) instead of under /var/lib.
      services.rtorrent = {
        dataDir = "/mnt/torrents/.rtorrent";
        downloadDir = "/mnt/torrents/Downloads";
      };

      systemd.tmpfiles.rules = [
        "d /mnt/torrents 2775 rtorrent rtorrent -"
        "d /mnt/torrents/Downloads 2775 rtorrent rtorrent -"
      ];

    };
}
