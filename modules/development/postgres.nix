{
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
      imports = [
        (
          { options, ... }:
          {
            config = lib.optionalAttrs (options.programs ? nvf) {
              programs.nvf.settings.vim = {
                lsp.enable = true;
                languages.sql = {
                  enable = true;
                  format.enable = false;
                  extraDiagnostics.enable = false;
                };
              };
            };
          }
        )
      ];

      options.postgres.services = lib.mkOption {
        default = { };
        description = ''
          libpq connection services, written to ~/.pg_service.conf and usable
          as `psql service=<name>`. Passwords come from sops secrets and are
          rendered into ~/.pgpass, which psql, pgcli and IDEA all read.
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

          programs.pgcli = {
            enable = true;

            settings.main = {
              destructive_statements_require_transaction = true;
              auto_expand = true;
              syntax_style = "monokai";
              less_chatty = true;
            };
          };
        }
      ];
    };
}
