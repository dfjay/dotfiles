let
  signingEnabled =
    git:
    git.enable
    && git.signing.key != null
    && (git.signing.format == null || git.signing.format == "openpgp");
  socketDirFor =
    pkgs: gpg: if pkgs.stdenv.hostPlatform.isDarwin then gpg.homedir else "$XDG_RUNTIME_DIR/gnupg";
in
{
  flake.aspects.gpg.sandbox =
    {
      homeConfig,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (homeConfig.programs) git gpg;
      socketDir = socketDirFor pkgs gpg;
      ssh = "${socketDir}/S.gpg-agent.ssh";
      sockets = [
        "${socketDir}/S.gpg-agent.extra"
        ssh
      ];
    in
    {
      integrations.signing = lib.mkIf (signingEnabled git) {
        nono.filesystem.unix_socket = sockets;
        # Only these two sockets are exceptions to deny_credentials on macOS.
        nono.filesystem.bypass_protection = lib.optionals pkgs.stdenv.hostPlatform.isDarwin sockets;
        environment.allow = [ "GNUPGHOME" ];
        environment.set.SSH_AUTH_SOCK = ssh;
      };
    };

  flake.aspects.gpg.homeManager =
    {
      config,
      lib,
      pkgs,
      options,
      ...
    }:
    let
      inherit (pkgs.stdenv.hostPlatform) isDarwin;
      inherit (config.programs) git gpg;
      enabled =
        config.programs.pi-coding-agent.enable
        && lib.elem "signing" (config.dotfiles.pi.integrations.gpg or [ ])
        && signingEnabled git;
      extra = "${socketDirFor pkgs gpg}/S.gpg-agent.extra";
    in
    {
      config = {
        programs.gpg.enable = true;
        services.gpg-agent.enable = true;
        services.gpg-agent.enableSshSupport = true;
        services.gpg-agent.enableExtraSocket = lib.mkIf enabled true;

        home.packages = with pkgs; [
          gopass
          gpg-tui
        ];
      }
      // lib.optionalAttrs (options ? dotfiles.pi.prepareSession) {
        dotfiles.pi.prepareSession = lib.mkIf enabled ''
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
      };
    };

  flake.aspects.gpg.nixos = {
    services.gnome.gcr-ssh-agent.enable = false;
  };
}
