{
  flake.aspects.nh.nixos = {
    programs.nh = {
      enable = true;

      clean = {
        enable = true;
        dates = "weekly";
        extraArgs = "--keep-since 7d --keep 5";
      };
    };
  };

  flake.aspects.nh.abbreviations = {
    nrs = "nh os switch";
    nds = "nh darwin switch";
    nsp = "nh search";
    nso = "nh search options";
  };

  flake.aspects.nh.darwin = {
    programs.nh = {
      enable = true;

      clean = {
        enable = true;
        extraArgs = "--keep-since 7d --keep 5";
      };
    };
  };
}
