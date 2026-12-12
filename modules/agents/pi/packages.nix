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
    in
    {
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
    };
}
