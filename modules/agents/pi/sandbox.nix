{ aspects, ... }:

{
  # Sharing the option does not install Pi or run nono.
  flake.aspects.pi-options.homeManager =
    { lib, pkgs, ... }:
    {
      options.dotfiles.pi.sandbox = lib.mkOption {
        type = (pkgs.formats.json { }).type;
        default = { };
        description = "Nono profile for Pi. Use paths, never secret values (stored in the Nix store).";
      };
    };

  flake.aspects.pi.includes = [ aspects.pi-options ];
  flake.aspects.pi.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux;
      json = pkgs.formats.json { };
      pi = config.programs.pi-coding-agent;
      cache = "${config.xdg.cacheHome}/agent-sandbox";
      profile = json.generate "pi-nono.json" config.dotfiles.pi.sandbox;
    in
    {
      config = lib.mkIf pi.enable {
        home.packages = [ pkgs.nono ];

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
              "/nix/var/nix/db"
            ]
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
            deny = lib.optionals isDarwin [
              "/nix/var/nix/daemon-socket/socket"
              "/var/run/docker.sock"
            ];
          };

          linux = lib.mkIf isLinux {
            af_unix_mediation = "pathname";
            isolate = {
              network = true;
              loopback = true;
            };
          };

          network = {
            # nono filters proxy destinations by host, not by port.
            allow_domain = [
              "pi.dev"
              "api.openai.com"
              "auth.openai.com"
              "chatgpt.com"
            ];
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
              # Read the local database without giving the session a trusted daemon.
              NIX_REMOTE = "local?read-only=true";
              NIX_CONFIG = "extra-experimental-features = read-only-local-store";
              XDG_CACHE_HOME = cache;
              TMPDIR = "${cache}/tmp";
              JAVA_TOOL_OPTIONS = "-Djava.io.tmpdir=${cache}/tmp";
              GRADLE_USER_HOME = "${cache}/gradle";
              GOCACHE = "${cache}/go-build";
              GOMODCACHE = "${cache}/go-mod";
              GOLANGCI_LINT_CACHE = "${cache}/golangci-lint";
              npm_config_cache = "${cache}/npm";
            };
          };
        };

        programs.pi-coding-agent.package = pkgs.writeShellScriptBin "pi" ''
          set -eu
          if [[ . -ef "$HOME" || . -ef / ]]; then
            echo "pi: start in a project directory, not home or /" >&2
            exit 1
          fi
          (umask 077; ${lib.getExe' pkgs.coreutils "mkdir"} -p -- ${lib.escapeShellArg "${cache}/tmp"})
          export NONO_NO_UPDATE_CHECK=1 NONO_NO_SAVE_PROMPT=1
          exec ${lib.getExe pkgs.nono} run --profile ${profile} --allow-cwd -- \
            ${lib.getExe pkgs.pi-coding-agent} "$@"
        '';
      };
    };
}
