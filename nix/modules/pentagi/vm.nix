# `nix run .#pentagi-vm`: boots the PentAGI VM (guest.nix) in QEMU, plugged
# into home's pentagi0 tap device. Run it on home after deploying home with
# the pentagiHost module.
#
# The VM isn't a nixosConfigurations entry: deploy-rs.nix and installer.nix
# turn every one of those into a host.
{ self, inputs, ... }:
{
  # QEMU settings for the VM. Nothing from home is shared into it.
  flake.nixosModules.pentagiVm =
    { lib, ... }:
    {
      nixpkgs.hostPlatform = "x86_64-linux";

      # The guest uses about 1 GB running a flow; 3 GB leaves headroom for the
      # scraper's 2 GB of shared memory and a busy Kali container.
      virtualisation.memorySize = 3072;
      virtualisation.cores = 2;
      # 48 GiB holds the 24 GB Kali image, the three containers and Postgres,
      # with room for a flow. The qcow2 is sparse, so home only spends what the
      # VM writes.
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

          # The run script builds a copy of the VM's store in TMPDIR and never
          # deletes it, so give it a directory that goes when the VM stops.
          TMPDIR="$(mktemp -d "''${XDG_DATA_HOME:-$HOME/.local/share}/pentagi/run.XXXXXX")"
          trap 'rm -rf "$TMPDIR"' EXIT
          trap 'exit 1' INT TERM HUP
          export TMPDIR
          export USE_TMPDIR=1

          export NIX_DISK_IMAGE="''${XDG_DATA_HOME:-$HOME/.local/share}/pentagi/pentagi.qcow2"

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
