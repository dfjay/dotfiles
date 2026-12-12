{ aspects, ... }:

{
  flake.aspects.shell.includes = with aspects; [
    direnv
    fish
    fzf
    nushell
  ];
}
