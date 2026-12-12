{
  flake.aspects.ghostty.homeManager =
    { ... }:
    {
      programs.ghostty = {
        enable = true;
        settings = {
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
