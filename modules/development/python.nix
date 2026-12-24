{
  flake.aspects.python.sandbox.domains = [
    "pypi.org"
    "files.pythonhosted.org"
  ];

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
