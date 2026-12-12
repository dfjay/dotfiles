{
  flake.aspects.lazydocker.homeManager =
    { ... }:

    {
      programs.lazydocker = {
        enable = true;
      };
    };
}
