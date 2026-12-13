{ ... }:
{
  # Harmonia serves this host's own /nix/store as a binary cache on
  # tailscale0:5000, signing narinfos with a key from sops. Push with
  # `nix copy --substitute-on-destination --to ssh-ng://keanu@<host> <paths>`:
  # keanu is a trusted user everywhere, so there are no tokens, caches or
  # bootstrap units to create. Clients add it in nix/modules/nix.
  flake.nixosModules.binaryCache =
    { config, lib, ... }:
    {
      sops.secrets.harmonia_signing_key = { };

      services.harmonia = {
        cache = {
          enable = true;
          signKeyPaths = [ config.sops.secrets.harmonia_signing_key.path ];
        };
        gc = {
          enable = true;
          automatic = true;
          # Keep everything until the disk runs low, but never what was pushed
          # in the last week.
          ensureFree = "40G";
          keepRecent = "7d";
          deleteOlderThan = "30d";
        };
      };

      # harmonia-gc replaces nix.gc: nothing pushed here is a GC root, so
      # nix-collect-garbage would empty the cache.
      nix.gc.automatic = lib.mkForce false;

      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 5000 ];
    };
}
