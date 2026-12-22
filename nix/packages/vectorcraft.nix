_: {
  # Control server on 7979 for `vectorcraft-cli mcp --connect`.
  flake.wrappers.vectorcraft =
    {
      pkgs,
      lib,
      wlib,
      ...
    }:
    let
      runtime = data: {
        inherit data;
        esc-fn = wlib.escapeShellArgWithEnv;
      };
      root = "$HOME/Documents/Artcraft/vectorcraft";
      tokenFile = "$HOME/.local/state/vectorcraft/control.token";
    in
    {
      imports = [ wlib.modules.default ];
      config = {
        package = pkgs.vectorcraft;
        envDefault = {
          VECTORCRAFT_CONTROL_PORT = "7979";
          VECTORCRAFT_CONTROL_TOKEN_FILE = runtime tokenFile;
          VECTORCRAFT_AUTOMATION_READ_ROOT = runtime root;
          VECTORCRAFT_AUTOMATION_WRITE_ROOT = runtime root;
        };
        # App needs the root, bridge the token (which the app reuses).
        runShell = [
          ''
            ${lib.getExe' pkgs.coreutils "mkdir"} -p "${root}"
            token_file="${tokenFile}"
            if [ ! -s "$token_file" ]; then
              ${lib.getExe' pkgs.coreutils "mkdir"} -p -m 700 "''${token_file%/*}"
              (umask 077 && ${lib.getExe' pkgs.coreutils "od"} -An -N32 -tx1 /dev/urandom | ${lib.getExe' pkgs.coreutils "tr"} -d ' \n' > "$token_file.$$" && ${lib.getExe' pkgs.coreutils "mv"} -n "$token_file.$$" "$token_file"; ${lib.getExe' pkgs.coreutils "rm"} -f "$token_file.$$")
            fi
          ''
        ];
        # Token only: VECTORCRAFT_CONTROL_PORT is the app's, not the CLI's.
        wrapperVariants.vectorcraft-cli.envDefault.VECTORCRAFT_CONTROL_TOKEN_FILE = runtime tokenFile;
      };
    };
}
