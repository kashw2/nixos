# Keeps home's public IP in the pentagi-public set, so the VM can't reach the
# router's admin page through it.
_: {
  flake.nixosModules.pentagiPublicIp =
    { pkgs, lib, ... }:
    let
      # Used twice: on PATH and by the service.
      publicIpCommand = pkgs.writeShellApplication {
        name = "pentagi-public-ip";
        runtimeInputs = [
          pkgs.curl
          pkgs.ipset
        ];
        text = ''
          # Usage: pentagi-public-ip [IPV4]

          if [ $# -ge 1 ]; then
            ip="$1"
          else
            ip="$(curl -4 --fail --silent --show-error --max-time 10 https://api.ipify.org)"
          fi

          # A bad lookup keeps the last good value.
          if ! [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
            echo "pentagi-public-ip: not an IPv4 address: '$ip'" >&2
            exit 1
          fi

          # Swap in a filled set so pentagi-public is never empty.
          ipset create -exist pentagi-public hash:ip
          ipset create -exist pentagi-public-new hash:ip
          ipset flush pentagi-public-new
          ipset add pentagi-public-new "$ip"
          ipset swap pentagi-public-new pentagi-public
          ipset destroy pentagi-public-new

          echo "pentagi-public-ip: blocking $ip"
        '';
      };
    in
    {
      environment.systemPackages = [ publicIpCommand ];

      systemd.services.pentagi-public-ip = {
        description = "Put home's public IP on the PentAGI VM's block list";
        wants = [ "network-online.target" ];
        after = [
          "network-online.target"
          "pentagi-firewall.service"
        ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = lib.getExe publicIpCommand;
          # DNS can be down at boot or mid-switch; don't leave the list
          # empty until the next timer run.
          Restart = "on-failure";
          RestartSec = "30s";
        };
      };

      systemd.timers.pentagi-public-ip = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "1min";
          OnUnitActiveSec = "15min";
        };
      };
    };
}
