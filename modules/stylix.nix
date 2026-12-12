{ inputs, ... }:

let
  opacity = 0.95;
  fontSize = 12;

  mkModule =
    class:
    { pkgs, ... }:
    {
      imports = [ inputs.stylix.${class}.stylix ];
      stylix = {
        enable = true;

        polarity = "dark";

        base16Scheme = "${pkgs.base16-schemes}/share/themes/ayu-dark.yaml";

        opacity = {
          terminal = opacity;
          popups = opacity;
        };

        fonts = {
          serif = {
            package = pkgs.inter;
            name = "Inter";
          };

          sansSerif = {
            package = pkgs.inter;
            name = "Inter";
          };

          monospace = {
            package = pkgs.nerd-fonts.jetbrains-mono;
            name = "JetBrainsMono Nerd Font";
          };

          emoji = {
            package = pkgs.noto-fonts-color-emoji;
            name = "Noto Color Emoji";
          };

          sizes = {
            applications = 11;
            desktop = fontSize;
            popups = fontSize;
            terminal = 12;
          };
        };
      };
    };
in
{
  flake.aspects.stylix.nixos =
    { pkgs, ... }:
    {
      imports = [ (mkModule "nixosModules") ];
      stylix.cursor = {
        package = pkgs.apple-cursor;
        name = "macOS";
        size = 24;
      };
    };
  flake.aspects.stylix.darwin = mkModule "darwinModules";
}
