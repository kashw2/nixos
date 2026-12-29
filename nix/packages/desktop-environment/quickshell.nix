{ inputs, ... }:
let
  # External commands the shell's QML and scripts call.
  runtimePkgs =
    pkgs: isLaptop:
    [
      pkgs.networkmanager
      pkgs.jq
      pkgs.playerctl
      pkgs.fd
      pkgs.wl-clipboard
      pkgs.systemd
    ]
    ++ pkgs.lib.optionals isLaptop [
      pkgs.brightnessctl
    ];
in
{
  flake.wrappers.quickshell =
    {
      pkgs,
      wlib,
      lib,
      config,
      ...
    }:
    {
      imports = [ wlib.modules.default ];
      options = {
        isDesktop = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        isLaptop = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
      };
      config = {
        package = inputs.quickshell.packages.${pkgs.stdenv.hostPlatform.system}.default;
        runtimePkgs = runtimePkgs pkgs config.isLaptop;
        flags."-p" = ./quickshell;
        env.QS_WALLPAPER = "${./Background.jpg}";
      };
    };

  # `nix run .#quickshell-dev` from inside the repo runs the shell straight
  # from the working tree, so Quickshell reloads it on every save instead of
  # needing a rebuild per tweak. It stops the deployed shell first and
  # restarts it on exit.
  perSystem =
    { pkgs, ... }:
    {
      packages.quickshell-dev = pkgs.writeShellApplication {
        name = "quickshell-dev";
        runtimeInputs = [
          inputs.quickshell.packages.${pkgs.stdenv.hostPlatform.system}.default
          pkgs.coreutils
          pkgs.git
          pkgs.util-linux
        ]
        ++ runtimePkgs pkgs true;
        runtimeEnv.QS_WALLPAPER = "${./Background.jpg}";
        text = ''
          cfg="$(git rev-parse --show-toplevel 2>/dev/null || true)/nix/packages/desktop-environment/quickshell"
          if [ ! -f "$cfg/shell.qml" ]; then
            echo "quickshell-dev: run this from inside the nixos repo" >&2
            exit 1
          fi

          # If .qmlls.ini exists, Quickshell links it to a generated config with
          # the import paths qmlls (nvim's QML LSP) needs. Gitignored. A
          # dangling link still counts, and touch would fail on it.
          ini="$cfg/.qmlls.ini"
          [ -e "$ini" ] || [ -L "$ini" ] || touch "$ini"

          # Stop running shells. argv[0] of the deployed one (config in the
          # Nix store) is its wrapper, which adds its own flags, so it's all
          # that's needed to restart it.
          deployed=""
          stopped=""
          while read -r pid path; do
            case "$path" in
              /nix/store/*) [ -n "$deployed" ] || deployed="$(tr '\0' '\n' < "/proc/$pid/cmdline" | head -n1)" ;;
            esac
            quickshell kill --pid "$pid" >/dev/null
            stopped="$stopped $pid"
          done < <(quickshell list --all --json 2>/dev/null | jq -r '.[] | "\(.pid) \(.config_path)"' || true)

          # The old shell owns org.freedesktop.Notifications until it exits, so
          # wait for it (up to 5s) or the dev shell can't register the name.
          for _ in $(seq 50); do
            alive=""
            for pid in $stopped; do
              if kill -0 "$pid" 2>/dev/null; then alive=1; fi
            done
            [ -n "$alive" ] || break
            sleep 0.1
          done

          restore() {
            # The deployed shell shares the shell id, and on start deletes the
            # generated config the link points at, so keep a copy for qmlls.
            if [ -L "$ini" ] && [ -e "$ini" ]; then
              cp --remove-destination "$(readlink -f "$ini")" "$ini" || true
            fi
            if [ -n "$deployed" ]; then
              setsid -f "$deployed" >/dev/null 2>&1
              echo "quickshell-dev: restarted the deployed shell"
            fi
          }
          trap restore EXIT

          echo "quickshell-dev: running $cfg (reloads on save, Ctrl-C to stop)"
          quickshell -p "$cfg"
        '';
      };
    };
}
