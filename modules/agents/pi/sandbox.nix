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
        # Ctrl+V image paste: NSPasteboard is unreachable without this Mach service.
        allowMachLookup = [ "com.apple.pasteboard.1" ];
        launch = ''
          export PI_CLIPBOARD_OSC52=1
          exec ${lib.getExe pkgs.pi-coding-agent} "$@"
        '';
      };
    };
}
