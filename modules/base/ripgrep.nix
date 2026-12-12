{
  flake.aspects.base.homeManager =
    { ... }:

    {
      programs.ripgrep = {
        enable = true;
      };
    };
}
