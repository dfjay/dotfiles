{
  flake.aspects.rex.darwin = {
    homebrew.casks = [ "rex-app" ];
  };

  flake.aspects.rex.homeManager = { config, lib, ... }: {
    xdg.configFile."rex/init.lua".text = ''
      rex.bind("cmd+d", "pane.split", { direction = "right" })
      rex.bind("cmd+shift+d", "pane.split", { direction = "down" })
    '';

    # The stub from `rex skill setup` reads the guide from the installed CLI.
    home.file.".agents/skills/rex".source = ./rex;
    programs.claude-code.skills.rex = lib.mkIf config.programs.claude-code.enable ./rex;
  };

  flake.aspects.rex.sandbox =
    {
      homeConfig,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (pkgs.stdenv.hostPlatform) isDarwin isAarch64;
      homebrew = if isAarch64 then "/opt/homebrew" else "/usr/local";
      whoami.argv.exact = [
        "whoami"
        "--json"
      ];
      review = [
        {
          argv.exact = [
            "ls"
            "--json"
          ];
          reason = "List sessions on your Rex server";
        }
        {
          argv.prefix = [ "split" ];
          reason = "Start a terminal outside the Pi sandbox as your macOS user";
        }
        {
          argv.prefix = [ "capture" ];
          reason = "Read the selected terminal's screen and scrollback";
        }
        # Require the skill's explicit -b form instead of targeting the focused terminal.
        {
          argv.prefix = [
            "send"
            "-b"
          ];
          reason = "Send text to a running terminal outside Pi (omitted text reads stdin)";
        }
        {
          argv.prefix = [
            "send-key"
            "-b"
          ];
          reason = "Send keys to a running terminal outside Pi, possibly confirming a pending action";
        }
      ];
    in
    {
      integrations.control = lib.mkIf isDarwin {
        approvalRequired = map (rule: builtins.head (rule.argv.prefix or rule.argv.exact)) review;
        environment.allow = [ "REX_BLOCK" ];
        nono.command_policies = {
          approval_backends.review.type = "terminal";
          approval_defaults.backend = "review";
          credentials.rex = {
            type = "local-socket";
            path = "${homeConfig.home.homeDirectory}/Library/Application Support/rex/server.sock";
            mode = "connect";
          };
          commands.rex = {
            executable = "${homebrew}/bin/rex";
            from.session = {
              sandbox = { };
              invocation_policy = {
                default = "deny";
                allow = [
                  whoami
                  { argv.exact = [ "--help" ]; }
                  { argv.exact = [ "version" ]; }
                  {
                    argv.exact = [
                      "__internal"
                      "skill"
                      "--feature-session-naming=false"
                    ];
                  }
                ];
                approve = review;
              };
            };
            # Keep the socket out of Pi and local commands (the skill also works before Rex starts).
            intercept = map ({ argv, ... }: {
              match = { inherit argv; };
              action.type = "passthrough";
              sandbox = {
                use_credentials = [ "rex" ];
                argv_prepend = [ "--autostart=false" ];
                environment.allow_vars = [ "REX_BLOCK" ];
                environment.set_vars.HOME = homeConfig.home.homeDirectory;
              };
            }) ([ whoami ] ++ review);
          };
        };
      };
    };
}
