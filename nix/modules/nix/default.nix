{ self, inputs, ... }:
{
  flake.nixosModules.nix =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    {

      imports = [
        self.nixosModules.distributedBuilds
      ];

      nixpkgs.config = {
        allowUnfree = true;
        nvidia.acceptLicense = builtins.elem "nvidia" config.services.xserver.videoDrivers;
      };

      nix = {
        package = inputs.nix.packages.${pkgs.stdenv.hostPlatform.system}.default.override (prev: {
          nix-functional-tests = prev.nix-functional-tests.overrideAttrs {
            doCheck = false;
          };
        });
        gc.automatic = true;
        gc.options = "--delete-older-than 30d";
        channel.enable = false; # All hosts use flakes
        extraOptions = ''
          warn-dirty = false
        ''
        + lib.optionalString (config.sops.templates ? "nix-access-tokens") ''
          !include ${config.sops.templates."nix-access-tokens".path}
        '';
        settings = {
          experimental-features = [
            "nix-command"
            "flakes"
          ];
          substituters = [
            "https://nix-community.cachix.org"
            "https://cache.numtide.com"
            # Harmonia on oracle (nix/modules/binary-cache.nix), over Tailscale.
            # Its priority (50) is below cache.nixos.org's, so it only serves
            # what upstream lacks; off the tailnet the lookup fails fast.
            "http://oracle.tail0b27e2.ts.net:5000"
          ];
          trusted-public-keys = [
            "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
            "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
            "oracle.tail0b27e2.ts.net-1:iRgsiyg5ODe+J2fmQrWgEzgOTKrUQUompcJqx55qqo4="
          ];
          auto-optimise-store = true;
          connect-timeout = 5;
          download-attempts = 3;
          fallback = true;
          trusted-users = [
            "keanu"
            "@wheel"
          ];
        };
      };

    };
}
