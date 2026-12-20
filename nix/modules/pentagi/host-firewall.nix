# Firewall for the PentAGI VM: internet and the inference proxy only.
#
# The DROP rules live in mangle, which runs before filter, so Docker's and
# tailscaled's filter rules can't let anything past them.
_: {
  flake.nixosModules.pentagiFirewall =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      boot.kernel.sysctl."net.ipv4.conf.all.forwarding" = true;

      environment.etc."pentagi/ipv4.rules".text = ''
        *mangle

        # Redeclaring an existing chain empties it; the refill happens in the same transaction.
        :pentagi-guard-fwd - [0:0]
        :pentagi-guard-in - [0:0]

        # Traffic routed between the VM and elsewhere.
        -A pentagi-guard-fwd -i ${config.pentagi.host.interface} -d 192.168.0.0/16 -m comment --comment "home LAN" -j DROP
        -A pentagi-guard-fwd -i ${config.pentagi.host.interface} -d 10.0.0.0/8 -m comment --comment "private range" -j DROP
        -A pentagi-guard-fwd -i ${config.pentagi.host.interface} -d 172.16.0.0/12 -m comment --comment "private range, Docker networks" -j DROP
        -A pentagi-guard-fwd -i ${config.pentagi.host.interface} -d 100.64.0.0/10 -m comment --comment "tailnet" -j DROP
        -A pentagi-guard-fwd -i ${config.pentagi.host.interface} -d 169.254.0.0/16 -m comment --comment "link-local" -j DROP
        -A pentagi-guard-fwd -i ${config.pentagi.host.interface} -d 224.0.0.0/4 -m comment --comment "multicast" -j DROP
        # The router answers its own public IP itself (admin page included).
        -A pentagi-guard-fwd -i ${config.pentagi.host.interface} -m set --match-set pentagi-public dst -m comment --comment "home public IP" -j DROP
        # Out through a physical uplink only, never tailscale0 or a VPN tunnel.
        ${lib.concatMapStringsSep "\n" (
          uplink:
          ''-A pentagi-guard-fwd -i ${config.pentagi.host.interface} -o ${uplink} -m comment --comment "may leave through ${uplink}" -j RETURN''
        ) config.pentagi.host.uplinks}
        -A pentagi-guard-fwd -i ${config.pentagi.host.interface} -m comment --comment "not through an uplink" -j DROP
        # Nothing outside can open a connection to the VM.
        -A pentagi-guard-fwd -o ${config.pentagi.host.interface} -m conntrack --ctstate ESTABLISHED,RELATED -m comment --comment "replies to the VM" -j RETURN
        -A pentagi-guard-fwd -o ${config.pentagi.host.interface} -m comment --comment "nothing opens a connection to the VM" -j DROP

        # Traffic from the VM to home itself.
        -A pentagi-guard-in -i ${config.pentagi.host.interface} -m conntrack --ctstate ESTABLISHED,RELATED -m comment --comment "replies to home" -j RETURN
        -A pentagi-guard-in -i ${config.pentagi.host.interface} -d 10.77.0.1 -p tcp --dport 8080 -m comment --comment "inference proxy" -j RETURN
        -A pentagi-guard-in -i ${config.pentagi.host.interface} -m comment --comment "nothing else on home" -j DROP

        COMMIT

        *filter

        # Past Docker's FORWARD DROP policy; the guards above already ran.
        :pentagi-accept - [0:0]
        -A pentagi-accept -i ${config.pentagi.host.interface} -m comment --comment "passed pentagi-guard-fwd" -j ACCEPT
        -A pentagi-accept -o ${config.pentagi.host.interface} -m conntrack --ctstate ESTABLISHED,RELATED -m comment --comment "replies to the VM" -j ACCEPT

        COMMIT

        *nat

        :pentagi-nat - [0:0]
        ${lib.concatMapStringsSep "\n" (
          uplink: "-A pentagi-nat -s 10.77.0.0/24 -o ${uplink} -j MASQUERADE"
        ) config.pentagi.host.uplinks}

        COMMIT
      '';

      environment.etc."pentagi/ipv6.rules".text = ''
        *mangle

        # The VM network is IPv4 only.
        :pentagi-guard6 - [0:0]
        -A pentagi-guard6 -i ${config.pentagi.host.interface} -m comment --comment "VM network is IPv4 only" -j DROP

        COMMIT
      '';

      # Its own unit, not networking.firewall.extraCommands: removing the
      # module stops this unit, and stopping it removes every rule.
      systemd.services.pentagi-firewall = {
        description = "Firewall rules for the PentAGI VM";
        wantedBy = [ "multi-user.target" ];
        after = [ "firewall.service" ];
        path = [
          config.networking.firewall.package
          pkgs.ipset
        ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };

        script = ''
          # Filled by host-public-ip.nix; the rules need it to exist.
          ipset create -exist pentagi-public hash:ip

          # --noflush leaves Docker's, tailscaled's and NixOS's chains alone.
          iptables-restore -w --noflush ${config.environment.etc."pentagi/ipv4.rules".source}
          ip6tables-restore -w --noflush ${config.environment.etc."pentagi/ipv6.rules".source}

          # Add each jump once; on a reload they're already there.
          if ! iptables -w -t mangle -C FORWARD -j pentagi-guard-fwd 2>/dev/null; then
            iptables -w -t mangle -I FORWARD 1 -j pentagi-guard-fwd
          fi
          if ! iptables -w -t mangle -C INPUT -j pentagi-guard-in 2>/dev/null; then
            iptables -w -t mangle -I INPUT 1 -j pentagi-guard-in
          fi
          if ! ip6tables -w -t mangle -C FORWARD -j pentagi-guard6 2>/dev/null; then
            ip6tables -w -t mangle -I FORWARD 1 -j pentagi-guard6
          fi
          if ! ip6tables -w -t mangle -C INPUT -j pentagi-guard6 2>/dev/null; then
            ip6tables -w -t mangle -I INPUT 1 -j pentagi-guard6
          fi
          if ! iptables -w -C FORWARD -j pentagi-accept 2>/dev/null; then
            iptables -w -I FORWARD 1 -j pentagi-accept
          fi
          if ! iptables -w -t nat -C POSTROUTING -j pentagi-nat 2>/dev/null; then
            iptables -w -t nat -A POSTROUTING -j pentagi-nat
          fi
        '';

        # A config change reloads the rules in place instead of stopping the
        # unit, which would leave the VM unguarded for a moment.
        reloadIfChanged = true;
        reload = config.systemd.services.pentagi-firewall.script;

        # The tap device stops first (host-tap.nix), so the VM is already gone.
        preStop = ''
          # Cut the VM off first, then take the guards away.
          iptables -w -D FORWARD -j pentagi-accept 2>/dev/null || true
          iptables -w -t nat -D POSTROUTING -j pentagi-nat 2>/dev/null || true
          iptables -w -t mangle -D FORWARD -j pentagi-guard-fwd 2>/dev/null || true
          iptables -w -t mangle -D INPUT -j pentagi-guard-in 2>/dev/null || true
          ip6tables -w -t mangle -D FORWARD -j pentagi-guard6 2>/dev/null || true
          ip6tables -w -t mangle -D INPUT -j pentagi-guard6 2>/dev/null || true

          # Empty and delete the chains (-F, -X).
          iptables -w -F pentagi-accept 2>/dev/null || true
          iptables -w -X pentagi-accept 2>/dev/null || true
          iptables -w -t nat -F pentagi-nat 2>/dev/null || true
          iptables -w -t nat -X pentagi-nat 2>/dev/null || true
          iptables -w -t mangle -F pentagi-guard-fwd 2>/dev/null || true
          iptables -w -t mangle -X pentagi-guard-fwd 2>/dev/null || true
          iptables -w -t mangle -F pentagi-guard-in 2>/dev/null || true
          iptables -w -t mangle -X pentagi-guard-in 2>/dev/null || true
          ip6tables -w -t mangle -F pentagi-guard6 2>/dev/null || true
          ip6tables -w -t mangle -X pentagi-guard6 2>/dev/null || true

          # Nothing refers to the sets any more.
          ipset destroy pentagi-public 2>/dev/null || true
          ipset destroy pentagi-public-new 2>/dev/null || true
        '';
      };
    };
}
