{ self, inputs, ... }:
{
  flake.nixosModules.mediaDiskoConfiguration =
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

      disko.devices.disk = {
        main = {
          device = "/dev/disk/by-id/mmc-TWSC_0x1f61e315";
          type = "disk";
          content = {
            type = "gpt";
            partitions = {
              boot = {
                type = "EF02";
                size = "1M";
                priority = 1;
              };
              esp = {
                type = "EF00";
                size = "500M";
                content = {
                  type = "filesystem";
                  format = "vfat";
                  mountOptions = [ "umask=0077" ];
                  mountpoint = "/boot";
                };
              };
              root = {
                size = "100%";
                content = {
                  type = "btrfs";
                  subvolumes = {
                    # Mounted at /. When impermanence.enable = true this
                    # subvolume is wiped on every boot by the
                    # rollback-root initrd service — the live subvolume is
                    # renamed into /old_roots/ and a fresh empty one is
                    # created in its place (see impermanence.nix).
                    "root" = {
                      mountpoint = "/";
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
                    # Explicit opt-in state lives here and is bind-mounted
                    # back into / by the impermanence module.
                    "persist" = {
                      mountpoint = "/persist";
                      mountOptions = [
                        "compress=zstd"
                        "noatime"
                      ];
                    };
                    # Keep the journal across reboots. Separate subvolume
                    # so it doesn't flow through the impermanence bind.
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

      # Mounted by hand rather than through disko.devices: the installer ISO
      # and deploy-host run diskoScript, which formats every disk disko knows
      # about, and this one holds the library. Its layout lives in
      # diskoConfigurations.media-torrents below.
      fileSystems."/mnt/torrents" = {
        device = "/dev/disk/by-partlabel/disk-torrents-root";
        fsType = "btrfs";
        options = [
          "compress=zstd"
          "subvol=torrents"
        ];
      };
    };

  # Formats only the torrents disk, erasing it. Run it by hand for a new disk:
  #   nix run github:nix-community/disko -- --mode destroy,format,mount --flake .#media-torrents
  flake.diskoConfigurations.media-torrents.disko.devices.disk.torrents = {
    device = "/dev/disk/by-id/nvme-KLEVV_CRAS_C910_M.2_NVMe_SSD_4TB_2025041805001281";
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        root = {
          size = "100%";
          content = {
            type = "btrfs";
            subvolumes = {
              "torrents" = {
                mountpoint = "/mnt/torrents";
                mountOptions = [
                  "compress=zstd"
                ];
              };
            };
          };
        };
      };
    };
  };
}
