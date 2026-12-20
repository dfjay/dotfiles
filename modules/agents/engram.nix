{ aspects, ... }:

{
  flake.aspects.engram.includes = [ aspects.pi-options ];
  flake.aspects.engram.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      pi = config.programs.pi-coding-agent;
      dataDir = "${config.home.homeDirectory}/.engram";
      # No package in the pinned nixpkgs. Upstream names releases by Go platform.
      inherit (pkgs.stdenvNoCC) hostPlatform;
      inherit (hostPlatform.go) GOOS GOARCH;
      hashes = {
        aarch64-darwin = "sha256-+W4I249HyknrwDTrow5GjbgetW35j5vyGnM2a1EGleQ=";
        x86_64-linux = "sha256-jbnV2xwVdLi4MKrE/76GwCQBSu1rmj8EBqwzYaFSzfA=";
      };
      engram = pkgs.stdenvNoCC.mkDerivation (final: {
        pname = "engram";
        version = "3.7.2";
        src = pkgs.fetchurl {
          url = "https://github.com/Gentleman-Programming/engram/releases/download/v${final.version}/engram_${final.version}_${GOOS}_${GOARCH}.tar.gz";
          hash = hashes.${hostPlatform.system};
        };
        sourceRoot = ".";
        installPhase = ''
          install -Dm755 engram "$out/bin/engram"
        '';
        meta = {
          mainProgram = "engram";
          platforms = builtins.attrNames hashes;
        };
      });
    in
    {
      home.packages = [ engram ];
      home.activation.engramDataDir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${pkgs.coreutils}/bin/install -d -m 0700 ${lib.escapeShellArg dataDir}
      '';

      programs.claude-code.mcpServers.engram = lib.mkIf config.programs.claude-code.enable {
        command = lib.getExe engram;
        args = [
          "mcp"
          "--tools=agent"
        ];
        env.ENGRAM_DATA_DIR = dataDir;
      };

      # Pi uses the native tools instead of a second MCP connection.
      programs.pi-coding-agent.settings.packages = lib.mkIf pi.enable (
        lib.mkAfter [ "npm:gentle-engram@0.8.0" ]
      );

      dotfiles.pi.sandbox = lib.mkIf pi.enable {
        filesystem.allow = [ dataDir ];
        # The session-owned server listens on an ephemeral loopback port.
        # Linux has a private loopback; Seatbelt needs a localhost wildcard.
        network.open_port = lib.optionals hostPlatform.isDarwin [ 0 ];
        environment.set_vars = {
          ENGRAM_BIN = lib.getExe engram;
          ENGRAM_DATA_DIR = dataDir;
          ENGRAM_SERVER_MODE = "session-owned";
        };
      };
    };
}
