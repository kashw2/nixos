# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

NixOS flake-based configuration managing six hosts (home, laptop, thinkpad, media, homelab, oracle) with deploy-rs deployment. Uses flake-parts and import-tree for modular organization.

## Build & Deploy Commands

```bash
# Enter dev shell (provides deploy-rs, nix)
nix develop

# Deploy to all hosts
deploy .

# Deploy to a specific host
deploy .#home
deploy .#laptop
deploy .#thinkpad
deploy .#media
deploy .#homelab
deploy .#oracle

# Build a specific host configuration without deploying
nix build .#nixosConfigurations.home.config.system.build.toplevel
nix build .#nixosConfigurations.laptop.config.system.build.toplevel
nix build .#nixosConfigurations.thinkpad.config.system.build.toplevel
nix build .#nixosConfigurations.media.config.system.build.toplevel
nix build .#nixosConfigurations.homelab.config.system.build.toplevel
nix build .#nixosConfigurations.oracle.config.system.build.toplevel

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
- **`modules/`** — Reusable NixOS modules: `environment.nix`, `nix/`, `security.nix`, `networking.nix`, `audio.nix`, `virtualisation.nix`, `sops.nix`, `impermanence.nix`, `attic.nix`, `binary-cache.nix` (Harmonia on oracle), `jellyfin.nix`
- **`modules/desktop-environment/`** — Hyprland session module wiring the desktop packages and SDDM together
- **`modules/nixvim/`** — Neovim config split across: `default.nix` (core), `plugins.nix`, `lsp.nix`, `keymaps.nix`, `colorschemes.nix`, `highlights.nix`, `options.nix`
- **`modules/telemetry/`** — Grafana Alloy, Prometheus node/nvidia-gpu exporters, and the OneUptime infrastructure agent. Role-based (`features.telemetry.role` = `"host"` or `"client"`). Shipping to OneUptime (agent, OTel hostmetrics collector, Alloy) is off unless `telemetry.export.enable = true`.
- **`modules/oneuptime/`** — OneUptime datastores, app, probe, and runner. Not enabled on any host.
- **`packages/`** — Package definitions: **wrapper** packages (`nushell.nix`, `kitty.nix`, `tmux.nix`, `act.nix`, `fastfetch/`) and plain derivations (`floci-cli.nix`). `wrappers.nix` holds the shared wrapper `pkgs` instance.
- **`packages/desktop-environment/`** — hyprland, hyprlock, hypridle, hyprpaper and quickshell wrappers, plus the custom SDDM Sugar Candy theme
- **`packages/nixvim/`** — `package.nix` (the `neovim` package) and custom plugins: `atone-nvim.nix`, `codestats.nix`, `tree-sitter-bruno.nix`
- **`users/keanu/`** — User config, home-manager programs, system packages, SSH authorized keys
- **`deploy-rs.nix`** — deploy-rs nodes for every host in `nixosConfigurations`, reached over Tailscale at `<name>.tail0b27e2.ts.net`
- **`secrets/`** — SSH host keys per machine; SOPS-encrypted secrets in `secrets/secrets.yaml` (at repo root), plus `secrets/oracle.yaml` for the isolated oracle host

### Wrapper Modules Pattern

Desktop/shell programs use `flake.wrappers.<name>` from nix-wrapper-modules to create packages with baked-in configuration files. These are defined in their respective files under `packages/` (e.g., `nushell.nix`, `kitty.nix`, `desktop-environment/hyprland.nix`, `fastfetch/`, `desktop-environment/quickshell.nix`) and exposed as `self.packages.${system}.<name>`.

### Host Differences

- **home**: AMD desktop, AMDGPU, dual NIC (ethernet + WiFi), GRUB boot — uses `desktopTemplate`
- **laptop**: Intel+NVIDIA hybrid GPU (NVIDIA prime), dual NIC — uses `desktopTemplate` + `laptopTemplate`
- **thinkpad**: AMD laptop, WiFi-only, Bluetooth enabled — uses `desktopTemplate` + `laptopTemplate`
- **media**: Server host running Jellyfin, *arr stack (Sonarr, Radarr, Prowlarr, Bazarr), Deluge/Flood, and Nginx reverse proxy (telemetry role = host) — uses `serverTemplate`
- **homelab**: Server host acting as a distributed build machine for the other hosts, telemetry client (role = client), static IP, GRUB forced over systemd-boot — uses `serverTemplate`
- **oracle**: Oracle Cloud Always Free VM.Standard.E2.1.Micro (x86_64, 1 GB RAM, 4 GB swapfile), internet-facing, GRUB on the removable EFI path like nixpkgs' OCI image (ESP at `/boot/efi`), DHCP, sops allowlist from `secrets/oracle.yaml` (keyed to the VM's SSH host key) — uses `serverTemplate`. Installed with nixos-infect over Ubuntu 24.04 (the 1 GB RAM can't hold nixos-anywhere's kexec installer), so it keeps Ubuntu's ext4 partitions, has no disko config and impermanence is off. Never build on it; deploy from another host. Runs the Harmonia binary cache (`binaryCache`, `nix/modules/binary-cache.nix`) on `tailscale0:5000`; every host lists it as a substituter, and CI pushes host and package builds to it with `.github/actions/push-cache` (`nix copy --no-check-sigs --substitute-on-destination --to ssh-ng://keanu@oracle...`).

Desktop hosts share the same module import order and user configuration. Host-specific differences are in hardware configs, disko partition layouts, and host templates.

### Secrets Management

Uses sops-nix with age encryption.

Hosts read `secrets/secrets.yaml`. The internet-facing oracle host instead forces (`lib.mkForce`) its own `sops.defaultSopsFile = secrets/oracle.yaml` (encrypted only to admin + oracle), `sops.secrets` (just `tailscale`, `keanu_password` and `harmonia_signing_key`) and empty `sops.templates` in its configuration.nix — an allowlist, so new secrets must be added there explicitly. Modules that use a template (nix access tokens, nixvim codestats, git email include) check that it exists.

## Conventions

- Modules use `flake.nixosModules.<name>` namespace via flake-parts
- Custom packages use `perSystem.packages.<name>`
- Home-manager is integrated at the system level (not standalone)
- Nushell is the default shell (not bash/zsh)
- CI builds every host (on PRs and on pushes to main) and pushes the results to oracle's Harmonia cache (`.github/actions/push-cache`); CD on main then deploys with deploy-rs over Tailscale (`<hostname>.tail0b27e2.ts.net`), and hosts substitute from that cache (deploy-rs copies with `--substitute-on-destination` by default)

## Rules

@.claude/rules/commit-standards.md
@.claude/rules/pr-standards.md
