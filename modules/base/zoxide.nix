{
  flake.aspects.base.homeManager =
    { ... }:

    {
      programs.zoxide = {
        enable = true;
        options = [
          "--cmd"
          "cd"
        ];
      };
    };
}
