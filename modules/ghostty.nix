{
  flake.aspects.ghostty.homeManager =
    { pkgs, ... }:
    {
      programs.ghostty = {
        enable = true;
        settings = {
          theme = "GitHub Dark Default";
          font-family = [
            "JetBrainsMono Nerd Font"
            "Noto Color Emoji"
          ];
          # Match Linux's 96 DPI at 72 DPI on macOS.
          font-size = if pkgs.stdenv.hostPlatform.isDarwin then 16 else 12;
          background-opacity = 0.95;
          cursor-style-blink = false;
        };
      };
    };

  flake.aspects.ghostty.darwin =
    { pkgs, username, ... }:
    {
      home-manager.users.${username}.programs.ghostty.package = pkgs.ghostty-bin;
    };
}
