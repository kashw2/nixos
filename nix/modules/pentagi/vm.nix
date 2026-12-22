# `nix run .#pentagi-vm`: boots the VM (guest.nix) in QEMU on home's pentagi0
# tap. Run on home after deploying pentagiHost. Not a nixosConfigurations
# entry, which deploy-rs.nix and installer.nix would turn into a host.
{ self, inputs, ... }:
{
  # QEMU settings for the VM. Nothing from home is shared into it.
  flake.nixosModules.pentagiVm =
    { lib, ... }:
    {
      nixpkgs.hostPlatform = "x86_64-linux";

      # 4 cores / 4 GiB: 2 cores oversubscribe (~5 load) during scans and the
      # Kali container; the host has ample headroom.
      virtualisation.memorySize = 4096;
      virtualisation.cores = 4;
      # 48 GiB: the 24 GB Kali image, three containers, Postgres and a flow.
      # Sparse qcow2, so home only spends what the VM writes.
      virtualisation.diskSize = 49152;
      virtualisation.graphics = false;

      # The VM gets its own copy of its store, not home's /nix/store.
      virtualisation.useNixStoreImage = true;
      virtualisation.sharedDirectories = lib.mkForce { };

      # The tap device only, never QEMU's user networking, which reaches home.
      virtualisation.qemu.networkingOptions = lib.mkForce [
        "-netdev tap,id=net0,ifname=pentagi0,script=no,downscript=no"
        "-device virtio-net-pci,netdev=net0"
      ];
    };

  perSystem =
    { pkgs, ... }:
    {
      packages.pentagi-vm = pkgs.writeShellApplication {
        name = "pentagi-vm";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.iproute2
          pkgs.util-linux
        ];
        text = ''
          if ! ip link show pentagi0 >/dev/null 2>&1; then
            echo "pentagi-vm: pentagi0 does not exist; deploy home with the pentagiHost module first" >&2
            exit 1
          fi

          # The VM's disk lives here between runs.
          mkdir -p "''${XDG_DATA_HOME:-$HOME/.local/share}/pentagi"

          # QEMU inherits fd 9, so the lock lasts as long as the VM.
          exec 9>"''${XDG_DATA_HOME:-$HOME/.local/share}/pentagi/lock"
          if ! flock -n 9; then
            echo "pentagi-vm: already running (lock held on ''${XDG_DATA_HOME:-$HOME/.local/share}/pentagi/lock)" >&2
            exit 1
          fi

          # The run script leaves a store copy in TMPDIR; give it one that goes
          # when the VM stops.
          TMPDIR="$(mktemp -d "''${XDG_DATA_HOME:-$HOME/.local/share}/pentagi/run.XXXXXX")"
          trap 'rm -rf "$TMPDIR"' EXIT
          trap 'exit 1' INT TERM HUP
          export TMPDIR
          export USE_TMPDIR=1

          export NIX_DISK_IMAGE="''${XDG_DATA_HOME:-$HOME/.local/share}/pentagi/pentagi.qcow2"

          # Pass the DeepSeek key to the VM over fw_cfg when home has rendered
          # it (sops; owned by keanu); the guest reads it as the pentagi
          # container's env-file. Absent → the VM still boots, deepseek off.
          deepseek_env="/run/secrets/rendered/pentagi-deepseek.env"
          if [ -r "$deepseek_env" ]; then
            export QEMU_OPTS="''${QEMU_OPTS:-} -fw_cfg name=opt/deepseek-env,file=$deepseek_env"
          else
            echo "pentagi-vm: no DeepSeek key at $deepseek_env; deploy home to enable deepseek" >&2
          fi

          ${
            (inputs.nixpkgs.lib.nixosSystem {
              modules = [
                "${inputs.nixpkgs}/nixos/modules/virtualisation/qemu-vm.nix"
                self.nixosModules.pentagiGuest
                self.nixosModules.pentagiVm
              ];
            }).config.system.build.vm
          }/bin/run-pentagi-vm "$@"
        '';
      };
    };
}
