let
  fonts =
    { pkgs, ... }:
    {
      fonts.packages = with pkgs; [
        inter
        nerd-fonts.jetbrains-mono
        noto-fonts-color-emoji
      ];
    };
in
{
  _module.args.colors = {
    background = "#0d1117";
    text = "#e6edf3";
    border = "#484f58";
    selection = "#17335a";
    blue = "#58a6ff";
    orange = "#ffa657";
    yellow = "#e3b341";
    muted = "#8b949e";
    white = "#ffffff";
    green = "#3fb950";
    red = "#f85149";
  };

  flake.aspects.appearance.darwin = fonts;

  flake.aspects.appearance.nixos = {
    imports = [ fonts ];
    fonts.fontconfig.defaultFonts = {
      serif = [ "Inter" ];
      sansSerif = [ "Inter" ];
      monospace = [ "JetBrainsMono Nerd Font" ];
      emoji = [ "Noto Color Emoji" ];
    };
  };

  flake.aspects.appearance.homeManager =
    { lib, pkgs, ... }:
    lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      home.pointerCursor = {
        enable = true;
        gtk.enable = true;
        package = pkgs.apple-cursor;
        name = "macOS";
        size = 24;
      };

      gtk = {
        enable = true;
        colorScheme = "dark";
        font = {
          name = "Inter";
          size = 11;
        };
      };

      qt = {
        enable = true;
        platformTheme.name = "gtk3";
        style.name = "adwaita-dark";
      };
    };
}
