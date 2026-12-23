{ aspects, ... }:

{
  flake.aspects.js.includes = [ aspects.pi-options ];
  flake.aspects.js.nvf.vim.languages = {
    typescript = {
      enable = true;
      lsp.servers = [ "typescript-go" ];
      format.type = [ "biome" ];
      extraDiagnostics.types = [ "biomejs" ];
    };
    svelte = {
      enable = true;
      extraDiagnostics.enable = false;
    };
  };

  flake.aspects.js.homeManager =
    { pkgs, ... }:
    {
      dotfiles.pi.sandbox.network.allow_domain = [ "registry.npmjs.org" ];

      home.packages = with pkgs; [
        biome
        bun
        nodejs_26
        npm-check-updates
        tsx
        typescript-language-server
      ];

      programs.claude-code.settings.enabledPlugins."typescript-lsp@claude-plugins-nix" = true;
    };
}
