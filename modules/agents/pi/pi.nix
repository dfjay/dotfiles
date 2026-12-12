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
      json = pkgs.formats.json { };
      bundledExtensions = "${pkgs.pi-coding-agent}/lib/node_modules/pi-monorepo/examples/extensions";
      longContextModels = [
        "gpt-6.3-astra"
        "gpt-6.2-astra"
        "gpt-6.2-sol"
      ];
      # ChatGPT sign-in advertises this maximum, not the API's 1.05M window.
      contextWindow = 872000;
      compactAt = 740000;
    in
    {
      programs.pi-coding-agent = {
        enable = true;
        mutableSettings = true;
        models.providers.openai.modelOverrides = lib.genAttrs longContextModels (_: {
          inherit contextWindow;
        });
        settings = {
          compaction.modelOverrides = lib.genAttrs (map (id: "openai/${id}") longContextModels) (_: {
            reserveTokens = contextWindow - compactAt;
          });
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
            "npm:pi-fast@0.4.4"
            "npm:pi-web-access@0.48.0"
          ];
        };
      };

      home.file."${pi.configDir}/web-search.json" = lib.mkIf pi.enable {
        source = json.generate "pi-web-search.json" {
          provider = "exa";
          ssrf.trustEnvProxy = true;
        };
      };
    };
}
