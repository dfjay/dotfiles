{ colors, ... }:

{
  flake.aspects.k8s.homeManager =
    { pkgs, lib, ... }:

    {
      imports = [
        (
          { options, ... }:
          {
            config = lib.optionalAttrs (options.programs ? nvf) {
              programs.nvf.settings.vim = {
                lsp.enable = true;
                languages.helm.enable = true;
              };
            };
          }
        )
      ];

      home.packages = with pkgs; [
        helm-ls
        k3d
        kubectl
        kubelogin-oidc
        kubecm
        kubernetes-helm
      ];

      programs.k9s = {
        enable = true;
      };
    };

  flake.aspects.appearance.homeManager =
    { config, lib, ... }:
    lib.mkIf config.programs.k9s.enable {
      programs.k9s = {
        settings.k9s.ui.skin = "vague";
        skins.vague.k9s = {
          body = {
            fgColor = colors.text;
            bgColor = "default";
            logoColor = colors.blue;
          };
          prompt = {
            fgColor = colors.text;
            bgColor = "default";
            suggestColor = colors.green;
          };
          info = {
            fgColor = colors.green;
            sectionColor = colors.text;
          };
          frame = {
            border = {
              fgColor = colors.border;
              focusColor = colors.blue;
            };
            title = {
              fgColor = colors.blue;
              highlightColor = colors.orange;
              counterColor = colors.text;
              filterColor = colors.green;
            };
            menu = {
              fgColor = colors.text;
              keyColor = colors.blue;
              numKeyColor = colors.orange;
            };
            crumbs = {
              fgColor = colors.text;
              bgColor = colors.selection;
              activeColor = colors.blue;
            };
            status = {
              newColor = colors.blue;
              addColor = colors.green;
              modifyColor = colors.orange;
              pendingColor = colors.yellow;
              errorColor = colors.red;
              killColor = colors.red;
              highlightColor = colors.blue;
              completedColor = colors.muted;
            };
          };
          views.table = {
            fgColor = colors.text;
            bgColor = "default";
            cursorFgColor = colors.white;
            cursorBgColor = colors.selection;
            markColor = colors.green;
            header = {
              fgColor = colors.orange;
              bgColor = "default";
              sorterColor = colors.blue;
            };
          };
        };
      };
    };
}
