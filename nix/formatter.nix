{ inputs, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      # `nix fmt` formats every .nix file in the repo with the nixfmt flake
      # input. Bare nixfmt can't take the whole tree (no arguments means stdin,
      # and directories are deprecated), so nixpkgs' treefmt wrapper walks it.
      formatter = pkgs.nixfmt-tree.override {
        nixfmtPackage = inputs.nixfmt.packages.${pkgs.stdenv.hostPlatform.system}.default;
      };
    };
}
