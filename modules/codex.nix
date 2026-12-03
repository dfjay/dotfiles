{
  homeModule =
    { lib, ... }:
    {
      programs.codex = {
        enable = true;
        enableMcpIntegration = true;
        mutableSettings = true;
        settings = {
          default_permissions = "workspace-guarded";
          approval_policy = "on-request";
          approvals_reviewer = "auto_review";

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
            filesystem = lib.genAttrs [
              "~/.netrc"
              "~/.ssh"
              "~/.gnupg"
              "~/.password-store"
              "~/.local/share/gopass"
              "~/.config/sops"
              "~/.config/sops-nix"
              "~/.config/gh/hosts.yml"
              "~/.config/glab-cli"
            ] (_: "deny");
          };
        };
      };
    };
}
