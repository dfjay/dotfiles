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
      bundledExtensions = "${pkgs.pi-coding-agent}/lib/node_modules/pi-monorepo/examples/extensions";
    in
    {
      home.file."${pi.configDir}/agents" = lib.mkIf pi.enable {
        recursive = true;
        source = pkgs.runCommandLocal "pi-subagent-profiles" { } ''
          mkdir -p "$out"
          for profile in ${bundledExtensions}/subagent/agents/*.md; do
            # Omitting the model lets each subagent inherit the session's model and thinking level.
            sed '1,/^---$/ { /^model:/d; }' "$profile" > "$out/''${profile##*/}"
          done
        '';
      };
    };
}
