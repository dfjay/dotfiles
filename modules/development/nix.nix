{ aspects, ... }:

{
  flake.aspects.nix.includes = [ aspects.pi-options ];
  flake.aspects.nix.darwin =
    { pkgs, ... }:
    {
      nix.linux-builder = {
        enable = true;
        package = pkgs.darwin.linux-builder-vz;
        systems = [
          "aarch64-linux"
          "x86_64-linux"
        ];
        maxJobs = 4;

        config.virtualisation = {
          cores = 4;
          darwin-builder.memorySize = 6 * 1024;
          darwin-builder.diskSize = 60 * 1024;
        };
      };

      nix.settings.sandbox = "relaxed";
    };

  flake.aspects.nix.homeManager =
    { pkgs, lib, ... }:

    {
      imports = [
        (import ../../lib/post-edit-hook.nix {
          extensions = [ "nix" ];
          statusMessage = "Nix: format...";
          format = ''${lib.getExe pkgs.nixfmt} "$file"'';
        })
        (
          { options, ... }:
          {
            config = lib.optionalAttrs (options.programs ? nvf) {
              programs.nvf.settings.vim = {
                lsp.enable = true;
                languages.nix = {
                  lsp.servers = [ "nixd" ];
                  format.type = [ "nixfmt" ];
                };
              };
            };
          }
        )
      ];

      dotfiles.pi.sandbox.network.allow_domain = [
        "nixos.org"
        "*.nixos.org"
        "nix.dev"
        "nix-darwin.github.io"
        "determinate.systems"
        "*.determinate.systems"
      ];

      home.packages = with pkgs; [
        colmena
        devenv
        nixd
        nixfmt
        nixos-anywhere
      ];

      programs.claude-code.lspServers.nix = {
        command = lib.getExe pkgs.nixd;
        extensionToLanguage = {
          ".nix" = "nix";
        };
      };

    };
}
