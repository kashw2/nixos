{ self, inputs, ... }:
{
  flake.nixosModules.security =
    { config, ... }:
    {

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

        auditd.enable = true;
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

      # journald also stores every audit record, which with the execve rule
      # above made up most of the journal. auditd keeps its own log, and only
      # the telemetry export reads audit records from the journal.
      systemd.sockets.systemd-journald-audit.enable = config.telemetry.export.enable;

    };
}
