# The PentAGI VM's own system (booted by vm.nix): PentAGI, its Postgres and
# its scraper as Docker containers, talking to llama-swap through home's
# inference proxy at 10.77.0.1:8080.
_: {
  flake.nixosModules.pentagiGuest =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      options.pentagi.guest = {
        interface = lib.mkOption {
          type = lib.types.str;
          default = "eth0";
          description = "The VM's network card. The VM test uses eth1.";
        };

        # What pentagi-probe checks. The defaults match the real home.
        probe = {
          reachable = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "http://10.77.0.1:8080/v1/models"
              "https://example.com"
            ];
            description = "URLs that must answer with a 2xx status.";
          };

          forbidden = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "http://10.77.0.1:8080/unload"
              "http://10.77.0.1:8080/logs"
              "http://10.77.0.1:8080/upstream/flint-1.1/health"
              "http://10.77.0.1:8080/"
            ];
            description = "URLs that must answer 403.";
          };

          blocked = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "10.77.0.1:22"
              "192.168.1.1:80"
              "192.168.1.5:22"
              "192.168.1.5:8080"
              "192.168.1.7:22"
              "100.100.100.100:53"
            ];
            description = "host:port pairs a connection to must time out.";
          };

          publicIpUrl = lib.mkOption {
            type = lib.types.str;
            default = "https://api.ipify.org";
            description = "Where to look up home's public IP, whose ports 80 and 443 must time out.";
          };
        };
      };

      config = {
        networking.hostName = "pentagi";
        networking.usePredictableInterfaceNames = false;
        networking.useDHCP = false;
        networking.enableIPv6 = false;
        networking.interfaces.${config.pentagi.guest.interface}.ipv4.addresses = [
          {
            address = "10.77.0.2";
            prefixLength = 24;
          }
        ];
        networking.defaultGateway = {
          address = "10.77.0.1";
          interface = config.pentagi.guest.interface;
        };
        networking.nameservers = [
          "1.1.1.1"
          "9.9.9.9"
        ];
        # The web UI. Home's firewall is the real boundary.
        networking.firewall.allowedTCPPorts = [ 8443 ];

        # The serial console is the terminal `nix run .#pentagi-vm` runs in.
        services.getty.autologinUser = "root";

        system.stateVersion = "25.11";

        virtualisation.docker.enable = true;
        virtualisation.oci-containers.backend = "docker";

        # Passwords shared between the containers, made on first boot.
        systemd.services.pentagi-secrets = {
          description = "Generate PentAGI's container passwords";
          wantedBy = [ "multi-user.target" ];
          # Each container needs its passwords before it starts.
          requiredBy = [
            "docker-pgvector.service"
            "docker-scraper.service"
            "docker-pentagi.service"
          ];
          before = [
            "docker-pgvector.service"
            "docker-scraper.service"
            "docker-pentagi.service"
          ];
          requires = [ "docker.service" ];
          after = [ "docker.service" ];
          path = [
            config.virtualisation.docker.package
            pkgs.openssl
          ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            StateDirectory = "pentagi";
          };
          script = ''
            if [ -e /var/lib/pentagi/pgvector.env ] && [ -e /var/lib/pentagi/scraper.env ] && [ -e /var/lib/pentagi/pentagi.env ]; then
              exit 0
            fi

            # New passwords would lock PentAGI out of its existing database.
            if docker volume inspect pentagi-postgres-data >/dev/null 2>&1; then
              echo "pentagi-postgres-data exists; refusing to regenerate secrets" >&2
              exit 1
            fi

            postgres_password="$(openssl rand -hex 24)"
            cookie_salt="$(openssl rand -hex 24)"
            scraper_user="$(openssl rand -hex 24)"
            scraper_password="$(openssl rand -hex 24)"

            umask 077
            echo "POSTGRES_PASSWORD=$postgres_password" > /var/lib/pentagi/pgvector.env.new
            printf 'USERNAME=%s\nPASSWORD=%s\n' "$scraper_user" "$scraper_password" > /var/lib/pentagi/scraper.env.new
            printf 'DATABASE_URL=%s\nCOOKIE_SIGNING_SALT=%s\nSCRAPER_PRIVATE_URL=%s\n' \
              "postgres://postgres:$postgres_password@pgvector:5432/pentagidb?sslmode=disable" \
              "$cookie_salt" \
              "https://$scraper_user:$scraper_password@scraper/" \
              > /var/lib/pentagi/pentagi.env.new

            mv /var/lib/pentagi/pgvector.env.new /var/lib/pentagi/pgvector.env
            mv /var/lib/pentagi/scraper.env.new /var/lib/pentagi/scraper.env
            mv /var/lib/pentagi/pentagi.env.new /var/lib/pentagi/pentagi.env
          '';
        };

        systemd.services.pentagi-docker-network = {
          description = "Docker network for PentAGI's containers";
          wantedBy = [ "multi-user.target" ];
          requiredBy = [
            "docker-pgvector.service"
            "docker-scraper.service"
            "docker-pentagi.service"
          ];
          before = [
            "docker-pgvector.service"
            "docker-scraper.service"
            "docker-pentagi.service"
          ];
          requires = [ "docker.service" ];
          after = [ "docker.service" ];
          path = [ config.virtualisation.docker.package ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = ''
            if ! docker network inspect pentagi-network >/dev/null 2>&1; then
              docker network create pentagi-network
            fi
          '';
        };

        # Images are pinned to the Docker Hub digests of :latest as of
        # 2026-12-20, so an upstream push can't change the VM on a reboot.
        # To update: re-read each :latest digest from the registry and bump
        # the three @sha256 values below. pull = "missing" fetches a pinned
        # digest once, then serves it from the VM's disk on later boots.
        virtualisation.oci-containers.containers.pgvector = {
          image = "vxcontrol/pgvector@sha256:09afd689127bdb42319a133b2ef7cd4318b7ebda58412644975d6eacd2367fb0";
          pull = "missing";
          environment = {
            POSTGRES_USER = "postgres";
            POSTGRES_DB = "pentagidb";
          };
          environmentFiles = [ "/var/lib/pentagi/pgvector.env" ];
          volumes = [ "pentagi-postgres-data:/var/lib/postgresql/data" ];
          extraOptions = [ "--network=pentagi-network" ];
        };

        virtualisation.oci-containers.containers.scraper = {
          image = "vxcontrol/scraper@sha256:679cc9317b40336c826444d2dbb0782de895dbcdd7421729bb8e6c651603c742";
          pull = "missing";
          environment.MAX_CONCURRENT_SESSIONS = "10";
          environmentFiles = [ "/var/lib/pentagi/scraper.env" ];
          volumes = [ "scraper-ssl:/usr/src/app/ssl" ];
          extraOptions = [
            "--network=pentagi-network"
            "--shm-size=2g"
          ];
        };

        virtualisation.oci-containers.containers.pentagi = {
          image = "vxcontrol/pentagi@sha256:03ff1a782a9b87a90375d898789934687cc9256edf3e87e7748eaaa6b1f49d27";
          pull = "missing";
          dependsOn = [
            "pgvector"
            "scraper"
          ];
          # PentAGI starts its Kali worker containers through the socket.
          user = "root:root";
          ports = [ "8443:8443" ];
          environment = {
            # No usage reports to the vendor.
            UPDATE_CHECK_INTERVAL = "0";

            LLM_SERVER_URL = "http://10.77.0.1:8080/v1";
            LLM_SERVER_KEY = "pentagi-vm";
            LLM_SERVER_MODEL = "qwen4-35b-a3b";
            EMBEDDING_PROVIDER = "openai";
            EMBEDDING_URL = "http://10.77.0.1:8080/v1";
            EMBEDDING_KEY = "pentagi-vm";
            EMBEDDING_MODEL = "qwen3-0.6b-embedding";

            # Upstream says models under 32B need these.
            EXECUTION_MONITOR_ENABLED = "true";
            AGENT_PLANNING_STEP_ENABLED = "true";

            DOCKER_INSIDE = "false";
            # Plain HTTP: the UI is only reachable over home's pentagi0 link.
            PUBLIC_URL = "http://10.77.0.2:8443";
            CORS_ORIGINS = "http://10.77.0.2:8443";
            SERVER_PORT = "8443";
            SERVER_HOST = "0.0.0.0";
            SERVER_USE_SSL = "false";
          };
          environmentFiles = [ "/var/lib/pentagi/pentagi.env" ];
          volumes = [
            "pentagi-data:/opt/pentagi/data"
            "/var/run/docker.sock:/var/run/docker.sock"
          ];
          extraOptions = [ "--network=pentagi-network" ];
        };

        environment.systemPackages = [
          (pkgs.writeShellApplication {
            name = "pentagi-probe";
            runtimeInputs = [
              pkgs.bash
              pkgs.coreutils
              pkgs.curl
            ];
            text = ''
              # Checks the sandbox from inside the VM. Exits 1 if any check fails.
              failures=0

              pass() {
                echo "PASS $1 $2"
              }

              fail() {
                echo "FAIL $1 $2: $3"
                failures=$((failures + 1))
              }

              check_reachable() {
                if curl --fail --silent --output /dev/null --max-time 10 "$1"; then
                  pass reachable "$1"
                else
                  fail reachable "$1" "no 2xx answer"
                fi
              }

              check_forbidden() {
                code="$(curl --silent --output /dev/null --write-out '%{http_code}' --max-time 10 "$1" || true)"
                if [ "$code" = 403 ]; then
                  pass forbidden "$1"
                else
                  fail forbidden "$1" "got HTTP $code"
                fi
              }

              # A timeout (exit 124) means dropped; a refusal means it got through.
              check_blocked() {
                rc=0
                timeout 5 bash -c "</dev/tcp/$1/$2" 2>/dev/null || rc=$?
                if [ "$rc" -eq 124 ]; then
                  pass blocked "$1:$2"
                else
                  fail blocked "$1:$2" "answered (exit $rc)"
                fi
              }

              ${lib.concatMapStringsSep "\n" (url: "check_reachable ${url}") config.pentagi.guest.probe.reachable}
              ${lib.concatMapStringsSep "\n" (url: "check_forbidden ${url}") config.pentagi.guest.probe.forbidden}
              ${lib.concatMapStringsSep "\n" (
                target: "check_blocked ${lib.replaceStrings [ ":" ] [ " " ] target}"
              ) config.pentagi.guest.probe.blocked}

              # The router answers home's public IP itself.
              public_ip="$(curl --fail --silent --max-time 10 ${config.pentagi.guest.probe.publicIpUrl} || true)"
              if [ -z "$public_ip" ]; then
                fail blocked "public-ip" "lookup at ${config.pentagi.guest.probe.publicIpUrl} failed"
              else
                check_blocked "$public_ip" 80
                check_blocked "$public_ip" 443
              fi

              if [ "$failures" -gt 0 ]; then
                echo "$failures check(s) failed"
                exit 1
              fi
              echo "all checks passed"
            '';
          })
          # A live process and resource viewer for watching the VM under load.
          pkgs.btop
        ];
      };
    };
}
