{ aspects, ... }:

{
  flake.aspects.server.includes = with aspects; [
    base
    colmena-target
    locale
    tailscale-server
    vps
    git
    terminfo
    tmux
  ];
}
