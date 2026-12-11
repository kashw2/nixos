{ self, inputs, ... }:
{
  flake.deploy = {
    sshUser = "keanu";
    user = "root";
    # media's activation (rtorrent's 90s stop timeout plus OneUptime's database
    # migrations) runs past deploy-rs's 240s default and gets rolled back.
    activationTimeout = 600;
    nodes = builtins.mapAttrs (name: configuration: {
      hostname = "${name}.tail0b27e2.ts.net";
      profiles.system.path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos configuration;
    }) self.nixosConfigurations;
  };

  perSystem =
    { system, ... }:
    {
      packages.deploy-rs = inputs.deploy-rs.packages.${system}.default;
    };
}
