{ aspects, ... }:

{
  flake.aspects.python.includes = [ aspects.pi-options ];
  flake.aspects.python.nvf.vim.languages.python = {
    enable = true;
    lsp.servers = [
      "basedpyright"
      "ruff"
    ];
    format.type = [ "ruff" ];
    extraDiagnostics.enable = false;
  };

  flake.aspects.python.homeManager =
    { pkgs, lib, ... }:
    {
      dotfiles.pi.sandbox.network.allow_domain = [
        "pypi.org"
        "files.pythonhosted.org"
      ];

      home.packages = with pkgs; [
        python315
        ruff
      ];

      programs.uv.enable = true;

      programs.claude-code.lspServers.python = {
        command = lib.getExe' pkgs.basedpyright "basedpyright-langserver";
        args = [ "--stdio" ];
        extensionToLanguage = {
          ".py" = "python";
          ".pyi" = "python";
        };
      };
    };
}
