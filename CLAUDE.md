# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

NixOS flake-based configuration managing five hosts (home, laptop, thinkpad, media, homelab) with deploy-rs deployment. Uses flake-parts and import-tree for modular organization.

## Build & Deploy Commands

```bash
# Enter dev shell (provides deploy-rs, nix, nixfmt, deadnix, statix)
nix develop

# Deploy to all hosts
deploy .

# Deploy to a specific host
deploy .#home
deploy .#laptop
deploy .#thinkpad
deploy .#media
deploy .#homelab

# Build a specific host configuration without deploying
nix build .#nixosConfigurations.home.config.system.build.toplevel
nix build .#nixosConfigurations.laptop.config.system.build.toplevel
nix build .#nixosConfigurations.thinkpad.config.system.build.toplevel
nix build .#nixosConfigurations.media.config.system.build.toplevel
nix build .#nixosConfigurations.homelab.config.system.build.toplevel

# Run a VM test (arr-stack, jellyfin, telemetry-host, telemetry-client, pentagi-isolation).
# Tests are exposed as packages, not checks, so `nix flake check` skips them.
nix build .#jellyfin -L

# Lint the way CI does
nixfmt --check $(git ls-files '*.nix')
deadnix --no-lambda-pattern-names --fail $(git ls-files '*.nix')

# Check flake outputs
nix flake show

# Update flake inputs
nix flake update
```

## Architecture

### Dendritic Pattern

