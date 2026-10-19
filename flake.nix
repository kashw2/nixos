{
  description = "Keanu Ashwell's Flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs";
    nix.url = "github:nixos/nix";
    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    deploy-rs.url = "github:serokell/deploy-rs";
    wrapper-modules.url = "github:birdeehub/nix-wrapper-modules";
    hyprland = {
      url = "github:hyprwm/Hyprland";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # hyprpaper and hypridle build against Hyprland's copies of the shared
    # hyprwm libraries rather than compiling a second set of their own.
    hyprpaper = {
      url = "github:hyprwm/hyprpaper";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        aquamarine.follows = "hyprland/aquamarine";
        hyprgraphics.follows = "hyprland/hyprgraphics";
        hyprlang.follows = "hyprland/hyprlang";
        hyprtoolkit.follows = "hyprland/hyprtoolkit";
        hyprutils.follows = "hyprland/hyprutils";
        hyprwayland-scanner.follows = "hyprland/hyprwayland-scanner";
        hyprwire.follows = "hyprland/hyprwire";
        systems.follows = "hyprland/systems";
      };
    };
    hypridle = {
      url = "github:hyprwm/hypridle";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        hyprland-protocols.follows = "hyprland/hyprland-protocols";
        hyprlang.follows = "hyprland/hyprlang";
        hyprutils.follows = "hyprland/hyprutils";
        hyprwayland-scanner.follows = "hyprland/hyprwayland-scanner";
        systems.follows = "hyprland/systems";
      };
    };
    nixvim.url = "github:nix-community/nixvim";
    neovim-nightly-overlay = {
      url = "github:nix-community/neovim-nightly-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager.url = "github:nix-community/home-manager";
    mcp-servers-nix.url = "github:natsukium/mcp-servers-nix";
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    attic.url = "github:zhaofengli/attic";
    nixcord.url = "github:4evy/nixcord";
    impermanence.url = "github:nix-community/impermanence";
    quickshell = {
      url = "github:quickshell-mirror/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixfmt.url = "github:nixos/nixfmt";
    nixd.url = "github:nix-community/nixd";
    llm-agents.url = "github:numtide/llm-agents.nix";
    nautilus-my-computer.url = "github:yannmasoch/nautilus-my-computer?dir=packaging/nix";
    witr.url = "github:pranshuparmar/witr";
    netwatch = {
      url = "github:matthart1983/netwatch";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    loaf-fm = {
      url = "github:m-uvex/loaf-fm";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    superpowers = {
      url = "github:obra/superpowers";
      flake = false;
    };
    anthropic-skills = {
      url = "github:anthropics/skills";
      flake = false;
    };
    i-have-adhd = {
      url = "github:ayghri/i-have-adhd";
      flake = false;
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake
      {
        inherit inputs;
      }
      {
        systems = [ "x86_64-linux" ];
        imports = [
          (inputs.import-tree [
            ./nix
            ./tests
          ])
          inputs.wrapper-modules.flakeModules.default
        ];
        perSystem =
          { system, ... }:
          {
            # Every perSystem consumer (wrappers, packages, devShells) gets unfree.
            _module.args.pkgs = import inputs.nixpkgs {
              inherit system;
              config.allowUnfree = true;
            };
          };
      };
}
