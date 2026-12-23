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
    background = "#141415";
    text = "#cdcdcd";
    border = "#606079";
    selection = "#333738";
    blue = "#8ba9c1";
    orange = "#e8b589";
    yellow = "#f3be7c";
    muted = "#90a0b5";
    white = "#ffffff";
    green = "#7fa563";
    red = "#d8647e";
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
