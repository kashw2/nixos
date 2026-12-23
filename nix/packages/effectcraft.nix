_: {
  # Control server on 7474 for `effectcraft-cli mcp --bridge`. A launch with a
  # control port skips crash recovery and the Home screen.
  flake.wrappers.effectcraft =
    {
      pkgs,
      wlib,
      ...
    }:
    {
      imports = [ wlib.modules.default ];
      config = {
        package = pkgs.effectcraft;
        envDefault.EFFECTCRAFT_CONTROL_PORT = "7474";
      };
    };
}
