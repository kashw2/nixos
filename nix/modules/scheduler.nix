_: {
  flake.nixosModules.scheduler =
    { config, lib, ... }:
    {
      # lavd favours interactive tasks; sched_ext needs kernel 6.12+.
      services.scx-loader = {
        enable = lib.versionAtLeast config.boot.kernelPackages.kernel.version "6.12";
        config = {
          default_sched = "scx_lavd";
          default_mode = if config.isServer then "Server" else "Auto";
        };
      };
    };
}
