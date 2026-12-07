{
  homeModule =
    { pkgs, lib, ... }:

    {
      imports = [
        (import ../lib/post-edit-hook.nix {
          extensions = [ "go" ];
          statusMessage = "Go: format + vet...";
          format = ''
            cd -- "$(dirname -- "$file")"
            dir=$PWD
            while :; do
              for config in .golangci.yml .golangci.yaml .golangci.toml .golangci.json; do
                if [[ -e "$dir/$config" ]]; then
                  exec ${lib.getExe pkgs.golangci-lint} fmt "$file"
                fi
              done
              [[ $dir == / ]] && break
              dir=$(dirname -- "$dir")
            done
            exec ${lib.getExe pkgs.golangci-lint} fmt --no-config -E gofumpt -E goimports "$file"
          '';
          verify = ''
            cd -- "$(dirname -- "$file")"
            ${lib.getExe pkgs.go} vet ./... 2>&1 | sed -n '1,20p'
          '';
        })
        (
          { options, ... }:
          {
            config = lib.optionalAttrs (options.programs ? nvf) {
              programs.nvf.settings.vim = {
                lsp.enable = true;
                languages.go.enable = true;
              };
            };
          }
        )
      ];

      programs.go = {
        enable = true;
      };

      programs.zed-editor = {
        extensions = [ "golangci-lint" ];
        userSettings.lsp.gopls.initialization_options.hints = {
          assignVariableTypes = false;
          rangeVariableTypes = false;
          compositeLiteralTypes = false;
        };
      };

      home.packages = with pkgs; [
        delve
        golangci-lint
        golangci-lint-langserver
        gopls
      ];

      programs.claude-code.settings.enabledPlugins."gopls-lsp@claude-plugins-nix" = true;
    };
}
