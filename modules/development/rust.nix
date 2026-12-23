{ aspects, ... }:

{
  flake.aspects.rust.includes = [ aspects.pi-options ];
  flake.aspects.rust.nvf =
    { lib, homeProfile, ... }:
    {
      # Use the profile's rust-overlay toolchain in Home Manager. Standalone
      # nvf can use its own rust-analyzer preset.
      _module.args.homeProfile = lib.mkDefault null;
      vim.languages.rust.enable = true;
      vim.lsp.servers.rust-analyzer.cmd = lib.mkIf (homeProfile != null) (
        lib.mkForce [ "${homeProfile}/bin/rust-analyzer" ]
      );
    };

  flake.aspects.rust.homeManager =
    { pkgs, ... }:
    {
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