This repo follows the [dendritic pattern](https://github.com/mightyiam/dendritic). Every Nix file under `nix/` (except entry points) is a top-level flake-parts module, auto-imported via `import-tree`. Each file implements a single feature across all applicable configurations (NixOS, home-manager, etc.). Files are path-independent — they can be freely renamed or reorganized without breaking functionality. Lower-level configurations (e.g., NixOS, home-manager) are stored as option values using `deferredModule` type.

### Flake Structure

- **flake-parts** organizes outputs; **import-tree** auto-imports everything under `./nix`
- **nix-wrapper-modules** (`wrapper-modules` input) defines wrapped packages with embedded config files
- Single system target: `x86_64-linux`

### Layout (`nix/`)

- **`hosts/`** — Per-machine configs (hardware, disko partitions, GPU drivers). Each host imports the same ordered set of feature modules.
- **`modules/desktop.nix`**, **`modules/laptop.nix`**, **`modules/server.nix`** — Host templates (`desktopTemplate`, `laptopTemplate`, `serverTemplate`) that compose feature modules for each host class. Desktop enables display manager, audio, etc.; laptop adds laptop-specific tweaks; server is minimal with no desktop environment.
- **`modules/`** — Reusable NixOS modules: `environment.nix` (the shared base; also imports `boot.nix`, `qemu.nix` and `storage.nix`), `security.nix`, `networking.nix`, `audio.nix`, `virtualisation.nix`, `sops.nix`, `impermanence.nix`, `jellyfin.nix`, `llm.nix` (llama-swap on ROCm; home only), and `pentagi/` (the PentAGI sandbox VM: `host*.nix` on home, `guest.nix` and `vm.nix` for `nix run .#pentagi-vm`). `attic.nix` is not imported by any host.
- **`modules/nix/`** — Nix daemon settings plus distributed builders (`homelab`, `macmini`, `buildbox`)
- **`modules/desktop-environment.nix`** — Hyprland session module wiring the desktop packages and greetd/tuigreet together
- **`modules/nixvim/`** — Neovim config split across: `default.nix` (core), `plugins.nix`, `lsp.nix`, `keymaps.nix`, `colorschemes.nix`, `highlights.nix`, `options.nix`
- **`modules/telemetry/`** — Grafana Alloy, Prometheus node/nvidia-gpu exporters, snmpd, and the OneUptime infrastructure agent. Role-based (`telemetry.role` = `"host"` or `"client"`). Shipping to OneUptime (agent, OTel hostmetrics collector, Alloy) is off unless `telemetry.export.enable = true`.
- **`modules/oneuptime/`** — OneUptime datastores, app, probe, and runner. Not enabled on any host.
- **`packages/`** — Package definitions. **Wrapper** packages: `nushell.nix`, `kitty.nix`, `tmux.nix`, `act.nix`, `fastfetch/`, `firefox-devedition.nix`, `bb/` (Go CLI and MCP server for Bitbucket pull requests; its Go tests run in `checkPhase`), and the craft apps `deckcraft.nix`, `filmcraft.nix`, `gridcraft.nix`, `photocraft.nix`, `vectorcraft.nix`. Plain derivations: `craft-mcp/` (starts a craft app on the first MCP call that needs it) and `oneuptime.nix`. The shared unfree-enabled `pkgs` comes from `perSystem._module.args.pkgs` in `flake.nix`.
- **`packages/desktop-environment/`** — hyprland, hyprlock, hypridle, hyprpaper and quickshell wrappers, the `plymouth-dotted` boot splash, and `quickshell-dev` (`nix run .#quickshell-dev` runs the shell from the working tree with live reload)
- **`packages/nixvim/`** — `nixvim.nix` (the `neovim` package) and custom plugins: `atlas-nvim.nix`, `atone-nvim.nix`, `codestats.nix`, `tree-sitter-bruno.nix`
- **`users/keanu/`** — User config, home-manager programs, system packages, SSH authorized keys, Claude Code hooks
- **`deploy-rs.nix`** — deploy-rs nodes for all five hosts (home.local, laptop.local, thinkpad.local, media.local, homelab.local)
- **`deploy.nix`** — `deploy-host`, the nixos-anywhere bootstrap that seeds sops keys (see README)
- **`installer.nix`** — Per-host installer ISOs (`installer-<host>`)
- **`devshell/`** — The `nix develop` shell

### Outside `nix/`

- **`secrets/secrets.yaml`** — SOPS-encrypted secrets, including per-host SSH host keys; recipients in `.sops.yaml`
- **`tests/`** — NixOS VM tests, exposed as packages: `arr-stack`, `jellyfin`, `telemetry-host`, `telemetry-client`, `pentagi-isolation`
- **`terraform/`** — OpenTofu config for OneUptime, with in-repo encrypted state (see `terraform/README.MD`)

### Wrapper Modules Pattern

Desktop/shell programs use `flake.wrappers.<name>` from nix-wrapper-modules to create packages with baked-in configuration files. These are defined in their respective files under `packages/` (e.g., `nushell.nix`, `kitty.nix`, `desktop-environment/hyprland.nix`, `fastfetch/`, `desktop-environment/quickshell.nix`) and exposed as `self.packages.${system}.<name>`.

### Host Differences

- **home**: AMD desktop, AMDGPU, dual NIC (ethernet + WiFi), GRUB boot — uses `desktopTemplate`
- **laptop**: Intel+NVIDIA hybrid GPU (NVIDIA prime), dual NIC — uses `desktopTemplate` + `laptopTemplate`
- **thinkpad**: AMD laptop, WiFi-only, Bluetooth enabled — uses `desktopTemplate` + `laptopTemplate`
- **media**: Server host running Jellyfin, *arr stack (Sonarr, Radarr, Prowlarr, Bazarr), Deluge/Flood, and Nginx reverse proxy (telemetry role = host) — uses `serverTemplate`
- **homelab**: Server host acting as a distributed build machine for the other hosts, telemetry client (role = client), static IP, GRUB forced over systemd-boot — uses `serverTemplate`

Desktop hosts share the same module import order and user configuration. Host-specific differences are in hardware configs, disko partition layouts, and host templates.

### Secrets Management

Uses sops-nix with age encryption.

## Conventions

- Modules use `flake.nixosModules.<name>` namespace via flake-parts
- Custom packages use `perSystem.packages.<name>`
- Home-manager is integrated at the system level (not standalone)
- Nushell is the default shell (not bash/zsh)
- All hosts deploy via deploy-rs over SSH to `<hostname>.local`

## Rules

@.claude/rules/commit-standards.md
@.claude/rules/pr-standards.md
