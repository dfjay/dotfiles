{
  flake.aspects.fish.darwin =
    { pkgs, username, ... }:
    {
      programs.fish.enable = true;
      environment.shells = [ pkgs.fish ];

      # Add homebrew to PATH. Append rather than prepend
      # so nix-installed binaries always win over brew-installed ones with the same name.
      programs.fish.shellInit = ''
        if test -d /opt/homebrew/bin; and not contains -- /opt/homebrew/bin $PATH
            set --append PATH /opt/homebrew/bin /opt/homebrew/sbin
        end
      '';

      # nix-darwin can't change an existing user's login shell via users.users.<name>.shell
      # without putting the user under users.knownUsers (maintainers disagree on safety of
      # doing that for the primary/admin user). dscl directly is the recommended workaround.
      # Must use extraActivation (a fixed slot wired into activate); arbitrary attr names
      # under system.activationScripts are silently ignored.
      system.activationScripts.extraActivation.text = ''
        /usr/bin/dscl . -create /Users/${username} UserShell /run/current-system/sw/bin/fish
      '';
    };

  flake.aspects.fish.nixos =
    { pkgs, ... }:
    {
      programs.fish.enable = true;
      environment.shells = [ pkgs.fish ];
    };

  flake.aspects.fish.nvf.vim.languages.fish.enable = true;

  flake.aspects.fish.homeManager = {

    programs.fish = {
      enable = true;

      interactiveShellInit = ''
        set fish_greeting
      '';

      functions = {
        mkcd = {
          description = "Create a directory and cd into it";
          body = "mkdir -p $argv[1]; and cd $argv[1]";
        };
      };

      shellAliases.edit = "sudo -e";
    };
  };
}
