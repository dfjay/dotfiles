{ inputs, ... }:

let
  defaultSopsConfig = {
    defaultSopsFile = ../../secrets/secret.yaml;
    defaultSopsFormat = "yaml";
  };
in
{
  flake.aspects.sops.nixos = {
    imports = [ inputs.sops-nix.nixosModules.sops ];
    sops = defaultSopsConfig;
  };

  flake.aspects.sops.darwin = {
    imports = [ inputs.sops-nix.darwinModules.sops ];
  };

  flake.aspects.sops.homeManager =
    { pkgs, ... }:
    {
      imports = [ inputs.sops-nix.homeManagerModules.sops ];
      sops = defaultSopsConfig;
      home.packages = [
        pkgs.age
        pkgs.sops
      ];
    };
}
