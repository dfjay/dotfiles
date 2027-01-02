{ inputs, postEditHook, ... }:

let
  kotlinLspFor = pkgs: pkgs.callPackage ./jvm/kotlin-lsp.pkg.nix { };
in
{
  flake.aspects.jvm.sandbox.domains = [
    "repo.maven.apache.org"
    "repo1.maven.org"
    "plugins.gradle.org"
    "plugins-artifacts.gradle.org"
    "services.gradle.org"
    "downloads.gradle.org"
  ];

  flake.aspects.jvm.nvf =
    { pkgs, ... }:
    let
      kotlin-nvim = pkgs.vimUtils.buildVimPlugin {
        pname = "kotlin.nvim";
        version = inputs.kotlin-nvim.lastModifiedDate;
        src = inputs.kotlin-nvim;
      };
    in
    {
      vim = {
        languages.java = {
          enable = true;
          # astyle would reformat whole files on save
          format.enable = false;
        };

        # nvf only ships the deprecated fwcd server, so only its grammar is used
        languages.kotlin = {
          enable = true;
          lsp.enable = false;
        };

        # Starts JetBrains kotlin-lsp itself and handles what the server expects from
        # its client: jar sources, completion, inlay hints. Do not enable the server
        # through lsp.servers, the hints would stay empty
        extraPlugins.kotlin-nvim = {
          package = kotlin-nvim;
          setup = ''
            vim.env.KOTLIN_LSP_DIR = "${kotlinLspFor pkgs}/share/kotlin-lsp"
            require("kotlin").setup({
              -- nvim-ufo folds the buffers
              folding = { enabled = false },
            })
          '';
        };

        # kotlin.nvim opens package folders and moves files with it
        utility.oil-nvim = {
          enable = true;
          setupOpts.default_file_explorer = false;
        };
      };
    };

  flake.aspects.jvm.homeManager =
    { pkgs, lib, ... }:
    {
      imports = [
        (postEditHook {
          extensions = [
            "kt"
            "kts"
          ];
          statusMessage = "Kotlin: format...";
          format = ''${lib.getExe pkgs.ktlint} --format "$file"'';
        })
      ];

      programs.java = {
        enable = true;
        package = pkgs.zulu25;
      };

      home.packages = with pkgs; [
        async-profiler
        eclipse-mat
        jdt-language-server
        kotlin
        (kotlinLspFor pkgs)
        ktlint
      ];

      programs.claude-code.settings.enabledPlugins = {
        "jdtls-lsp@claude-plugins-nix" = true;
        "kotlin-lsp@claude-plugins-nix" = true;
      };
    };

  flake.aspects.jvm.darwin = {
    homebrew.casks = [
      "jdk-mission-control"
    ];
  };
}
