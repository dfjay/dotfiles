{
  flake.aspects.pi.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cache = "${config.xdg.cacheHome}/agent-sandbox";
      profile = (pkgs.formats.json { }).generate "pi-nono.json" config.dotfiles.pi.sandbox;
      inherit (config.dotfiles.pi) prepareSession;
    in
    {
      options.dotfiles.pi.prepareSession = lib.mkOption {
        type = lib.types.lines;
        default = "";
        description = "Trusted setup before nono starts. Populate the fresh $sessionDir, never read project scripts.";
      };

      config = lib.mkIf config.programs.pi-coding-agent.enable {
        home.packages = [ pkgs.nono ];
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
