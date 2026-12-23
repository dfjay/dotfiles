{ colors, ... }:

{
  flake.aspects.base.homeManager =
    { config, lib, ... }:

    {
      programs.yazi = {
        enable = true;
        settings = {
          mgr = {
            show_hidden = true;
            sort_dir_first = true;
          };
          open.prepend_rules = lib.mkIf (config.programs.nvf.enable or false) [
            {
              url = "*.{rs,go,nix,toml,yaml,yml,json,js,ts,py,lua,sh,md,txt}";
              use = "edit";
            }
          ];
        };
      };
    };

  flake.aspects.appearance.homeManager =
    { config, lib, ... }:
    lib.mkIf config.programs.yazi.enable {
      programs.yazi.theme = {
        mgr.border_style.fg = colors.border;
        indicator = {
          parent.bg = colors.selection;
          current = {
            bg = colors.selection;
            bold = true;
          };
        };
        mode = {
          normal_main = {
            fg = colors.background;
            bg = colors.blue;
            bold = true;
          };
          normal_alt = {
            fg = colors.text;
            bg = colors.selection;
          };
        };
      };
    };
}
