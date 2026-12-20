# Checks the PentAGI sandbox network (nix/modules/pentagi/host*.nix).
#
#   guest ── vlan 1 ── home ── vlan 2 ── router ── vlan 3 ── internet
#                        └──── vlan 4 ── tunnel (tailscale0/VPN stand-in)
#
#   tapcheck (vlan 5) runs the module with a real tap device.
#
# Each web server answers with its machine's name.
{ self, inputs, ... }:
{
  perSystem =
    {
      pkgs,
      lib,
      self',
      ...
    }:
    {
      packages.pentagi-isolation =
        (inputs.nixpkgs.lib.nixos.runTest {
          hostPkgs = pkgs;
          name = "pentagi-isolation";

          defaults.environment.systemPackages = [ pkgs.curl ];

          nodes.home = {
            imports = [ self.nixosModules.pentagiHost ];

            virtualisation.vlans = [
              1
              2
              4
            ];
            virtualisation.memorySize = 1536;

            networking.interfaces.eth1 = {
              ipv4.addresses = lib.mkForce [
                {
                  address = "10.77.0.1";
                  prefixLength = 24;
                }
              ];
              ipv6.addresses = lib.mkForce [ ];
            };
            networking.interfaces.eth2 = {
              ipv4.addresses = lib.mkForce [
                {
                  address = "192.168.1.5";
                  prefixLength = 24;
                }
              ];
              ipv6.addresses = lib.mkForce [ ];
            };
            networking.interfaces.eth3 = {
              ipv4.addresses = lib.mkForce [
                {
                  address = "100.64.0.5";
                  prefixLength = 24;
                }
              ];
              ipv6.addresses = lib.mkForce [ ];
            };
            networking.defaultGateway = {
              address = "192.168.1.1";
              interface = "eth2";
            };

            pentagi.host = {
              interface = "eth1";
              createTap = false;
              uplinks = [ "eth2" ];
            };

            # Sets the FORWARD policy to DROP, as on the real home.
            virtualisation.docker.enable = true;

            services.openssh.enable = true;
            environment.systemPackages = [ pkgs.ipset ];

            # Stands in for llama-swap on localhost:8080. Each path answers
            # "llama:<path>". The first three are the inference API; the rest
            # are llama-swap controls the proxy must refuse.
            systemd.services.llama-standin = {
              wantedBy = [ "multi-user.target" ];
              after = [ "network.target" ];
              serviceConfig.ExecStart = "${lib.getExe pkgs.python3} -m http.server 8080 --bind 127.0.0.1 --directory ${
                pkgs.linkFarm "llama-standin" {
                  "v1/models" = pkgs.writeText "models" "llama:v1/models";
                  "v1/chat/completions" = pkgs.writeText "completions" "llama:v1/chat/completions";
                  "v1/embeddings" = pkgs.writeText "embeddings" "llama:v1/embeddings";
                  "unload" = pkgs.writeText "unload" "llama:unload";
                  "logs" = pkgs.writeText "logs" "llama:logs";
                  "upstream/flint-1.1/health" = pkgs.writeText "health" "llama:upstream/flint-1.1/health";
                }
              }";
            };
          };

          # The PentAGI VM's system, without its containers (no image pulls
          # here). Port 8443 stands in for the web UI.
          nodes.guest = {
            imports = [ self.nixosModules.pentagiGuest ];

            virtualisation.vlans = [ 1 ];

            pentagi.guest.interface = "eth1";
            pentagi.guest.probe = {
              reachable = [
                "http://203.0.113.10/"
                "http://10.77.0.1:8080/v1/models"
              ];
              blocked = [
                "10.77.0.1:22"
                "192.168.1.5:22"
                "192.168.1.1:80"
                "100.64.0.1:80"
              ];
              publicIpUrl = "http://203.0.113.10/ip";
            };
            virtualisation.oci-containers.containers = lib.mkForce { };

            # Drop the address the test framework adds next to 10.77.0.2.
            networking.interfaces.eth1 = {
              ipv4.addresses = lib.mkForce [
                {
                  address = "10.77.0.2";
                  prefixLength = 24;
                }
              ];
              ipv6.addresses = lib.mkForce [ ];
            };

            systemd.services.web = {
              wantedBy = [ "multi-user.target" ];
              after = [ "network.target" ];
              serviceConfig.ExecStart = "${lib.getExe pkgs.python3} -m http.server 8443 --directory ${pkgs.writeTextDir "index.html" "guest"}";
            };
          };

          # Port 80 stands in for the router's admin page.
          nodes.router = {
            virtualisation.vlans = [
              2
              3
            ];
            virtualisation.memorySize = 512;

            networking.interfaces.eth1 = {
              ipv4.addresses = lib.mkForce [
                {
                  address = "192.168.1.1";
                  prefixLength = 24;
                }
              ];
              ipv6.addresses = lib.mkForce [ ];
            };
            networking.interfaces.eth2 = {
              ipv4.addresses = lib.mkForce [
                {
                  address = "203.0.113.1";
                  prefixLength = 24;
                }
              ];
              ipv6.addresses = lib.mkForce [ ];
            };
            networking.nat = {
              enable = true;
              internalInterfaces = [ "eth1" ];
              externalInterface = "eth2";
            };

            networking.firewall.allowedTCPPorts = [ 80 ];
            systemd.services.web = {
              wantedBy = [ "multi-user.target" ];
              after = [ "network.target" ];
              serviceConfig.ExecStart = "${lib.getExe pkgs.python3} -m http.server 80 --directory ${pkgs.writeTextDir "index.html" "router"}";
            };
          };

          # /ip answers with home's public address, like api.ipify.org.
          nodes.internet = {
            virtualisation.vlans = [ 3 ];
            virtualisation.memorySize = 512;

            networking.interfaces.eth1 = {
              ipv4.addresses = lib.mkForce [
                {
                  address = "203.0.113.10";
                  prefixLength = 24;
                }
              ];
              ipv6.addresses = lib.mkForce [ ];
            };

            networking.firewall.allowedTCPPorts = [ 80 ];
            systemd.services.web = {
              wantedBy = [ "multi-user.target" ];
              after = [ "network.target" ];
              serviceConfig.ExecStart = "${lib.getExe pkgs.python3} -m http.server 80 --directory ${
                pkgs.linkFarm "internet-web" {
                  "index.html" = pkgs.writeText "index.html" "internet";
                  "ip" = pkgs.writeText "ip" "203.0.113.1";
                }
              }";
            };
          };

          # Also answers on the internet's address and routes back to the
          # guest, so a leak shows up as an answer, not a timeout.
          nodes.tunnel = {
            virtualisation.vlans = [ 4 ];
            virtualisation.memorySize = 512;

            networking.interfaces.eth1 = {
              ipv4.addresses = lib.mkForce [
                {
                  address = "100.64.0.1";
                  prefixLength = 24;
                }
                {
                  address = "203.0.113.10";
                  prefixLength = 32;
                }
              ];
              ipv6.addresses = lib.mkForce [ ];
              ipv4.routes = [
                {
                  address = "10.77.0.0";
                  prefixLength = 24;
                  via = "100.64.0.5";
                }
              ];
            };

            networking.firewall.allowedTCPPorts = [ 80 ];
            systemd.services.web = {
              wantedBy = [ "multi-user.target" ];
              after = [ "network.target" ];
              serviceConfig.ExecStart = "${lib.getExe pkgs.python3} -m http.server 80 --directory ${pkgs.writeTextDir "index.html" "tunnel"}";
            };
          };

          nodes.tapcheck = {
            imports = [ self.nixosModules.pentagiHost ];

            virtualisation.vlans = [ 5 ];
            virtualisation.memorySize = 512;

            pentagi.host.uplinks = [ "eth1" ];
            users.users.keanu.isNormalUser = true;
          };

          testScript = ''
            def reachable(node, url, body):
                out = node.succeed(f"curl --fail --silent --max-time 5 {url}")
                assert body in out, f"{url}: expected {body!r}, got {out!r}"

            def blocked(node, host, port):
                # A timeout (exit 124) means dropped; a refusal means it got through.
                node.succeed(f"rc=0; timeout 5 bash -c '</dev/tcp/{host}/{port}' || rc=$?; test $rc -eq 124")

            def boundary_holds():
                reachable(guest, "http://203.0.113.10/", "internet")
                blocked(guest, "10.77.0.1", 22)
                blocked(guest, "192.168.1.5", 22)
                blocked(guest, "192.168.1.1", 80)
                blocked(guest, "100.64.0.1", 80)
                reachable(guest, "http://10.77.0.1:8080/v1/models", "llama:v1/models")

            start_all()
            home.wait_for_unit("docker.service")
            home.wait_for_unit("firewall.service")
            home.wait_for_unit("sshd.service")
            home.wait_for_unit("multi-user.target")
            home.wait_for_open_port(8080, "127.0.0.1")
            guest.wait_for_open_port(8443)
            router.wait_for_open_port(80)
            internet.wait_for_open_port(80)
            tunnel.wait_for_open_port(80)

            with subtest("internet yes, home/LAN/tailnet no"):
                boundary_holds()

            with subtest("a Tailscale-style FORWARD accept at the top changes nothing"):
                home.succeed("iptables -I FORWARD 1 -o eth3 -j ACCEPT")
                blocked(guest, "100.64.0.1", 80)

            with subtest("a full-tunnel route doesn't leak: direct or not at all"):
                home.succeed("ip route add 203.0.113.0/24 via 100.64.0.1 dev eth3")
                blocked(guest, "203.0.113.10", 80)
                home.succeed("ip route del 203.0.113.0/24 via 100.64.0.1 dev eth3")
                reachable(guest, "http://203.0.113.10/", "internet")

            with subtest("home's public IP is blocked (router hairpin)"):
                home.succeed("pentagi-public-ip 203.0.113.1")
                blocked(guest, "203.0.113.1", 80)

            with subtest("a bad lookup keeps the last good value"):
                home.fail("pentagi-public-ip not-an-ip")
                home.succeed("ipset test pentagi-public 203.0.113.1")

            with subtest("a failed lookup retries in 30s, not at the next 15-minute timer"):
                home.succeed("systemctl show -p Restart --value pentagi-public-ip | grep -qx on-failure")
                home.succeed("systemctl show -p RestartUSec --value pentagi-public-ip | grep -qx 30s")

            with subtest("nothing gets in from the LAN; home can reach the UI"):
                router.succeed("ip route add 10.77.0.0/24 via 192.168.1.5")
                blocked(router, "10.77.0.2", 8443)
                reachable(home, "http://10.77.0.2:8443/", "guest")

            with subtest("only inference paths reach llama-swap"):
                reachable(guest, "http://10.77.0.1:8080/v1/models", "llama:v1/models")
                reachable(guest, "http://10.77.0.1:8080/v1/chat/completions", "llama:v1/chat/completions")
                reachable(guest, "http://10.77.0.1:8080/v1/embeddings", "llama:v1/embeddings")
                for path in ["unload", "logs", "upstream/flint-1.1/health", ""]:
                    code = guest.succeed(f"curl --silent --output /dev/null --write-out '%{{http_code}}' --max-time 5 http://10.77.0.1:8080/{path}").strip()
                    assert code == "403", f"/{path}: expected 403, got {code}"
                blocked(router, "192.168.1.5", 8080)
                # The router has a route to 10.77.0.0/24 from the subtest above.
                blocked(router, "10.77.0.1", 8080)

            with subtest("Docker restart, then firewall restart"):
                home.succeed("systemctl restart docker")
                boundary_holds()
                home.succeed("systemctl restart firewall")
                boundary_holds()

            with subtest("first-boot secrets are consistent and stable"):
                guest.wait_for_unit("pentagi-secrets.service")
                env = lambda f: dict(l.split("=", 1) for l in guest.succeed(f"cat /var/lib/pentagi/{f}.env").split())
                pg, sc, pa = env("pgvector"), env("scraper"), env("pentagi")
                assert pa["DATABASE_URL"] == f"postgres://postgres:{pg['POSTGRES_PASSWORD']}@pgvector:5432/pentagidb?sslmode=disable"
                assert pa["SCRAPER_PRIVATE_URL"] == f"https://{sc['USERNAME']}:{sc['PASSWORD']}@scraper/"
                assert len(pa["COOKIE_SIGNING_SALT"]) >= 32
                guest.succeed("stat -c %a /var/lib/pentagi/pentagi.env | grep -qx 600")
                before = guest.succeed("sha256sum /var/lib/pentagi/*.env")
                guest.succeed("systemctl restart pentagi-secrets")
                assert guest.succeed("sha256sum /var/lib/pentagi/*.env") == before

            with subtest("docker network exists; no IPv6"):
                guest.wait_for_unit("pentagi-docker-network.service")
                guest.succeed("docker network inspect pentagi-network")
                guest.fail("ip -6 addr show dev eth1 | grep -q inet6")

            with subtest("pentagi-probe passes, and fails when the guard is gone"):
                guest.succeed("pentagi-probe")
                home.succeed("iptables -t mangle -D FORWARD -j pentagi-guard-fwd")
                guest.fail("pentagi-probe")
                home.succeed("systemctl reload pentagi-firewall")
                guest.succeed("pentagi-probe")

            with subtest("secrets are not regenerated over an existing database"):
                guest.succeed("docker volume create pentagi-postgres-data && rm /var/lib/pentagi/*.env")
                guest.fail("systemctl restart pentagi-secrets")
                guest.succeed("journalctl -u pentagi-secrets | grep -q 'pentagi-postgres-data exists'")

            with subtest("stopping pentagi-firewall removes every rule, chain and set"):
                home.succeed("systemctl stop pentagi-firewall")
                home.fail("iptables-save | grep pentagi")
                home.fail("ip6tables-save | grep pentagi")
                home.fail("ipset list pentagi-public")
                home.succeed("systemctl start pentagi-firewall")
                home.succeed("pentagi-public-ip 203.0.113.1")
                boundary_holds()

            with subtest("the tap device exists only while its unit runs"):
                tapcheck.wait_for_unit("pentagi-tap.service")
                tapcheck.succeed("ip -4 address show dev pentagi0 | grep 10.77.0.1/24")
                tapcheck.succeed('test "$(cat /sys/class/net/pentagi0/owner)" = "$(id -u keanu)"')
                tapcheck.succeed("systemctl stop pentagi-tap")
                tapcheck.fail("ip link show pentagi0")
                # Stopping the firewall unit takes the tap with it.
                tapcheck.succeed("systemctl start pentagi-tap")
                tapcheck.succeed("systemctl stop pentagi-firewall")
                tapcheck.fail("ip link show pentagi0")

            with subtest("launcher: hardened QEMU command line"):
                run = home.succeed("grep -o '/nix/store/[^\"]*/bin/run-pentagi-vm' ${self'.packages.pentagi-vm}/bin/pentagi-vm | head -1").strip()
                home.succeed(f"grep -q 'ifname=pentagi0' {run}")
                home.succeed(f"grep -q -- '-m 4096' {run}")
                home.succeed(f"grep -q -- '-smp 2' {run}")
                home.fail(f"grep -qE -- '-virtfs|vhost-user-fs|hostfwd|-netdev user' {run}")

            with subtest("launcher: 100 GB disk"):
                home.succeed(f"grep -q '102400M' {run}")

            with subtest("launcher: refuses without the tap, creates nothing"):
                out = home.fail("HOME=/root ${self'.packages.pentagi-vm}/bin/pentagi-vm 2>&1")
                assert "pentagi0" in out, out
                home.fail("test -e /root/.local/share/pentagi")

            with subtest("launcher: refuses a second instance"):
                home.succeed("ip tuntap add dev pentagi0 mode tap")
                home.succeed("mkdir -p /root/.local/share/pentagi && (setsid flock /root/.local/share/pentagi/lock sleep 120 >/dev/null 2>&1 &) && sleep 1")
                out = home.fail("HOME=/root ${self'.packages.pentagi-vm}/bin/pentagi-vm 2>&1")
                assert "already running" in out, out
                home.fail("ls /root/.local/share/pentagi | grep -v lock")
          '';
        }).config.result;
    };
}
