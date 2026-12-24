{ lib, ... }:
{
  # Only a consumer imports the schema. Producers need no includes:
  #   flake.aspects.go.sandbox.domains = [ "proxy.golang.org" ];
  # Privileged requests are scoped to (owner, integration), e.g.
  #   flake.aspects.rex.sandbox.integrations.control.nono.command_policies = ...;
  forwardTo.homeManager.sandbox =
    { name, module }:
    { options, ... }:
    {
      config = lib.optionalAttrs (options ? dotfiles.sandbox.requests) {
        dotfiles.sandbox.requests = [
          {
            owner = name;
            imports = [ module ];
          }
        ];
      };
    };

  flake.aspects.sandbox.homeManager =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      inherit (lib) mkOption types;
      # Ordinary directory requests must be literal and scoped. Exact secret files and
      # agent sockets belong in explicitly selected native integrations instead.
      home = config.home.homeDirectory;
      restricted = map (path: "${home}/${path}") [
        ".ssh"
        ".gnupg"
        ".config/sops"
        ".config/sops-nix"
      ];
      directory = types.addCheck types.str (
        path:
        lib.hasPrefix "/" path
        && !lib.any (char: lib.hasInfix char path) [
          "$"
          "*"
          "?"
          "["
          "]"
        ]
        && !lib.any (
          part:
          lib.elem part [
            ""
            "."
            ".."
          ]
        ) (lib.tail (lib.splitString "/" path))
        && !lib.any (root: path == root || lib.hasPrefix "${path}/" root) [
          home
          "${home}/Library"
        ]
        && !lib.any (
          root: path == root || lib.hasPrefix "${root}/" path || lib.hasPrefix "${path}/" root
        ) restricted
      );
      paths = mkOption {
        type = types.listOf directory;
        default = [ ];
      };
      variables = mkOption {
        type = types.listOf (types.strMatching "[a-zA-Z_][a-zA-Z0-9_]*");
        default = [ ];
      };
      needs = {
        domains = mkOption {
          type = types.listOf (types.strMatching "(\\*\\.)?[a-zA-Z0-9][a-zA-Z0-9.-]*");
          default = [ ];
        };
        paths.read = paths;
        paths.write = paths;
        environment.allow = variables;
        environment.set = mkOption {
          type = types.attrsOf types.str;
          default = { };
        };
      };
      integration = types.submodule {
        options = needs // {
          # Public labels for inventory, never raw argv or credential definitions.
          approvalRequired = mkOption {
            type = types.listOf (types.strMatching "[a-zA-Z0-9_-]+");
            default = [ ];
          };
          # Native grants (sockets, credential capture, command policies) are opt-in.
          nono = mkOption {
            # Let the final nono option merge native priorities (mkBefore, mkForce).
            type = types.raw;
            default = { };
          };
        };
      };
      request = types.submoduleWith {
        specialArgs = {
          inherit lib pkgs;
          homeConfig = config;
        };
        modules = [
          {
            options = needs // {
              owner = mkOption {
                type = types.str;
                readOnly = true;
              };
              integrations = mkOption {
                type = types.attrsOf integration;
                default = { };
              };
            };
          }
        ];
      };
    in
    {
      # Keep module order for list-valued policies, even if an aspect comes through a diamond.
      options.dotfiles.sandbox.requests = mkOption {
        type = types.listOf request;
        default = [ ];
        description = "Requirements of selected aspects, before any consumer grants them.";
      };
    };
}
