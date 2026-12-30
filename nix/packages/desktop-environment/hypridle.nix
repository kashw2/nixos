{ self, inputs, ... }:
{
  flake.wrappers.hypridle =
    {
      pkgs,
      wlib,
      lib,
      ...
    }:
    {
      imports = [ wlib.modules.default ];
      config = {
        package = inputs.hypridle.packages.${pkgs.stdenv.hostPlatform.system}.hypridle;
        flags."--config" = pkgs.writeText "hypridle.conf" ''
          general {
            # Don't stack a second hyprlock if the session is already locked.
            lock_cmd=${lib.getExe' pkgs.procps "pidof"} hyprlock || ${
              lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.hyprlock
            }
            # Lock before any suspend (lid, idle timeout, the panel's Suspend
            # button), so the machine never resumes to an unlocked session.
            before_sleep_cmd=${lib.getExe' pkgs.systemd "loginctl"} lock-session
          }

          listener {
            on-timeout=${lib.getExe' pkgs.systemd "loginctl"} lock-session
            timeout=600
          }

          listener {
            on-timeout=${lib.getExe' pkgs.systemd "systemctl"} suspend
            timeout=1000
          }
        '';
      };
    };
}
