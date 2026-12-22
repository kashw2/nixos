# The PentAGI VM's system (booted by vm.nix): PentAGI, Postgres and the
# scraper as Docker containers. DeepSeek backend; key via QEMU fw_cfg.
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

        # pentagi-probe's defaults, matching the real home.
        probe = {
          reachable = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "https://example.com"
            ];
            description = "URLs that must answer with a 2xx status.";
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

        # qemu_fw_cfg exposes the DeepSeek key blob vm.nix passes under
        # /sys/firmware; the pentagi container reads it as an env-file (below).
        boot.kernelModules = [ "qemu_fw_cfg" ];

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

        # Pinned to the :latest digests on 2026-12-20 so an upstream push
        # can't change the VM; pull = "missing" fetches each once. Re-read the
        # digests to update.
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

            # DEEPSEEK_API_KEY arrives over fw_cfg (see environmentFiles).
            # No embeddings API, so memory is off.
            EMBEDDING_PROVIDER = "none";

            DOCKER_INSIDE = "false";
            # Plain HTTP: the UI is only reachable over home's pentagi0 link.
            PUBLIC_URL = "http://10.77.0.2:8443";
            CORS_ORIGINS = "http://10.77.0.2:8443";
            SERVER_PORT = "8443";
            SERVER_HOST = "0.0.0.0";
            SERVER_USE_SSL = "false";

            # Summarizer limits raised for DeepSeek flash's 1M window; the
            # 64 KB / 10-section defaults re-summarize on every scan dump.
            SUMMARIZER_MAX_QA_BYTES = "524288";
            SUMMARIZER_MAX_QA_SECTIONS = "40";
            SUMMARIZER_LAST_SEC_BYTES = "204800";
            SUMMARIZER_KEEP_QA_SECTIONS = "4";
          };
          environmentFiles = [
            "/var/lib/pentagi/pentagi.env"
            # DEEPSEEK_API_KEY, passed in by vm.nix over fw_cfg. Absent (key
            # not deployed) → the container won't start.
            "/sys/firmware/qemu_fw_cfg/by_name/opt/deepseek-env/raw"
          ];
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
          # Process/resource viewer for watching the VM under load.
          pkgs.btop
        ];
      };
    };
}
