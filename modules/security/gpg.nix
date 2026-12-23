{ aspects, ... }:

{
  flake.aspects.gpg.includes = [ aspects.pi-options ];
  flake.aspects.gpg.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (pkgs.stdenv.hostPlatform) isDarwin;
      inherit (config.programs) git gpg;
      enabled =
        config.programs.pi-coding-agent.enable
        && git.enable
        && git.signing.key != null
        && (git.signing.format == null || git.signing.format == "openpgp");
      socketDir = if isDarwin then gpg.homedir else "$XDG_RUNTIME_DIR/gnupg";
      extra = "${socketDir}/S.gpg-agent.extra";
      ssh = "${socketDir}/S.gpg-agent.ssh";
      sockets = [
        extra
        ssh
      ];
    in
    {
      programs.gpg.enable = true;
      services.gpg-agent.enable = true;
      services.gpg-agent.enableSshSupport = true;
      services.gpg-agent.enableExtraSocket = lib.mkIf enabled true;

      dotfiles.pi = lib.mkIf enabled {
        prepareSession = ''
          ${lib.optionalString isDarwin ''
            ${gpg.package}/bin/gpgconf --homedir ${lib.escapeShellArg gpg.homedir} --launch gpg-agent
          ''}
          # Export only the configured public certificate, never the host trustdb or key stubs.
          ${pkgs.coreutils}/bin/mkdir -m700 "$sessionDir/gnupg"
          ${gpg.package}/bin/gpg --homedir ${lib.escapeShellArg gpg.homedir} --no-options --batch \
            --no-autostart --export ${lib.escapeShellArg git.signing.key} > "$sessionDir/gnupg/pubring.gpg"
          if [[ ! -s "$sessionDir/gnupg/pubring.gpg" ]]; then
            echo 'pi: Git signing certificate missing from the host keyring' >&2
          fi
          echo no-autostart > "$sessionDir/gnupg/gpg.conf"
          ${pkgs.coreutils}/bin/ln -s "${extra}" "$sessionDir/gnupg/S.gpg-agent"
          export GNUPGHOME="$sessionDir/gnupg"
          nonoArgs+=(--allow "$GNUPGHOME")
        '';

        sandbox = {
          filesystem.unix_socket = sockets;
          # Only these two sockets are exceptions to deny_credentials on macOS.
          filesystem.bypass_protection = lib.optionals isDarwin sockets;
          environment.allow_vars = [ "GNUPGHOME" ];
          environment.set_vars.SSH_AUTH_SOCK = ssh;
        };
      };

      home.packages = with pkgs; [
        gopass
        gpg-tui
      ];
    };

  flake.aspects.gpg.nixos =
    { ... }:
    {
      services.gnome.gcr-ssh-agent.enable = false;
    };
}
