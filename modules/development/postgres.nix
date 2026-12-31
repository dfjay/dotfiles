{
  flake.aspects.postgres.nvf.vim.languages.sql = {
    enable = true;
    format.enable = false;
    extraDiagnostics.enable = false;
  };

  flake.aspects.postgres.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      services = config.postgres.services;
      withPassword = lib.filterAttrs (_: s: s.passwordSecret != null) services;

      serviceSection = name: s: ''
        [${name}]
        host=${s.host}
        port=${toString s.port}
        dbname=${s.dbname}
        user=${s.user}
      '';

      # libpq matches .pgpass lines on host:port:database:username.
      pgpassLine =
        s:
        "${s.host}:${toString s.port}:${s.dbname}:${s.user}:${config.sops.placeholder.${s.passwordSecret}}";
    in
    {
      options.postgres.services = lib.mkOption {
        default = { };
        description = ''
          libpq connection services, written to ~/.pg_service.conf and usable
          as `psql service=<name>`. Passwords come from sops secrets and are
          rendered into ~/.pgpass, which psql and IDEA both read.
        '';
        type = lib.types.attrsOf (
          lib.types.submodule {
            options = {
              host = lib.mkOption { type = lib.types.str; };
              port = lib.mkOption {
                type = lib.types.port;
                default = 5432;
              };
              dbname = lib.mkOption { type = lib.types.str; };
              user = lib.mkOption { type = lib.types.str; };
              passwordSecret = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = "Name of the sops secret holding the password.";
              };
            };
          }
        );
      };

      config = lib.mkMerge [
        (lib.mkIf (services != { }) {
          home.file.".pg_service.conf".text = lib.concatStringsSep "\n" (
            lib.mapAttrsToList serviceSection services
          );
        })

        (lib.mkIf (withPassword != { }) {
          sops.templates.pgpass = {
            path = "${config.home.homeDirectory}/.pgpass";
            mode = "0600";
            content = lib.concatMapStrings (s: pgpassLine s + "\n") (lib.attrValues withPassword);
          };
        })

        {
          home.packages = [ pkgs.postgresql ];

          home.file.".psqlrc".text = ''
            \set HISTCONTROL ignoredups
            \set HISTSIZE 10000
            \set HISTFILE ~/.psql_history-:DBNAME
            \set COMP_KEYWORD_CASE upper
            \set PROMPT1 '%n@%M:%/%x%# '

            \if :{?psql_interactive}
              \set QUIET 1
              \x auto
              \pset linestyle unicode
              \pset border 2
              \pset null '∅'
              \timing on
              \unset QUIET
            \endif
          '';

          # psql also reads .psqlrc for -c and -f, even when both streams are TTYs.
          programs.fish.functions.psql = lib.mkIf config.programs.fish.enable {
            wraps = "psql";
            body = ''
              set -l opts
              # Include combined short options such as -Atc.
              set -l batch '^(-[1abeEnsSAHtxz0wW]*[cfloq]|--(command|file|list|output|quiet)(=|$))'
              if status is-interactive; and isatty stdin; and isatty stdout; and not string match -qr -- $batch $argv
                  set opts --set=psql_interactive=1
              end
              command psql $opts $argv
            '';
          };
        }
      ];
    };
}
