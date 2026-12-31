{ aspects, ... }:

{
  flake.aspects.context7.includes = [ aspects.sops ];

  flake.aspects.context7.sandbox =
    { homeConfig, ... }:
    {
      integrations.cli = {
        domains = [ "context7.com" ];
        nono.filesystem.read_file = [ homeConfig.sops.secrets.context7_api_key.path ];
      };
    };

  flake.aspects.context7.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      keyFile = config.sops.secrets.context7_api_key.path;
      ctx7 = pkgs.writeShellApplication {
        name = "ctx7";
        text = ''
          export CTX7_TELEMETRY_DISABLED=1
          # Never send the hosted key to a custom deployment or pass it to setup/login.
          case "''${1:-}" in
            library|docs|search|code|get-upgrade-guide)
              for arg in "$@"; do
                case "$arg" in
                  --base-url|--base-url=*|--help|-h) exec ${lib.getExe pkgs.ctx7} "$@" ;;
                esac
              done
              if [[ -z ''${CONTEXT7_BASE_URL:-} && -z ''${CONTEXT7_API_KEY:-} ]]; then
                CONTEXT7_API_KEY=$(<${lib.escapeShellArg keyFile})
                export CONTEXT7_API_KEY
              fi
              ;;
          esac
          exec ${lib.getExe pkgs.ctx7} "$@"
        '';
      };

      # Keep the upstream lookup workflow, but use our pinned CLI and SOPS, not npx or login.
      findDocs = pkgs.runCommand "ctx7-find-docs" { } ''
        mkdir -p "$out"
        sed -e '/^# Documentation Lookup$/,/^## Workflow$/c\# Documentation Lookup\n\nUse only the Nix-provided CLI paths below.\n\n## Workflow' \
            -e '/^## Authentication/,/^## Common Mistakes/c\Authentication is managed by Nix and SOPS. Report lookup errors to the user.\n\n## Common Mistakes' \
            -e 's|ctx7 |${lib.getExe ctx7} |g' \
            ${pkgs.ctx7}/share/skills/ctx7/find-docs/SKILL.md > "$out/SKILL.md"
        for command in library docs; do
          grep -Fq "${lib.getExe ctx7} $command " "$out/SKILL.md" || {
            echo "find-docs: missing pinned ctx7 $command; check upstream SKILL.md" >&2
            exit 1
          }
        done
      '';
    in
    {
      sops.secrets.context7_api_key.sopsFile = ../../secrets/personal.yaml;
      home.packages = [ ctx7 ];
      home.file.".agents/skills/find-docs".source = findDocs;
      programs.claude-code.skills.find-docs = lib.mkIf config.programs.claude-code.enable findDocs;
    };
}
