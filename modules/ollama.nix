{
  darwinModule = {
    homebrew.brews = [ "ollama" ];
  };

  homeModule =
    { pkgs, lib, ... }:
    {
      services.ollama = {
        enable = true;
        package = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
          pkgs.writeShellScriptBin "ollama" ''
            exec /opt/homebrew/bin/ollama "$@"
          ''
        );
      };
    };
}
