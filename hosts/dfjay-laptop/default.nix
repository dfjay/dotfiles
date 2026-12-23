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
    blender
    idea
    ollama
    games
    rclone
    web3
  ];

  config =
    {
      lib,
      pkgs,
      username,
      ...
    }:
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
            "if" = "test %{app-bundle-id} = org.torproject.torbrowser";
            check-further-callbacks = true;
            run = "layout floating";
          }
        ];

        workspace-to-monitor-force-assignment =
          lib.genAttrs [ "1" "2" "3" "4" ] (_: [
            "DELL U4025QW"
            "built-in"
            "main"
          ])
          // lib.genAttrs [ "5" "6" "7" ] (_: [
            "DELL U4025QW"
            "DELL U2725QE"
            "main"
          ])
          // lib.genAttrs [ "8" "9" ] (_: [
            "SU13TO"
            "DELL U2725QE"
            "built-in"
          ]);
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
