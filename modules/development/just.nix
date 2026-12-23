{
  flake.aspects.just.nvf.vim.languages.just.enable = true;

  flake.aspects.just.homeManager =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.just ];
    };
}
