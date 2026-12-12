{
  flake.aspects.base.homeManager =
    { ... }:

    {
      programs.btop = {
        enable = true;
      };

      home.shellAliases = {
        top = "btop";
      };
    };
}
