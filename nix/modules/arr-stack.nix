{ self, inputs, ... }:
{
  # The *arr stack, rTorrent/Flood and the nginx reverse proxy in front of
  # them. Where rTorrent keeps its data and which ports the firewall opens are
  # host decisions, so they stay with the host.
  flake.nixosModules.arr-stack =
    { lib, config, ... }:
    {

      # rTorrent's download tree is owned `rtorrent:rtorrent`; group members
      # can read it. The *arr stack joins the `rtorrent` group (the shared media
      # group) so it can read/write downloads and import targets, and nginx
      # joins so it can reach rTorrent's RPC socket.
      users.users = {
        sonarr.extraGroups = [ "rtorrent" ];
        radarr.extraGroups = [ "rtorrent" ];
        bazarr.extraGroups = [ "rtorrent" ];
        nginx.extraGroups = [ "rtorrent" ];
      };

      services = {
        nginx =
          let
            mkVirtualHost = name: port: {
              "${name}" = {
                serverName = "${name}.${config.networking.hostName}.local";
                serverAliases = [ "${name}.${config.networking.hostName}.tailscale" ];
                locations = {
                  "/" = {
                    proxyPass = "http://127.0.0.1:${toString port}/";
                    proxyWebsockets = true;
                    recommendedProxySettings = true;
                  };
                };
              };
            };
          in
          {
            enable = true;
            statusPage = true;
            commonHttpConfig = ''
              log_format json escape=json '{'
                '"time":"$time_iso8601",'
                '"remote_addr":"$remote_addr",'
                '"method":"$request_method",'
                '"path":"$uri",'
                '"status":$status,'
                '"bytes":$body_bytes_sent,'
                '"duration":$request_time,'
                '"referer":"$http_referer",'
                '"user_agent":"$http_user_agent",'
                '"vhost":"$host"'
              '}';
              access_log /var/log/nginx/access.log json;
            '';
            # Jellyfin comes from its own module; only proxy it when that's
            # enabled too.
            virtualHosts =
              lib.optionalAttrs config.services.jellyfin.enable (mkVirtualHost "jellyfin" 8096)
              // lib.optionalAttrs config.services.alloy.enable (mkVirtualHost "alloy" 12345)
              // mkVirtualHost "prowlarr" config.services.prowlarr.settings.server.port
              // mkVirtualHost "sonarr" config.services.sonarr.settings.server.port
              // mkVirtualHost "radarr" config.services.radarr.settings.server.port
              // mkVirtualHost "bazarr" config.services.bazarr.listenPort
              // mkVirtualHost "flaresolverr" config.services.flaresolverr.port
              // mkVirtualHost "flood" config.services.flood.port
              // {
                "rtorrent-rpc" = {
                  listen = [
                    {
                      addr = "127.0.0.1";
                      port = 8000;
                    }
                  ];
                  locations."/RPC2".extraConfig = ''
                    scgi_param CONTENT_LENGTH $content_length;
                    scgi_param SCGI 1;
                    scgi_param SCRIPT_NAME /RPC2;
                    scgi_pass unix:/run/rtorrent/rpc.sock;
                  '';
                };
              };
          };

        prowlarr.enable = true;
        sonarr.enable = true;
        radarr.enable = true;
        bazarr.enable = true;
        flaresolverr.enable = true;

        flood = {
          enable = true;
          host = "0.0.0.0";
          port = 5517;
        };

        rtorrent = {
          enable = true;
          port = 50000;
          openFirewall = true;
          configText = lib.mkAfter ''
            # Public-tracker swarm participation
            dht.mode.set = auto
            protocol.pex.set = yes
            trackers.use_udp.set = yes
            protocol.encryption.set = allow_incoming,try_outgoing,enable_retry

            # DHT bootstrap nodes — routing table starts empty and never seeds otherwise
            dht.add_node = "router.bittorrent.com:6881"
            dht.add_node = "dht.transmissionbt.com:6881"
            dht.add_node = "router.utorrent.com:6881"

            # Unlimited rates (seedbox)
            throttle.global_up.max_rate.set_kb = 0
            throttle.global_down.max_rate.set_kb = 0

            # Scale for ~825 torrents on the N150
            throttle.max_uploads.global.set = 1000
            throttle.max_uploads.set = 8
            throttle.min_peers.normal.set = 1
            throttle.max_peers.normal.set = 100
            throttle.min_peers.seed.set = -1
            throttle.max_peers.seed.set = 100
            trackers.numwant.set = 100
            pieces.memory.max.set = 2000M
            network.max_open_sockets.set = 8000
          '';
        };

      };

      systemd.services.rtorrent.serviceConfig.LimitNOFILE = 32768;

      systemd.services.flood.serviceConfig.SupplementaryGroups = [ "rtorrent" ];

    };
}
