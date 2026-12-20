{ aspects, ... }:

{
  flake.aspects.rust.includes = [ aspects.pi-options ];
  flake.aspects.rust.homeManager =
    {
      config,
      pkgs,
      lib,
      ...
    }:

    {
      imports = [
        (
          { options, ... }:
          {
            config = lib.optionalAttrs (options.programs ? nvf) {
              programs.nvf.settings.vim = {
                lsp.enable = true;
                languages.rust.enable = true;
                lsp.servers.rust-analyzer.cmd = lib.mkForce [
                  "${config.home.profileDirectory}/bin/rust-analyzer"
                ];
              };
            };
          }
        )
      ];

      dotfiles.pi.sandbox.network.allow_domain = [
        "crates.io"
        "index.crates.io"
        "static.crates.io"
      ];

      programs.claude-code.settings.enabledPlugins."rust-analyzer-lsp@claude-plugins-nix" = true;

      home.packages = [
        (pkgs.rust-bin.stable.latest.default.override {
          extensions = [
            "rust-analyzer"
            "rust-src"
          ];
        })
      ];
    };
}
