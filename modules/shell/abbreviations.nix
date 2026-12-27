{
  forwardTo.homeManager.abbreviations =
    { module, ... }:
    { config, lib, ... }:
    let
      abbreviations = lib.evalModules {
        modules = [
          { _module.freeformType = lib.types.attrsOf lib.types.str; }
          module
        ];
      };
    in
    {
      programs.fish.shellAbbrs = lib.mkIf config.programs.fish.enable abbreviations.config;
    };
}
