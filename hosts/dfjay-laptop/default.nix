{ inputs, aspects, ... }:
let
  # The private input still exports a bundle of per-platform modules.
  spectrum = import "${inputs.spectrum}/spectrum.nix";
in
{
  system = "aarch64-darwin";
  user = "dfjay";
  useremail = "mail@dfjay.com";

  darwinStateVersion = 7;
  homeStateVersion = "27.05";

  aspects = with aspects; [
    workstation
    aerospace
    macos
    smudge
    idea
    ollama
    games
    rclone
    web3
  ];

  config =
    { pkgs, username, ... }:
    {
      imports = [ (spectrum.darwinModule or { }) ];

      home-manager.users.${username} = {
        imports = [ (spectrum.homeModule or { }) ];
        sops.age.keyFile = "/Users/${username}/.config/sops/age/keys.txt";
        sops.secrets."netrc" = {
          sopsFile = ../../secrets/personal.yaml;
          path = "/Users/${username}/.netrc";
        };

        home.packages = with pkgs; [
          # CLI
          caligula
          container
          gcx
          gitlab-ci-ls
          glab
          k6
          protobuf
          sing-box
          squawk
          xh
          yq-go
        ];
      };

      services.aerospace.settings = {
        on-window-detected = [
          {
            "if".app-id = "com.mitchellh.ghostty";
            check-further-callbacks = true;
            run = "layout floating";
          }
          {
            "if".app-id = "org.torproject.torbrowser";
            check-further-callbacks = true;
            run = "layout floating";
          }
        ];

        workspace-to-monitor-force-assignment = {
          "1" = [
            "DELL U4025QW"
            "built-in"
            "main"
          ];
          "2" = [
            "DELL U4025QW"
            "built-in"
            "main"
          ];
          "3" = [
            "DELL U4025QW"
            "built-in"
            "main"
          ];
          "4" = [
            "DELL U4025QW"
            "built-in"
            "main"
          ];
          "5" = [
            "DELL U4025QW"
            "DELL U2725QE"
            "main"
          ];
          "6" = [
            "DELL U4025QW"
            "DELL U2725QE"
            "main"
          ];
          "7" = [
            "DELL U4025QW"
            "DELL U2725QE"
            "main"
          ];
          "8" = [
            "SU13TO"
            "DELL U2725QE"
            "built-in"
          ];
          "9" = [
            "SU13TO"
            "DELL U2725QE"
            "built-in"
          ];
        };
      };

      environment.variables.EDITOR = "nvim";

      homebrew = {
        enable = true;

        onActivation = {
          autoUpdate = true;
          upgrade = true;
          cleanup = "zap";
        };

        masApps = {
          "Keynote" = 361285480;
          "Logic Pro" = 634148309;
          "Numbers" = 361304891;
          "Pages" = 361309726;
          "TestFlight" = 899247664;
          "Xcode" = 497799835;
        };

        brews = [ ];

        casks = [
          "brave-browser"
          "cryptomator"
          "draw-things"
          "element"
          "iina"
          "kde-connect"
          "loopback"
          "lulu"
          "mos"
          "netnewswire"
          "sfm"
          "signal"
          "soundsource"
          "tableplus"
          "telegram-desktop"
          "tor-browser"
          "tuta-mail"
        ];
      };
    };
}
