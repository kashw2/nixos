{ self, inputs, ... }:
{
  flake.nixosModules.homelab =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    {

      imports = [
        self.nixosModules.homelabHardwareConfiguration
        self.nixosModules.homelabDiskoConfiguration
        self.nixosModules.impermanence
        self.nixosModules.serverTemplate
        self.nixosModules.keanu
      ];

      telemetry.role = "client";

      # For some reason the homelab host doesn't like systemd-boot which is provided by the serverTemplate module
      # We force it to use grub here
      # TODO: Figure out why this is the case and remove the need for forcing a different boot loader configuration on a server
      boot.loader.grub = {
        enable = lib.mkForce true;
        configurationLimit = 5;
        efiSupport = true;
        efiInstallAsRemovable = true;
      };
      boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
      boot.loader.systemd-boot.enable = lib.mkForce false;

      impermanence.enable = false;

      networking = {
        hostName = "homelab";
        defaultGateway = {
          address = "192.168.1.1";
          interface = "eno1";
        };
        useNetworkd = true;
        firewall.allowedTCPPorts = [
          5201 # iperf3
        ];
        interfaces = {
          eno1 = {
            useDHCP = false;
            ipv4.addresses = [
              {
                address = "192.168.1.7";
                prefixLength = 24;
              }
            ];
          };
        };
      };

      systemd.network = {
        enable = true;
        networks = {
          "40-eno1" = {
            enable = true;
            name = "eno1";
            gateway = [ "192.168.1.1" ];
            # DHCP is off, so without this resolved falls back to its built-in
            # public resolvers; use the router like the DHCP hosts do.
            dns = [ "192.168.1.1" ];
            address = [ "192.168.1.7" ];
            routes = [
              {
                Gateway = "192.168.1.1";
              }
            ];
            matchConfig = {
              Name = "eno1";
              Host = "homelab";
              MACAddress = "6c:0b:84:e2:82:4b";
            };
            networkConfig = {
              DHCP = "no";
              IPv6PrivacyExtensions = "kernel";
            };
            linkConfig.RequiredForOnline = "routable";
          };
        };
      };

    };
}
