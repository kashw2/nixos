{ self, inputs, ... }:
{
  flake.nixosModules.telemetry =
    {
      config,
      lib,
      ...
    }:
    {

      imports = [
        self.nixosModules.alloy
        self.nixosModules.snmpd
        self.nixosModules.hostmetrics
        self.nixosModules.oneuptimeInfrastructureAgent
      ];

      options.telemetry.role = lib.mkOption {
        type = lib.types.enum [
          "host"
          "client"
        ];
        default = "client";
        description = "Whether this machine is a telemetry host (runs the Alloy collector) or a client (only exports metrics).";
      };

      options.telemetry.export.enable = lib.mkEnableOption "shipping telemetry to the OneUptime instance at telemetry.agent.url, via the infrastructure agent, the OTel hostmetrics collector and (on the host) Alloy";

      config = {
        networking.firewall.allowedTCPPorts =
          [ ]
          ++ lib.optionals (config.services.prometheus.exporters.node.enable) [
            config.services.prometheus.exporters.node.port
          ]
          ++ lib.optionals (config.services.prometheus.exporters.nvidia-gpu.enable) [
            config.services.prometheus.exporters.nvidia-gpu.port
          ];

        services = {
          logrotate =
            let
              mkLogRotateSetting = name: filePath: {
                ${name} = {
                  compress = true;
                  delaycompress = true;
                  files = filePath;
                  frequency = "daily";
                  rotate = 7;
                };
              };
            in
            {
              settings = lib.mergeAttrsList (
                lib.mapAttrsToList mkLogRotateSetting {
                  auth = "/var/log/auth.log";
                  cron = "/var/log/cron.log";
                  messages = "/var/log/messages";
                  user = "/var/log/user.log";
                  warn = "/var/log/warn";
                }
              );
            };
          rsyslogd = {
            enable = true;
            extraConfig = ''
              auth,authpriv.*              -/var/log/auth.log
              kern.*                       -/var/log/kernel.log
              cron.*                       -/var/log/cron.log
              user.*                       -/var/log/user.log
            '';
          };
          journald.settings.Journal.MaxRetentionSec = "30day";
          prometheus = {
            exporters = {
              node = {
                enable = true;
                port = 9002;
              };
              postgres = {
                enable = config.services.postgresql.enable;
                runAsLocalSuperUser = true;
              };
              nvidia-gpu = {
                enable = builtins.elem "nvidia" config.services.xserver.videoDrivers;
              };
              smartctl = {
                enable = true;
                listenAddress = "127.0.0.1";
              };
              exportarr-sonarr = {
                enable = config.services.sonarr.enable;
                # exportarr ignores listenAddress; it binds to INTERFACE.
                environment.INTERFACE = "127.0.0.1";
                port = 9707;
                url = "http://127.0.0.1:${toString config.services.sonarr.settings.server.port}";
                apiKeyFile = config.sops.secrets."sonarr/api_key".path;
              };
              exportarr-radarr = {
                enable = config.services.radarr.enable;
                environment.INTERFACE = "127.0.0.1";
                port = 9708;
                url = "http://127.0.0.1:${toString config.services.radarr.settings.server.port}";
                apiKeyFile = config.sops.secrets."radarr/api_key".path;
              };
              exportarr-prowlarr = {
                enable = config.services.prowlarr.enable;
                environment.INTERFACE = "127.0.0.1";
                port = 9709;
                url = "http://127.0.0.1:${toString config.services.prowlarr.settings.server.port}";
                apiKeyFile = config.sops.secrets."prowlarr/api_key".path;
              };
              exportarr-bazarr = {
                enable = config.services.bazarr.enable;
                environment.INTERFACE = "127.0.0.1";
                port = 9710;
                url = "http://127.0.0.1:${toString config.services.bazarr.listenPort}";
                apiKeyFile = config.sops.secrets."bazarr/api_key".path;
              };
            };
          };
        };
      };

    };
}
