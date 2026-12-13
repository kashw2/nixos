{ self, inputs, ... }:
{
  flake.nixosModules.oracle =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    {

      imports = [
        self.nixosModules.oracleHardwareConfiguration
        self.nixosModules.impermanence
        self.nixosModules.serverTemplate
        self.nixosModules.keanu
        self.nixosModules.binaryCache
      ];

      telemetry.role = "client";

      # nixos-infect keeps Ubuntu's ext4 root in place (the 1 GB VM can't hold
      # nixos-anywhere's kexec installer), so there are no btrfs subvolumes
      # to roll back.
      impermanence.enable = false;

      # Internet-facing, so an allowlist: only these secrets, from its own
      # file (encrypted to admin + this host). mkForce drops everything
      # sops.nix and other modules declare; add new ones here explicitly.
      sops = {
        defaultSopsFile = lib.mkForce ../../../secrets/oracle.yaml;
        # nixos-infect places no key.txt, and sops-install-secrets fails
        # outright on a missing keyFile; decrypt with the SSH host key only.
        age.keyFile = lib.mkForce null;
        secrets = lib.mkForce {
          tailscale = { };
          keanu_password.neededForUsers = true;
          harmonia_signing_key = { };
        };
        templates = lib.mkForce { };
      };

      # Matches nixpkgs' OCI image (virtualisation/oci-common.nix): GRUB on the
      # removable EFI path without touching EFI variables, instead of the
      # serverTemplate's systemd-boot. The serial lines feed Oracle's console
      # connection.
      boot.loader.grub = {
        enable = lib.mkForce true;
        device = "nodev";
        configurationLimit = 5;
        efiSupport = true;
        efiInstallAsRemovable = true;
        splashImage = null;
        extraConfig = ''
          serial --unit=0 --speed=115200 --word=8 --parity=no --stop=1
          terminal_input --append serial
          terminal_output --append serial
        '';
      };
      boot.loader.efi = {
        canTouchEfiVariables = lib.mkForce false;
        efiSysMountPoint = "/boot/efi";
      };
      boot.loader.systemd-boot.enable = lib.mkForce false;

      networking = {
        hostName = "oracle";
        useNetworkd = true;
        # Oracle hands the VNIC its private address over DHCP.
        useDHCP = true;
        # Oracle's metadata endpoint is the instance's NTP server.
        timeServers = [ "169.254.169.254" ];
      };

      # snmpd would answer on UDP 161 from the internet (openFirewall), and its
      # config is a sops template the allowlist above drops.
      services.snmpd.enable = lib.mkForce false;

      # The only disk is a virtio-scsi block volume with no SMART data, and
      # smartd fails when it finds nothing to monitor.
      services.smartd.enable = lib.mkForce false;

      # Root is Ubuntu's ext4, and autoScrub asserts a btrfs filesystem exists.
      services.btrfs.autoScrub.enable = lib.mkForce false;

      # Nothing scrapes these (Alloy only scrapes the router), and the node
      # exporter's port would otherwise open on the public interface.
      services.prometheus.exporters = {
        node.enable = lib.mkForce false;
        smartctl.enable = lib.mkForce false;
      };

    };
}
