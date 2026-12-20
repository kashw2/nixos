# Lets the PentAGI VM use llama-swap's inference API (chat, embeddings, the
# model list) and nothing else, such as unloading models or reading logs.
#
# Its own nginx instance rather than services.nginx: with DynamicUser and
# only a runtime directory it leaves nothing behind when removed.
_: {
  flake.nixosModules.pentagiProxy =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      environment.etc."pentagi/proxy.conf".text = ''
        daemon off;
        error_log stderr;
        pid /run/pentagi-proxy/nginx.pid;
        worker_processes 1;

        events {}

        http {
          access_log off;
          client_max_body_size 64m;

          client_body_temp_path /run/pentagi-proxy/client_body;
          proxy_temp_path /run/pentagi-proxy/proxy;
          fastcgi_temp_path /run/pentagi-proxy/fastcgi;
          uwsgi_temp_path /run/pentagi-proxy/uwsgi;
          scgi_temp_path /run/pentagi-proxy/scgi;

          server {
            listen 10.77.0.1:8080;

            location = /v1/models {
              proxy_pass http://127.0.0.1:${toString config.services.llama-swap.port};
            }

            location = /v1/embeddings {
              proxy_pass http://127.0.0.1:${toString config.services.llama-swap.port};
            }

            # Streams its answer, and can wait minutes for a model to load.
            location = /v1/chat/completions {
              proxy_pass http://127.0.0.1:${toString config.services.llama-swap.port};
              proxy_http_version 1.1;
              proxy_buffering off;
              proxy_read_timeout 3600s;
            }

            location / {
              return 403;
            }
          }
        }
      '';

      systemd.services.pentagi-proxy = {
        description = "Inference-only proxy from the PentAGI VM to llama-swap";
        wantedBy = [ "multi-user.target" ];
        # Listens on the tap device's address.
        requires = lib.optionals config.pentagi.host.createTap [ "pentagi-tap.service" ];
        after = [
          "network.target"
        ]
        ++ lib.optionals config.pentagi.host.createTap [ "pentagi-tap.service" ];
        serviceConfig = {
          ExecStart = "${lib.getExe pkgs.nginx} -c ${
            config.environment.etc."pentagi/proxy.conf".source
          } -p /run/pentagi-proxy -e stderr";
          DynamicUser = true;
          RuntimeDirectory = "pentagi-proxy";
          Restart = "on-failure";
        };
      };

      networking.firewall.interfaces.${config.pentagi.host.interface}.allowedTCPPorts = [ 8080 ];

      assertions = [
        {
          assertion =
            !config.services.llama-swap.enable
            || (config.services.llama-swap.settings.models or { }) ? "qwen4-35b-a3b";
          message = "pentagi: llama-swap has no qwen4-35b-a3b model, which PentAGI chats with.";
        }
        {
          assertion =
            !config.services.llama-swap.enable
            || (config.services.llama-swap.settings.models or { }) ? "qwen3-0.6b-embedding";
          message = "pentagi: llama-swap has no qwen3-0.6b-embedding model, which PentAGI embeds with.";
        }
      ];
    };
}
