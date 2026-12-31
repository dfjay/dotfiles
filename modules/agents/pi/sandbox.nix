{ aspects, ... }:
{
  flake.aspects.pi.includes = [ aspects.sandbox ];
  flake.aspects.pi.sandbox.domains = [
    "pi.dev"
    "api.openai.com"
    "auth.openai.com"
    "chatgpt.com"
  ];

  flake.aspects.pi.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux;
      pi = config.programs.pi-coding-agent;
      cache = "${config.xdg.cacheHome}/agent-sandbox";
    in
    {
      config = lib.mkIf pi.enable {
        # Only selected aspects can supply these grants. Override a list per host to opt out.
        dotfiles.pi.integrations = {
          context7 = lib.mkDefault [ "cli" ];
          git = lib.mkDefault [
            "github"
            "ssh"
            "worktree"
          ];
          gpg = lib.mkDefault [ "signing" ];
          engram = lib.mkDefault [ "session" ];
          rex = lib.mkDefault [ "control" ];
        };

        dotfiles.pi.sandbox = {
          extends = "default";
          meta.name = "pi-local";
          workdir.access = "readwrite";
          security.session_socket_auth = true;
          groups = {
            include = [
              "nix_runtime"
              "git_config"
              "unlink_protection"
            ];
            # The stock macOS groups expose /private and writable /var/folders,
            # including the sops-nix runtime directory. Use a private temp dir.
            exclude = lib.optionals isDarwin [
              "system_read_macos"
              "system_write_macos"
            ];
          };

          filesystem = {
            allow = [
              pi.configDir
              cache
            ];
            read = [
              "${config.home.homeDirectory}/.agents/skills"
            ]
            ++ lib.optionals isLinux [ "/nix/var/nix/db" ]
            ++ lib.optionals isDarwin [
              "/bin"
              "/sbin"
              "/usr"
              "/etc"
              "/dev"
              "/System/Library"
              "/Library/Developer"
              "/Library/Frameworks"
              "/Applications"
              "/var/db"
            ];
            write = lib.optionals isDarwin [
              "/dev/null"
              "/dev/tty"
            ];
            # Nix probes Rosetta during startup, even for native builds.
            read_file = lib.optionals isDarwin [ "/Library/Apple/usr/libexec/oah/libRosettaRuntime" ];
            unix_socket = lib.optionals isDarwin [ "/nix/var/nix/daemon-socket/socket" ];
            deny = lib.optionals isDarwin [ "/var/run/docker.sock" ];
          };

          linux = lib.mkIf isLinux {
            af_unix_mediation = "pathname";
            isolate = {
              network = true;
              loopback = true;
            };
          };

          network = {
            # Unknown destinations require a terminal approval, not a profile edit.
            approval_backends.review.type = "terminal";
            approval_defaults.backend = "review";
          };

          environment = {
            allow_vars = [
              "HOME"
              "USER"
              "LOGNAME"
              "PATH"
              "SHELL"
              "TERM*"
              "COLORTERM"
              "LANG"
              "LC_*"
              "EDITOR"
              "JAVA_HOME"
              "SSL_CERT_FILE"
              "NIX_SSL_CERT_FILE"
            ];
            set_vars = {
              PI_CODING_AGENT_DIR = pi.configDir;
              PI_CLIPBOARD_OSC52 = "1";
              PI_SKIP_VERSION_CHECK = "1";
              # Only the Mac uses the daemon; keep Linux on the read-only local store.
              NIX_REMOTE = if isDarwin then "daemon" else "local?read-only=true";
              NIX_CONFIG = lib.mkIf isLinux "extra-experimental-features = read-only-local-store";
              XDG_CACHE_HOME = cache;
              GRADLE_USER_HOME = "${cache}/gradle";
              GOCACHE = "${cache}/go-build";
              GOMODCACHE = "${cache}/go-mod";
              GOLANGCI_LINT_CACHE = "${cache}/golangci-lint";
              npm_config_cache = "${cache}/npm";
            };
          };
        };
      };
    };
}
