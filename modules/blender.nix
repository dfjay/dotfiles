{
  flake.aspects.blender.darwin = {
    homebrew.casks = [ "blender" ];
  };

  flake.aspects.blender.homeManager =
    { lib, pkgs, ... }:
    let
      version = "1.0.3";
      release = "https://projects.blender.org/lab/blender_mcp/releases/download/v${version}";
      server = pkgs.python3Packages.buildPythonApplication {
        pname = "blender-mcp";
        inherit version;
        pyproject = true;

        # Blender Lab ships the Python project and its API docs in the MCP bundle.
        src = pkgs.fetchzip {
          url = "${release}/blender-${version}.mcpb";
          extension = "zip";
          stripRoot = false;
          hash = "sha256-8ddFxiO9CbsOjIIDtcrHFiqrtcldQkkBYpyDusxUnfw=";
        };

        build-system = [ pkgs.python3Packages.setuptools ];
        dependencies =
          with pkgs.python3Packages;
          [
            docutils
            mcp_1
            pyyaml
          ]
          ++ mcp_1.optional-dependencies.cli;
        pythonImportsCheck = [ "blmcp" ];
        meta.mainProgram = "blender-mcp";
      };

      # Blender keeps user extensions under the app's major.minor version.
      extensions = "Library/Application Support/Blender/5.3/extensions/user_default";
    in
    {
      # Leave enabling the Python bridge to the user in Blender's preferences.
      home.file."${extensions}/mcp".source = pkgs.fetchzip {
        url = "${release}/mcp-${version}.zip";
        stripRoot = false;
        hash = "sha256-zNXvyaLfZoBt2zWtebP4vZmwOt1hIdf1GY48tsshhrc=";
      };

      programs.mcp.servers.blender = {
        command = lib.getExe server;
        env.BLENDER_PATH = "/Applications/Blender.app/Contents/MacOS/Blender";
      };
    };
}
