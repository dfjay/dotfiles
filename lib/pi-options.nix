{ lib, ... }:
{
  options.dotfiles.pi = {
    environment = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Additional environment variables for the sandboxed Pi process.";
    };
    writablePaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional paths Pi may write inside the sandbox.";
    };
  };
}
