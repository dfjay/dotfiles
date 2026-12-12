{ aspects, ... }:

{
  flake.aspects.base.includes = with aspects; [
    sops
    nh
    tailscale
  ];
}
