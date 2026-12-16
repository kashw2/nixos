{ self, inputs, ... }:
{
  flake.nixosModules.thinkpadDiskoConfiguration =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    {
      imports = [
        inputs.disko.nixosModules.disko
      ];

      disko.devices = {
        disk = {
          main = {
            type = "disk";
            device = "/dev/disk/by-id/ata-SanDisk_SD8SN8U-128G-1006_174671803618";
            content = {
              type = "gpt";
              partitions = {
                boot = {
                  size = "1M";
                  type = "EF02"; # for grub MBR
                  priority = 1; # Needs to be first partition
                };
                esp = {
                  size = "1G";
                  type = "EF00";
                  content = {
                    type = "filesystem";
                    format = "vfat";
                    mountpoint = "/boot";
                  };
                };
                swap = {
                  size = "6G";
                  content = {
                    type = "swap";
                    resumeDevice = true;
                  };
                };
                root = {
                  size = "100%";
                  content = {
                    type = "btrfs";
                    subvolumes = {
                      # Mounted at /. When impermanence.enable = true this
                      # subvolume is wiped on every boot by the
                      # rollback-root initrd service — the live subvolume
                      # is renamed into /old_roots/ and a fresh empty one
                      # is created in its place (see impermanence.nix).
                      "root" = {
                        mountpoint = "/";
                        # The first mount sets compression for the whole filesystem.
                        mountOptions = [ "compress=zstd" ];
                      };
                      # Mounted at /home. Also wiped on every boot when
                      # impermanence is enabled; opt-in state is restored
                      # via home-manager impermanence.
                      "home" = {
                        mountpoint = "/home";
                        mountOptions = [ "compress=zstd" ];
                      };
                      "nix" = {
                        mountpoint = "/nix";
                        mountOptions = [
                          "compress=zstd"
                          "noatime"
                        ];
                      };
                    }
                    // lib.optionalAttrs config.impermanence.enable {
                      # Explicit opt-in state lives here and is
                      # bind-mounted back into / by the impermanence
                      # module.
                      "persist" = {
                        mountpoint = "/persist";
                        mountOptions = [
                          "compress=zstd"
                          "noatime"
                        ];
                      };
                      # Keep the journal across reboots. Separate
                      # subvolume so it doesn't flow through the
                      # impermanence bind.
                      "log" = {
                        mountpoint = "/var/log";
                        mountOptions = [
                          "compress=zstd"
                          "noatime"
                        ];
                      };
                    };
                  };
                };
              };
            };
          };
        };
      };

    };
}
