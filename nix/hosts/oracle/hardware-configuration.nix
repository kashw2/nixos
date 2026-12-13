{ self, inputs, ... }:
{

  flake.nixosModules.oracleHardwareConfiguration =
    {
      config,
      lib,
      modulesPath,
      ...
    }:
    {
      # Oracle Cloud VM.Standard.E2.1.Micro: a QEMU i440fx guest with a
      # virtio-scsi boot volume and a virtio NIC.
      imports = [
        (modulesPath + "/profiles/qemu-guest.nix")
      ];

      boot = {
        initrd = {
          availableKernelModules = [
            "ata_piix"
            "uhci_hcd"
            "virtio_pci"
            "virtio_scsi"
            "sd_mod"
            "sr_mod"
          ];
          kernelModules = [ ];
        };
        # tty1 is the VNC console, ttyS0 the serial console connection.
        kernelParams = [
          "console=tty1"
          "console=ttyS0"
        ];
        kernelModules = [ ];
      };

      # Ubuntu 24.04 cloud image partitions, kept by nixos-infect. /boot lives
      # on the root filesystem; Ubuntu's separate /boot (sda16) is unused,
      # and the 106 MB ESP only holds GRUB's EFI binary.
      fileSystems = {
        "/" = {
          device = "/dev/disk/by-uuid/5fc0d21b-ddb0-4365-a25e-bb561fc60c19";
          fsType = "ext4";
        };
        "/boot/efi" = {
          device = "/dev/disk/by-uuid/DC52-78C1";
          fsType = "vfat";
          options = [
            "fmask=0077"
            "dmask=0077"
          ];
        };
      };

      # The E2.1.Micro has 1 GB of RAM.
      swapDevices = [
        {
          device = "/var/lib/swapfile";
          size = 4 * 1024;
        }
      ];

      nixpkgs.hostPlatform = "x86_64-linux";
    };

}
