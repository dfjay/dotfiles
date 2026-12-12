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
      mcp = config.programs.mcp;
      json = pkgs.formats.json { };
      bundledExtensions = "${pkgs.pi-coding-agent}/lib/node_modules/pi-monorepo/examples/extensions";
      sandboxAgent = import ../../../lib/agent-sandbox.nix { inherit config lib pkgs; };
    in
    {
      imports = [ ../../../lib/pi-options.nix ];

      programs.pi-coding-agent = {
        enable = true;
        package = sandboxAgent {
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
        mutableSettings = true;
        settings = {
          extensions = [
            "${bundledExtensions}/questionnaire.ts"
            "${bundledExtensions}/handoff.ts"
            "${bundledExtensions}/subagent"
            ./footer.ts
            ./gpt-prompt.ts
            ./post-edit-format.ts
          ];
          prompts = [ ./prompts ];
          defaultThinkingLevel = "high";
          tuiMode = "regular";
          # pi-fast reads this setting before reporting installs and updates.
          enableInstallTelemetry = false;
          terminal.showTerminalProgress = true;
          # Show when OpenAI drops reasoning items (after compaction, handoff or a model switch)
          # and when a response re-bills the prompt cache. Both degrade GPT-6.2 quietly.
          notices = {
            reasoningDrops = true;
            cacheMisses = true;
          };
          packages = [
            "npm:pi-fast@0.4.3"
            "npm:pi-web-access@0.48.0"
          ];
        };
      };

      # HM merges mutable settings by package name but never removes dropped pins.
      # Keep the managed list in the generation, not in the user's settings.
      home.extraBuilderCommands = lib.mkIf (pi.enable && pi.mutableSettings) ''
        ln -s ${json.generate "pi-packages.json" pi.settings.packages} "$out/pi-packages.json"
      '';

      home.activation.prunePiPackages = lib.mkIf (pi.enable && pi.mutableSettings) (
        lib.hm.dag.entryAfter [ "piCodingAgentMutableSettings" ] ''
          if [[ -v oldGenPath && -f "$oldGenPath/pi-packages.json" && ! "$oldGenPath/pi-packages.json" -ef "$newGenPath/pi-packages.json" ]]; then
            (
              cd "$oldGenPath"
              ${lib.hm.generators.mkImpureConfigMerger {
                inherit pkgs;
                format = "json";
                empty = "{}";
                mode = "600";
                path = "${pi.configDir}/settings.json";
                staticSettings = "pi-packages.json";
                # Remove exact old entries only, preserving manual installs and version changes.
                jqOperation = "$dynamic | .packages -= ($static - ${builtins.toJSON pi.settings.packages})";
              }}
            )
          fi
        ''
      );

      home.file = lib.mkIf pi.enable {
        "${pi.configDir}/agents" = {
          recursive = true;
          source = pkgs.runCommandLocal "pi-subagent-profiles" { } ''
            mkdir -p "$out"
            for profile in ${bundledExtensions}/subagent/agents/*.md; do
              # Omitting the model lets each subagent inherit the session's model and thinking level.
              sed '1,/^---$/ { /^model:/d; }' "$profile" > "$out/''${profile##*/}"
            done
          '';
        };
        "${pi.configDir}/web-search.json".source = json.generate "pi-web-search.json" {
          provider = "exa";
          ssrf.trustEnvProxy = true;
        };
        # Pi expects string values in env. Let Home Manager wrap commands that use file-backed secrets.
        "${pi.configDir}/mcp.json" = lib.mkIf (mcp.enable && mcp.servers != { }) {
          source = json.generate "pi-mcp.json" {
            mcpServers = lib.mapAttrs (
              name: server:
              lib.hm.mcp.transformMcpServer {
                inherit server;
                extraTransforms = [ (lib.hm.mcp.wrapEnvFilesCommand { inherit pkgs name; }) ];
              }
            ) mcp.servers;
          };
        };
      };
    };
}
