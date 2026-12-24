{ config, lib, ... }:
let
  inherit (lib) mkOption types;
  inherit (config.flake) aspects;
  hostClasses = [
    "nixos"
    "darwin"
    "homeManager"
  ];
  classes = lib.unique (
    hostClasses ++ lib.concatMap builtins.attrNames (builtins.attrValues config.forwardTo)
  );

  aspectRef = lib.mkOptionType {
    name = "aspect";
    description = "a reference to a declared aspect (aspects.<name>)";
    check = ref: ref ? name && ref ? members && aspects ? ${ref.name};
  };

  expand =
    path: aspect:
    let
      next = path ++ [ aspect.name ];
    in
    lib.throwIf (builtins.elem aspect.name path) "Aspect cycle: ${lib.concatStringsSep " -> " next}" (
      lib.concatMap (expand next) aspect.includes ++ [ aspect.name ]
    );

  modulesFor =
    class:
    let
      forwards = config.forwardTo.${class} or { };
      own =
        aspect:
        lib.optional (aspect.${class} != null) aspect.${class}
        ++ lib.concatMap (
          source:
          lib.optional (aspect.${source} != null) (
            forwards.${source} {
              inherit (aspect) name;
              module = aspect.${source};
            }
          )
        ) (builtins.attrNames forwards);
      provides = name: own aspects.${name} != [ ];
      available = lib.filterAttrs (_: aspect: lib.any provides aspect.members) aspects;
    in
    lib.mapAttrs (name: aspect: {
      # Module keys also deduplicate diamonds across separate host imports.
      key = "aspect:${class}:${name}";
      imports =
        map (child: config.flake.modules.${class}.${child.name}) (
          lib.filter (child: available ? ${child.name}) aspect.includes
        )
        ++ own aspect;
    }) available;
in
{
  options.forwardTo = lib.genAttrs hostClasses (
    target:
    mkOption {
      type = types.attrsOf (types.functionTo types.deferredModule);
      default = { };
      description = "Adapters from { name, module } to ${target} modules, keyed by source class.";
    }
  );

  options.flake.aspects = mkOption {
    type = types.lazyAttrsOf (
      types.submodule {
        options = {
          includes = mkOption {
            type = types.listOf aspectRef;
            default = [ ];
          };
        }
        // lib.genAttrs classes (
          _:
          mkOption {
            type = types.nullOr types.deferredModule;
            default = null;
          }
        );
      }
    );
    apply = lib.mapAttrs (
      name: aspect:
      aspect
      // {
        inherit name;
        members = lib.unique (expand [ ] aspects.${name});
      }
    );
  };

  config = {
    flake.modules = lib.genAttrs classes modulesFor;
    _module.args = { inherit aspects; };
  };
}
