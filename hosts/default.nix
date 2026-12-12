{
  inputs,
  lib,
  config,
  aspects,
  ...
}:
let
  mkHost = import ./mk-host.nix {
    inherit inputs lib;
    flakeModules = config.flake.modules;
  };

  subdirs = lib.attrNames (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./.));

  isSelfManaged = name: builtins.pathExists (./. + "/${name}/flake-module.nix");

  selfManaged = lib.filter isSelfManaged subdirs;

  hosts = lib.genAttrs (lib.filter (name: !isSelfManaged name) subdirs) (
    name: (import (./. + "/${name}") { inherit inputs aspects; }) // { host = name; }
  );

  colmenaHosts = lib.filterAttrs (_: hostCfg: hostCfg ? colmena) hosts;
in
{
  imports =
    map (name: ./. + "/${name}/flake-module.nix") selfManaged ++ lib.mapAttrsToList (_: mkHost) hosts;

  flake.colmena =
    let
      conf = inputs.self.nixosConfigurations;
    in
    {
      meta = {
        nixpkgs = import inputs.nixpkgs-stable { system = "x86_64-linux"; };
        nodeNixpkgs = lib.mapAttrs (_: node: node.pkgs) conf;
        nodeSpecialArgs = lib.mapAttrs (_: node: node._module.specialArgs) conf;
      };
    }
    // lib.mapAttrs (name: hostCfg: {
      deployment = {
        buildOnTarget = false;
      }
      // hostCfg.colmena;
      imports = conf.${name}._module.args.modules;
    }) colmenaHosts;

  # colmena >= 0.5 reads the prebuilt hive instead of `colmena`
  flake.colmenaHive = inputs.colmena.lib.makeHive inputs.self.colmena;
}
