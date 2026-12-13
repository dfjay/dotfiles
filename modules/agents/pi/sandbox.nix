{
  flake.aspects.pi.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      pi = config.programs.pi-coding-agent;
      sandboxAgent = import ../../../lib/agent-sandbox.nix { inherit config lib pkgs; };
    in
    {
      imports = [ ../../../lib/pi-options.nix ];

      programs.pi-coding-agent.package = sandboxAgent {
        name = "pi";
        inherit (config.dotfiles.pi) environment;
        writablePaths = [ pi.configDir ] ++ config.dotfiles.pi.writablePaths;
        # Gradle uses local UDP sockets to coordinate file locks.
        allowLocalBinding = true;
        allowMachLookup = [
          # Ctrl+V image paste via NSPasteboard.
          "com.apple.pasteboard.1"
          # codesign needs certificate trust evaluation.
          "com.apple.trustd"
          "com.apple.trustd.agent"
        ];
        launch = ''
          export PI_CLIPBOARD_OSC52=1
          exec ${lib.getExe pkgs.pi-coding-agent} "$@"
        '';
      };
    };
}
