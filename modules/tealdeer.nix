{
  flake.aspects.tealdeer.homeManager =
    { ... }:

    {
      programs.tealdeer.enable = true;
    };
}
