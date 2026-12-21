{ self, inputs, ... }:
{
  flake.nixosModules.security =
    { config, lib, ... }:
    {

      # auditd re-reads auditd.conf on SIGHUP, but the upstream unit has no
      # ExecReload and sets RefuseManualStop=yes, so switch-to-configuration
      # skips it and a changed auditd.conf only applied after a reboot.
      # restartTriggers marks the unit changed when auditd.conf changes, and
      # reloadIfChanged turns every change into a reload instead of a skip.
      systemd.services.auditd = {
        restartTriggers = [ config.environment.etc."audit/auditd.conf".source ];
        reloadIfChanged = true;
        serviceConfig.ExecReload = "${lib.getExe' config.security.auditd.package "auditctl"} --signal reload";
      };

      services = {
        fail2ban = {
          enable = true;
          maxretry = 5;
          bantime = "1h";
          bantime-increment = {
            enable = true;
            multipliers = "1 2 4 8 16 24";
            maxtime = "24h";
            overalljails = true;
          };
        };
      };

      security = {
        sudo.wheelNeedsPassword = false;
        polkit.enable = true;
        rtkit.enable = !config.isServer;

        auditd = {
          enable = true;
          # The NixOS module writes only space_left, admin_space_left and
          # plugin_dir to auditd.conf, so auditd's built-in defaults never
          # rotate audit.log: it reached 102 GB on home by 2026-12. Rotate it
          # at 100 MB and keep 10 files (about 1 GB); each rotation deletes the
          # oldest file, so an existing oversized audit.log ages out on its own.
          settings = {
            max_log_file = 100;
            max_log_file_action = "rotate";
            num_logs = 10;
          };
        };
        audit = {
          enable = true;
          backlogLimit = 16384;
          rules = [
            "-a always,exclude -F msgtype=PATH"
            "-a always,exclude -F msgtype=CWD"
            "-a always,exclude -F msgtype=BPF"
            "-a exit,always -F arch=b64 -S execve -F auid>=1000 -F auid!=unset -k commands"
            "-a exit,always -F arch=b32 -S execve -F auid>=1000 -F auid!=unset -k commands"
          ];
        };
      };

    };
}
