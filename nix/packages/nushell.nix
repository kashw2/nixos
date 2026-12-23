{ self, ... }:
{
  flake.wrappers.nushell =
    {
      pkgs,
      wlib,
      lib,
      ...
    }:
    {
      imports = [ wlib.modules.default ];
      config = {
        package = pkgs.nushell;
        # Required because we only call them inline in this package's config
        # For the purposes of running a command, not for actually making them available to the PATH
        runtimePkgs = [
          pkgs.zoxide
          pkgs.starship
          pkgs.carapace
        ];
        passthru.shellPath = "/bin/nu";
        flags."--config" = pkgs.writeText "config.nu" ''
          $env.config = {
           show_banner: false,
           edit_mode: vi,
           completions: {
           case_sensitive: false # case-sensitive completions
           quick: false    # set to false to prevent auto-selecting completions
           partial: false    # set to false to prevent partial filling of the prompt
           algorithm: "prefix"    # prefix or fuzzy
           external: {
              # set to false to prevent nushell looking into $env.PATH to find more suggestions
              enable: true 
              # set to lower can improve completion performance at the cost of omitting some options
              max_results: 20
              # completer is set by the carapace init script sourced below
             }
           }
          }

          # Zoxide Configuration
          source ${
            pkgs.runCommand "zoxide-nushell-config.nu" { } ''
              ${lib.getExe pkgs.zoxide} init nushell >> "$out"
            ''
          }

          # Starship Configuration
          use ${
            pkgs.runCommand "starship-nushell-config.nu" { } ''
              ${lib.getExe pkgs.starship} init nu >> "$out"
            ''
          }

          # Carapace Configuration
          source ${
            pkgs.runCommand "carapace-nushell-config.nu" { } ''
              ${lib.getExe pkgs.carapace} _carapace nushell | sed 's|"/homeless-shelter|$"($env.HOME)|g' >> "$out"
            ''
          }

          ${lib.concatLines (
            lib.mapAttrsToList
              (var: secret: ''
                if ("/run/secrets/${secret}" | path exists) {
                  try { $env.${var} = (open /run/secrets/${secret} | str trim) }
                }
              '')
              {
                INFRACOST_API_KEY = "infracost_api_key";
                ONEUPTIME_API_KEY = "oneuptime/tablogs/master_api_key";
                TF_VAR_ONEUPTIME_RUNNER_KEY = "oneuptime/homelab/runner_key";
                TF_VAR_ONEUPTIME_PROBE_KEY = "oneuptime/homelab/probe_key";
                TF_VAR_TABLOGS_API_KEY = "oneuptime/tablogs/tablogs_api_key";
                TF_VAR_TABLABS_API_KEY = "oneuptime/tablogs/tablabs_api_key";
                TF_VAR_SNMP_V3_AUTH_KEY = "snmp/v3_auth_key";
                TF_VAR_SNMP_V3_PRIV_KEY = "snmp/v3_priv_key";
                TF_VAR_NIXOS_STATE_PASSPHRASE = "terraform_state_passphrase";
              }
          )}

          # Hands the gh login to Nix builds that fetch from GitHub Packages through NIX_NPM_TOKENS.
          let gh_token = (${lib.getExe pkgs.gh} auth token | complete)
          if $gh_token.exit_code == 0 {
            $env.NIX_NPM_TOKENS = $'{"npm.pkg.github.com":"($gh_token.stdout | str trim)"}'
            $env.NIX_CONFIG = $"impure-env = NIX_NPM_TOKENS=($env.NIX_NPM_TOKENS)"
          }

          alias ".." = cd ..
          alias "cd" = z
          alias "cls" = ${lib.getExe' pkgs.ncurses "clear"}
          alias "g" = ${lib.getExe pkgs.git}
          alias "lsa" = ${lib.getExe' pkgs.coreutils-full "ls"} --all
          # TODO: Update this to use `config.nix.packages`
          alias "nb" = ${lib.getExe pkgs.nix} build --impure
          alias "nd" = ${lib.getExe pkgs.nix} develop --impure
          alias "nr" = ${lib.getExe pkgs.nix} run --impure
          alias "nfu" = ${lib.getExe pkgs.nix} flake update
          alias "ns" = ${lib.getExe' pkgs.nix "nix-shell"} -p
          alias "nsp" = ${lib.getExe' pkgs.nix "nix-shell"} --pure
          alias "pgd" = ${lib.getExe' pkgs.postgresql "pg_dump"} -Fc -v -f psql.dump
          alias "pgr" = ${lib.getExe' pkgs.postgresql "pg_restore"} -Fc --no-owner -v
          alias "rbt" = ${lib.getExe' pkgs.systemd "reboot"}
          alias "sdn" = ${lib.getExe' pkgs.systemd "shutdown"} now
          alias "tf" = ${lib.getExe pkgs.terraform}
          alias "tfa" = ${lib.getExe pkgs.terraform} apply
          alias "tfaa" = ${lib.getExe pkgs.terraform} apply --auto-approve
          alias "tfi" = ${lib.getExe pkgs.terraform} init
          alias "tfim" = ${lib.getExe pkgs.terraform} import
          alias "tfiu" = ${lib.getExe pkgs.terraform} init --upgrade
          alias "tfp" = ${lib.getExe pkgs.terraform} plan
          alias "tml" = ${lib.getExe pkgs.tmuxp} load

          def nbpr [pr: int, pkg: string] {
            ${lib.getExe pkgs.nix} build $"github:nixos/nixpkgs?ref=pull/($pr)/head#($pkg)" --impure
          }

          def nrpr [pr: int, pkg: string] {
            ${lib.getExe pkgs.nix} run $"github:nixos/nixpkgs?ref=pull/($pr)/head#($pkg)" --impure
          }
        '';
      };
    };
}
