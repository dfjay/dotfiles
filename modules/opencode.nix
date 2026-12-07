{
  homeModule =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      sandboxAgent = import ../lib/agent-sandbox.nix { inherit config lib pkgs; };
      sandboxDir = "${config.xdg.stateHome}/srt-opencode";
      managedConfig = lib.filterAttrs (
        path: file: lib.hasPrefix "opencode/" path && !lib.hasPrefix "opencode/service" path && file.enable
      ) config.xdg.configFile;
      # OPENCODE_CONFIG_DIR replaces the global config directory. Building it in the store keeps
      # the config read-only and lets the sandbox set service.json without touching the real one.
      configDir = pkgs.linkFarm "opencode-sandbox-config" (
        lib.mapAttrsToList (path: file: {
          name = lib.removePrefix "opencode/" path;
          path = file.source;
        }) managedConfig
        ++ [
          {
            # Without a private server the CLI would use the shared one, which runs tools outside the sandbox.
            name = "service.json";
            path = (pkgs.formats.json { }).generate "opencode-service.json" { disabled = true; };
          }
        ]
      );
    in
    {
      programs.opencode = {
        enable = true;
        enableMcpIntegration = true;
        settings = {
          experimental.todo = true;
          formatter = true;
        };
        package = sandboxAgent {
          name = "opencode";
          writablePaths = [ sandboxDir ];
          # The TUI and its private server communicate over loopback.
          allowLocalBinding = true;
          prepare = ''
            (
              umask 077
              ${lib.getExe' pkgs.coreutils "mkdir"} -p -- ${lib.escapeShellArg sandboxDir}/{data,state}
            )
          '';
          launch = ''
            export OPENCODE_CONFIG_DIR=${configDir}
            export XDG_DATA_HOME=${lib.escapeShellArg "${sandboxDir}/data"}
            export XDG_STATE_HOME=${lib.escapeShellArg "${sandboxDir}/state"}
            exec ${lib.getExe pkgs.opencode} "$@"
          '';
        };
      };
    };
}
