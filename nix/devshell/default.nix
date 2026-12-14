{ self, inputs, ... }:
{
  perSystem =
    { pkgs, lib, ... }:
    {
      devShells.default = pkgs.mkShell {
        packages = [
          inputs.deploy-rs.packages.${pkgs.stdenv.hostPlatform.system}.default
          pkgs.nix
          # The same nixfmt `nix fmt` runs, so CI's format check agrees with it.
          inputs.nixfmt.packages.${pkgs.stdenv.hostPlatform.system}.default
          pkgs.deadnix
          pkgs.statix
          # Secrets management (see README.MD).
          pkgs.sops
          pkgs.age
          pkgs.ssh-to-age
        ];
      };
    };
}
