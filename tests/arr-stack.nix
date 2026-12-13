{ self, inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages.arr-stack =
        (inputs.nixpkgs.lib.nixos.runTest {
          hostPkgs = pkgs;
          name = "arr-stack";
          nodes.machine =
            { ... }:
            {
              imports = [ self.nixosModules.arr-stack ];
              virtualisation.memorySize = 4096;
              virtualisation.diskSize = 6144;

              # The vhost server names derive from the hostname; match media's
              # so the test uses the names media actually serves.
              networking.hostName = "media";

              # Unmatched Host headers would otherwise land on the first vhost
              # (bazarr), which answers 200 for any path. Make them 404 so the
              # Host-header checks only pass when the named vhost matches.
              services.nginx.virtualHosts.unmatched = {
                default = true;
                locations."/".return = "404";
              };
            };
          testScript = ''
            machine.wait_for_unit("nginx.service")
            machine.wait_for_unit("prowlarr.service")
            machine.wait_for_unit("sonarr.service")
            machine.wait_for_unit("radarr.service")
            machine.wait_for_unit("bazarr.service")
            machine.wait_for_unit("flaresolverr.service")
            machine.wait_for_unit("flood.service")
            machine.wait_for_unit("rtorrent.service")
            machine.wait_for_open_port(80)
            machine.wait_for_open_port(9696)
            machine.wait_for_open_port(8989)
            machine.wait_for_open_port(7878)
            machine.wait_for_open_port(6767)
            machine.wait_for_open_port(8191)
            machine.wait_for_open_port(5517)
            machine.wait_until_succeeds("curl --fail --silent http://127.0.0.1:9696/ping", timeout=60)
            machine.wait_until_succeeds("curl --fail --silent http://127.0.0.1:8989/ping", timeout=60)
            machine.wait_until_succeeds("curl --fail --silent http://127.0.0.1:7878/ping", timeout=60)

            machine.fail("curl --fail --silent -H 'Host: unknown.media.local' http://127.0.0.1/")

            for name, path in [
                ("prowlarr", "/ping"),
                ("sonarr", "/ping"),
                ("radarr", "/ping"),
                ("bazarr", "/"),
                ("flaresolverr", "/health"),
                ("flood", "/"),
            ]:
                for domain in ["local", "tailscale"]:
                    machine.wait_until_succeeds(
                        f"curl --fail --silent -H 'Host: {name}.media.{domain}' http://127.0.0.1{path}",
                        timeout=120,
                    )

            machine.succeed("grep -q '\"vhost\":\"sonarr.media.local\"' /var/log/nginx/access.log")
            machine.succeed("curl --fail --silent http://127.0.0.1/nginx_status | grep -q 'Active connections'")

            # nginx reaches rTorrent's RPC socket through its `rtorrent` group.
            machine.wait_until_succeeds(
                "curl --fail --silent -H 'Content-Type: text/xml'"
                " --data '<?xml version=\"1.0\"?><methodCall><methodName>system.client_version</methodName></methodCall>'"
                " http://127.0.0.1:8000/RPC2 | grep -q methodResponse",
                timeout=120,
            )
          '';
        }).config.result;
    };
}
