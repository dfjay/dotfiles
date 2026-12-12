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
}
