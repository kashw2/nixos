# Home's side of the PentAGI VM (vm.nix). The VM plugs into the pentagi0 tap
# device: home is 10.77.0.1, the VM is 10.77.0.2.
{ self, ... }:
{
  flake.nixosModules.pentagiHost =
    { lib, ... }:
    {
      imports = [
        self.nixosModules.pentagiTap
        self.nixosModules.pentagiFirewall
        self.nixosModules.pentagiPublicIp
        self.nixosModules.pentagiProxy
      ];

      options.pentagi.host = {
        interface = lib.mkOption {
          type = lib.types.str;
          default = "pentagi0";
          description = "Interface the VM's traffic arrives on.";
        };

        createTap = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to create the interface as a tap device. The VM test turns this off.";
        };

        tapOwner = lib.mkOption {
          type = lib.types.str;
          default = "keanu";
          description = "User who may attach QEMU to the tap device without root.";
        };

        uplinks = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          example = [
            "enp10s0"
            "wlp9s0"
          ];
          description = "Physical interfaces the VM's traffic may leave through. Anything else is dropped.";
        };
      };
    };
}
