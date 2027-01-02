{ inputs, ... }:

let
  # Non-flake git inputs expose the resolved revision, but not the tag.
  engramRef = (import ../../flake.nix).inputs.engram.ref;
  dataDirFor = config: "${config.home.homeDirectory}/.engram";
  engramFor =
    pkgs:
    let
      # No package in the pinned nixpkgs. Upstream names releases by Go platform.
      inherit (pkgs.stdenvNoCC) hostPlatform;
      inherit (hostPlatform.go) GOOS GOARCH;
      hashes = {
        aarch64-darwin = "sha256-fUJ4535V/10jdqJxEHJj6x0a/xPAnIgOggnfNdqkZuI=";
        x86_64-linux = "sha256-xOJWw02m2XgRvV5yXu7GIM4MEeLgh28x33gvrzwwe+E=";
      };
    in
    pkgs.stdenvNoCC.mkDerivation (final: {
      pname = "engram";
      version = pkgs.lib.removePrefix "refs/tags/v" engramRef;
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
  flake.aspects.engram.sandbox =
    {
      homeConfig,
      lib,
      pkgs,
      ...
    }:
    let
      dataDir = dataDirFor homeConfig;
    in
    {
      integrations.session = {
        paths.write = [ dataDir ];
        # The session-owned server listens on an ephemeral loopback port.
        nono.network.open_port = lib.optionals pkgs.stdenv.hostPlatform.isDarwin [ 0 ];
        environment.set = {
          ENGRAM_BIN = lib.getExe (engramFor pkgs);
          ENGRAM_DATA_DIR = dataDir;
          ENGRAM_SERVER_MODE = "session-owned";
        };
      };
    };

  flake.aspects.engram.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      pi = config.programs.pi-coding-agent;
      piPlugin = lib.importJSON "${inputs.engram}/plugin/pi/package.json";
      engram = engramFor pkgs;
      dataDir = dataDirFor config;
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
      programs.pi-coding-agent.settings.packages = lib.mkIf (
        pi.enable && lib.elem "session" (config.dotfiles.pi.integrations.engram or [ ])
      ) (lib.mkAfter [ "npm:gentle-engram@${piPlugin.version}" ]);
    };
}
