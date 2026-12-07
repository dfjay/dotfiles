{
  homeModule =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      gpgHome = config.programs.gpg.homedir;
    in
    {
      programs.codex = {
        enable = true;
        enableMcpIntegration = true;
        mutableSettings = true;
        profiles = lib.optionalAttrs isDarwin {
          nix.permissions.workspace-guarded = {
            filesystem."${config.xdg.cacheHome}/nix" = "write";
            network.unix_sockets."/nix/var/nix/daemon-socket/socket" = "allow";
          };
        };
        settings = {
          model_verbosity = "medium";
          default_permissions = "workspace-guarded";
          approval_policy = "on-request";
          approvals_reviewer = "auto_review";
          features = {
            memories = true;
            network_proxy = true;
          };

          tui = {
            vim_mode_default = true;
            notifications = [
              "agent-turn-complete"
              "approval-requested"
            ];
            status_line = [
              "model"
              "current-dir"
              "git-branch"
              "context-used"
              "five-hour-limit"
              "weekly-limit"
            ];
          };

          permissions.workspace-guarded = {
            extends = ":workspace";
            network = {
              enabled = true;
              domains."*" = "allow";
              unix_sockets = lib.optionalAttrs isDarwin {
                "${gpgHome}/S.gpg-agent" = "allow";
              };
            };
            filesystem = lib.genAttrs [
              "~/.netrc"
              "~/.ssh"
              "~/.password-store"
              "~/.local/share/gopass"
              "~/.config/sops"
              "~/.config/sops-nix"
              "~/.config/glab-cli"
              "~/.gnupg/private-keys-v1.d"
              "~/.gnupg/openpgp-revocs.d"
              "~/.gnupg/secring.gpg*"
            ] (_: "deny");
          };
        };
      };
    };
}
