{
  flake.aspects.nushell.homeManager =
    { ... }:
    {
      programs.nushell = {
        enable = true;
      };
    };
}
