{ self, inputs, ... }:
{

  flake.nixosModules.homeHardwareConfiguration =
    {
      config,
      lib,
      pkgs,
      modulesPath,
      ...
    }:
    {
      imports = [
        (modulesPath + "/installer/scan/not-detected.nix")
      ];

      boot = {
        initrd = {
          availableKernelModules = [
            "nvme"
            "ahci"
            "xhci_pci"
            "usb_storage"
            "usbhid"
            "sd_mod"
          ];
          kernelModules = [ "amdgpu" ];
        };
        kernelModules = [ "kvm-amd" ];
      };

      hardware.cpu.amd.updateMicrocode = config.hardware.enableRedistributableFirmware;

      # XanMod boots amd-pstate-epp on the performance governor, which pins EPP to
      # performance (~35W package at idle). powersave with balance_performance
      # idles at ~24W. The governor must change first: EPP is read-only under
      # performance.
      services.udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="cpu", KERNEL=="cpu[0-9]*", ATTR{cpufreq/scaling_governor}="powersave", ATTR{cpufreq/energy_performance_preference}="balance_performance"
      '';

      # Windows install on the NVMe. Kept out of disko so a reinstall never
      # touches it. Automounted on first access; nofail keeps boot working if
      # Fast Startup has left the volume dirty.
      fileSystems."/mnt/windows" = {
        device = "/dev/disk/by-uuid/42D2D081D2D07A9D";
        fsType = "ntfs3";
        options = [
          "nofail"
          "x-systemd.automount"
          "uid=1000"
          "umask=022"
          "windows_names"
          "noatime"
        ];
      };

      # ath12k can fail to resume from deep sleep ("failed to resume core: -110"),
      # leaving wlp9s0 dead until reboot. Unload it before suspend and load it
      # fresh on resume.
      powerManagement = {
        powerDownCommands = "${lib.getExe' pkgs.kmod "modprobe"} -r ath12k_wifi7 ath12k";
        resumeCommands = "${lib.getExe' pkgs.kmod "modprobe"} ath12k_wifi7";
      };

      # Every resume (and every reload above) reallocates ath12k's 1 MiB tx_status
      # ring with kmalloc, which needs physically contiguous memory and fails with
      # "failed to init DP: -12" after a day or so of uptime. The ring is only
      # memcpy'd into by the CPU, so kvmalloc is safe. Drop this once upstream
      # fixes https://bugzilla.kernel.org/show_bug.cgi?id=222384.
      boot.kernelPatches = [
        {
          name = "ath12k-tx-status-kvmalloc";
          patch = ./ath12k-tx-status-kvmalloc.patch;
        }
      ];

      nixpkgs.hostPlatform = "x86_64-linux";
    };

}
