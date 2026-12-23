{ colors, ... }:

{
  flake.aspects.git-tools.homeManager = {
    programs.lazygit = {
      enable = true;
      settings = {
        git.diffRenderers = [
          {
            colorArg = "always";
            command = "delta --paging=never";
          }
        ];
      };
    };
  };

  flake.aspects.appearance.homeManager =
    { config, lib, ... }:
    lib.mkIf config.programs.lazygit.enable {
      programs.lazygit.settings.gui.theme = {
        activeBorderColor = [
          colors.blue
          "bold"
        ];
        inactiveBorderColor = [ colors.border ];
        searchingActiveBorderColor = [ colors.orange ];
        defaultFgColor = [ colors.text ];
        optionsTextColor = [ colors.orange ];
        selectedLineBgColor = [ colors.selection ];
        inactiveViewSelectedLineBgColor = [ colors.selection ];
        unstagedChangesColor = [ colors.red ];
        cherryPickedCommitFgColor = [ colors.background ];
        cherryPickedCommitBgColor = [ colors.green ];
      };
    };
}
