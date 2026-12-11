{
  homeModule =
    {
      config,
      inputs,
      lib,
      pkgs,
      ...
    }:
    let
      pi = config.programs.pi-coding-agent;
      mcp = config.programs.mcp;
      json = pkgs.formats.json { };
      bundledExtensions = "${pkgs.pi-coding-agent}/lib/node_modules/pi-monorepo/examples/extensions";
      sandboxAgent = import ../../lib/agent-sandbox.nix { inherit config lib pkgs; };
      qmd = inputs.qmd.packages.${pkgs.stdenv.hostPlatform.system}.default;
      qmdForPi = pkgs.writeShellScriptBin "qmd" ''
        # Pi does not export this to child processes unless it is set up front.
        : "''${PI_CODING_AGENT_DIR:=${pi.configDir}}"
        export QMD_CONFIG_DIR="$PI_CODING_AGENT_DIR/qmd"
        export XDG_CACHE_HOME="$PI_CODING_AGENT_DIR/cache"
        # SRT restricts Metal command queues. Use the CPU backend for local embeddings.
        export GGML_METAL_DEVICES=0
        # Select Pi's index even when the working tree has its own .qmd config.
        exec ${lib.getExe qmd} --index pi-memory "$@"
      '';
    in
    {
      programs.pi-coding-agent = {
        enable = true;
        package = sandboxAgent {
          name = "pi";
          writablePaths = [ pi.configDir ];
          # Gradle uses local UDP sockets to coordinate file locks.
          allowLocalBinding = true;
          # Ctrl+V image paste: NSPasteboard is unreachable without this Mach service.
          allowMachLookup = [ "com.apple.pasteboard.1" ];
          launch = ''
            export PI_CLIPBOARD_OSC52=1
            exec ${lib.getExe pkgs.pi-coding-agent} "$@"
          '';
        };
        # Added to PATH outside the sandbox; the environment passes through.
        extraPackages = [ qmdForPi ];
        mutableSettings = true;
        settings = {
          extensions = [
            "${bundledExtensions}/questionnaire.ts"
            "${bundledExtensions}/handoff.ts"
            "${bundledExtensions}/subagent"
          ];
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
            "npm:pi-memory@0.4.2"
            "npm:pi-web-access@0.48.0"
          ];
        };
      };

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
        "${pi.configDir}/prompts/review.md".source = ./prompts/review.md;
        # Claude Code-style footer with 5h/7d subscription limits.
        "${pi.configDir}/extensions/claude-footer/index.ts".source = ./footer.ts;
        # System-prompt sections that apply to GPT models only.
        "${pi.configDir}/extensions/gpt-prompt/index.ts".source = ./gpt-prompt.ts;
        # Formats files the agent edited once per run, with the scripts from lib/post-edit-hook.nix.
        "${pi.configDir}/extensions/post-edit-format/index.ts".source = ./post-edit-format.ts;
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
