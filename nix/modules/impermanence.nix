{ self, inputs, ... }:
{
  flake.nixosModules.impermanence =
    {
      pkgs,
      lib,
      config,
      utils,
      ...
    }:
    let
      cfg = config.impermanence;
      rootDeviceUnit = "${utils.escapeSystemdPath cfg.rootDevice}.device";
    in
    {
      imports = [
        inputs.impermanence.nixosModules.impermanence
      ];

      options.impermanence = {
        enable = lib.mkEnableOption ''
          btrfs subvolume rollback + /persist bind-mounts. When false,
          this module is inert: no rollback-root initrd service, no
          environment.persistence, no neededForBoot declarations. Hosts
          that import this module but leave enable=false get a regular
          stateful root.
        '';

        rootDevice = lib.mkOption {
          type = lib.types.str;
          default = "/dev/disk/by-partlabel/disk-main-root";
          description = ''
            Block device of the top-level btrfs filesystem that holds the
            `root`, `home`, and `persist` subvolumes. Mounted with
            `subvol=/` in the initrd to perform the pre-boot wipe.
          '';
        };
      };

      config = lib.mkIf cfg.enable {
        # /persist holds the sops-nix age decryption key (the persisted
        # /etc/ssh/ssh_host_ed25519_key) and the hashed user passwords that
        # sops writes during early activation — must be up in stage 1.
        fileSystems."/persist".neededForBoot = true;

        # /home is an ephemeral mount used as a target for home.persistence
        # bind mounts; impermanence requires it be marked neededForBoot.
        fileSystems."/home".neededForBoot = true;

        # Roll back `root` and `home` btrfs subvolumes before the real root
        # is mounted: rename the live subvolume into /old_roots/<name>_<ts>
        # for a 30-day inspection window, then create a fresh empty subvol
        # in its place.
        # Loosely based on https://discourse.nixos.org/t/setting-up-impermanence-with-disko-and-luks-with-btrfs-and-also-nuking-everything-on-reboot
        boot.initrd.systemd.services.rollback-root = {
          description = "Roll back root + home btrfs subvolumes to empty";
          wantedBy = [ "initrd.target" ];
          # After resume, or a resumed kernel finds its root replaced.
          after = [
            rootDeviceUnit
            "systemd-hibernate-resume.service"
          ];
          requires = [ rootDeviceUnit ];
          before = [ "sysroot.mount" ];
          unitConfig.DefaultDependencies = "no";
          serviceConfig.Type = "oneshot";
          script = ''
            set -euo pipefail

            mkdir -p /btrfs_tmp
            mount -t btrfs -o subvol=/ ${cfg.rootDevice} /btrfs_tmp

            rollback() {
              local target="$1"

              if [[ -e "/btrfs_tmp/$target" ]]; then
                mkdir -p /btrfs_tmp/old_roots
                timestamp=$(date --date="@$(stat -c %Y "/btrfs_tmp/$target")" "+%Y-%m-%d_%H:%M:%S")
                mv "/btrfs_tmp/$target" "/btrfs_tmp/old_roots/''${target}_''${timestamp}"
              fi

              # Garbage-collect saved roots older than 30 days so the disk
              # doesn't silently fill up.
              if [[ -d /btrfs_tmp/old_roots ]]; then
                find /btrfs_tmp/old_roots -maxdepth 1 -mtime +30 | while read -r old; do
                  btrfs subvolume delete --recursive "$old" || true
                done
              fi

              btrfs subvolume create "/btrfs_tmp/$target"
            }

            rollback root
            rollback home

            umount /btrfs_tmp
          '';
        };

        # System-level opt-in state. See the impermanence README for
        # semantics: each entry is bind-mounted from /persist/<path> to
        # <path> on boot.
        environment.persistence."/persist" = {
          hideMounts = true;
          directories = [
            "/var/lib/nixos" # stable UIDs/GIDs across rebuilds
            "/var/lib/systemd" # random-seed, backlight, timers
            "/var/lib/sops-nix"
            "/var/lib/colord"
          ]
          ++ lib.optionals config.hardware.bluetooth.enable [ "/var/lib/bluetooth" ]
          # Images, containers and volumes of the rootful engines.
          ++ lib.optionals config.virtualisation.docker.enable [ "/var/lib/docker" ]
          ++ lib.optionals config.virtualisation.podman.enable [ "/var/lib/containers" ]
          # Ban history, so bantime-increment escalates across reboots.
          ++ lib.optionals config.services.fail2ban.enable [ "/var/lib/fail2ban" ]
          # Pending firmware updates must survive the reboot that applies them.
          ++ lib.optionals config.services.fwupd.enable [ "/var/lib/fwupd" ]
          ++ lib.optionals config.services.upower.enable [ "/var/lib/upower" ];
          files = [
            "/etc/machine-id"
            "/etc/ssh/ssh_host_ed25519_key"
            "/etc/ssh/ssh_host_ed25519_key.pub"
            "/etc/ssh/ssh_host_rsa_key"
            "/etc/ssh/ssh_host_rsa_key.pub"
          ];
        };
      };
    };
}
