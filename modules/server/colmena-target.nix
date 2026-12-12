{
  flake.aspects.colmena-target.nixos = _: {
    nix.settings.trusted-users = [ "@wheel" ];
    security.sudo.wheelNeedsPassword = false;
  };
}
