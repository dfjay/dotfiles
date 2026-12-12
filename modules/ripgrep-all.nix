{
  flake.aspects.ripgrep-all.homeManager =
    { ... }:

    {
      programs.ripgrep-all = {
        enable = true;
      };
    };
}
