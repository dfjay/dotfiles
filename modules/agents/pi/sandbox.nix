{ aspects, ... }:

{
  # Sharing the option does not install Pi or run nono.
  flake.aspects.pi-options.homeManager =
    { lib, pkgs, ... }:
    {
      options.dotfiles.pi.prepareSession = lib.mkOption {
        type = lib.types.lines;
        default = "";
        description = "Trusted setup before nono starts. Populate the fresh $sessionDir, never read project scripts.";
      };
      options.dotfiles.pi.sandbox = lib.mkOption {
        type = (pkgs.formats.json { }).type;
        default = { };
        # Several integrations may independently need the same domain.
        apply =
          profile:
          if profile ? network.allow_domain then
            lib.recursiveUpdate profile { network.allow_domain = lib.unique profile.network.allow_domain; }
          else
            profile;
        description = "Nono profile for Pi. Use paths, never secret values (stored in the Nix store).";
      };
    };

  flake.aspects.pi.includes = [
    aspects.pi-options
    aspects.sandbox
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
      json = pkgs.formats.json { };
      pi = config.programs.pi-coding-agent;
      cache = "${config.xdg.cacheHome}/agent-sandbox";
      profile = json.generate "pi-nono.json" config.dotfiles.pi.sandbox;
      inherit (config.dotfiles.pi) prepareSession;
    in
    {
      config = lib.mkIf pi.enable {
        home.packages = [ pkgs.nono ];

        dotfiles.pi.integrations = {
          git-tools = lib.mkDefault [
            "github"
            "ssh"
          ];
          gpg = lib.mkDefault [ "signing" ];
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

        programs.pi-coding-agent.package = pkgs.writeShellScriptBin "pi" ''
          set -eu
          if [[ . -ef "$HOME" || . -ef / ]]; then
            echo "pi: start in a project directory, not home or /" >&2
            exit 1
          fi
          sessionDir=$(${pkgs.coreutils}/bin/mktemp -d --tmpdir pi.XXXXXXXX)
          trap '${pkgs.coreutils}/bin/rm -rf -- "$sessionDir"' EXIT
          (umask 077; ${pkgs.coreutils}/bin/mkdir -p -- ${lib.escapeShellArg cache} "$sessionDir/tmp")

          # Keep nono's logs off Pi's TUI. Only rotate our own daily logs.
          logFile=''${NONO_LOG_FILE:-}
          if [[ -z $logFile ]]; then
            logDir=${lib.escapeShellArg "${config.xdg.stateHome}/pi"}
            (umask 077; ${pkgs.coreutils}/bin/mkdir -p -- "$logDir")
            logFile="$logDir/nono-$(${pkgs.coreutils}/bin/date +%F).log"
            ${pkgs.findutils}/bin/find "$logDir" -maxdepth 1 -ignore_readdir_race -regextype posix-extended \
              -type f -regex '.*/nono-[0-9]{4}-[0-9]{2}-[0-9]{2}\.log' -mtime +6 -delete
          fi

          export NONO_NO_UPDATE_CHECK=1 NONO_NO_SAVE_PROMPT=1
          nonoArgs=(run --log-file "$logFile" --profile ${profile} --allow-cwd --allow "$sessionDir/tmp")
          ${lib.optionalString (prepareSession != "") ''
            nonoArgs+=(--read "$sessionDir")
            ${prepareSession}
          ''}
          # Set temp paths inside the sandbox, not for nono or the host setup.
          ${lib.getExe pkgs.nono} "''${nonoArgs[@]}" -- \
            ${pkgs.coreutils}/bin/env "TMPDIR=$sessionDir/tmp" "JAVA_TOOL_OPTIONS=-Djava.io.tmpdir=\"$sessionDir/tmp\"" \
            ${lib.getExe pkgs.pi-coding-agent} "$@"
        '';
      };
    };
}
