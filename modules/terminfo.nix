{
  flake.aspects.terminfo.nixos =
    { ... }:

    {
      environment.enableAllTerminfo = true;
    };
}
