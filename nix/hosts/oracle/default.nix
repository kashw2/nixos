{ inputs, self, ... }:
{
  flake.nixosConfigurations.oracle = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      self.nixosModules.oracle
    ];
  };
}
