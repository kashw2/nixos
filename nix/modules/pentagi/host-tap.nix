# The tap device QEMU attaches the PentAGI VM to. Owned by keanu, so QEMU
# runs without root.
_: {
  flake.nixosModules.pentagiTap =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      config = lib.mkIf config.pentagi.host.createTap {
        systemd.services.pentagi-tap = {
          description = "Tap device for the PentAGI VM";
          wantedBy = [ "multi-user.target" ];
          # Only exists while the firewall rules do: starts after them, stops
          # before them, and stops with them.
          requires = [ "pentagi-firewall.service" ];
          after = [
            "network-pre.target"
            "pentagi-firewall.service"
          ];
          before = [ "network.target" ];
          # A restart would cut a running VM off.
          restartIfChanged = false;
          path = [
            pkgs.iproute2
            pkgs.procps
          ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = ''
            if ! ip link show ${config.pentagi.host.interface} >/dev/null 2>&1; then
              ip tuntap add dev ${config.pentagi.host.interface} mode tap user ${config.pentagi.host.tapOwner}
            fi
            sysctl -w net.ipv6.conf.${config.pentagi.host.interface}.disable_ipv6=1
            ip address replace 10.77.0.1/24 dev ${config.pentagi.host.interface}
            ip link set ${config.pentagi.host.interface} up
          '';
          preStop = ''
            if ip link show ${config.pentagi.host.interface} >/dev/null 2>&1; then
              ip link delete ${config.pentagi.host.interface}
            fi
          '';
        };

        networking.networkmanager.unmanaged = [ config.pentagi.host.interface ];
      };
    };
}
