{
  flake.aspects.git-tools.sandbox =
    {
      homeConfig,
      lib,
      pkgs,
      ...
    }:
    let
      extraHosts = homeConfig.dotfiles.pi.git.extraKnownHosts;
      gitHosts = {
        "github.com" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
        "gitlab.com" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAfuCHKVTjquxvt6CM6tdG4SLp1Btn/nOeHHE5UOzRdf";
        "codeberg.org" = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIVIC02vnjFyL+I4RHfvIGNtOgJMe769VTF1VR4EB3ZB";
      };
      knownHosts = pkgs.writeText "pi-known-hosts" (
        lib.concatStrings (lib.mapAttrsToList (host: key: "${host} ${key}\n") gitHosts)
      );
      # OpenSSH ignores HTTPS_PROXY. Use nono's authenticated CONNECT tunnel,
      # keeping the session token off the command line and out of the store.
      proxy = pkgs.writeShellScript "pi-ssh-connect" ''
        set -eu
        endpoint=''${HTTPS_PROXY##*@}
        endpoint=''${endpoint%/}
        [[ $1 =~ ^[a-zA-Z0-9.-]+$ && $2 == 22 ]] || exit 1
        # socat seeks in the auth file. Bash 5.1+ otherwise uses a pipe for <<<.
        BASH_COMPAT=50
        exec ${lib.getExe pkgs.socat} STDIO \
          "PROXY:''${endpoint%:*}:$1:$2,proxyport=''${endpoint##*:},proxy-authorization-file=/dev/fd/3" \
          3<<< "nono:$NONO_PROXY_TOKEN"
      '';
      sshConfig = pkgs.writeText "pi-ssh-config" ''
        Host *
          BatchMode yes
          IdentityFile none
          StrictHostKeyChecking yes
          GlobalKnownHostsFile ${knownHosts}
          UserKnownHostsFile ''${PI_GIT_KNOWN_HOSTS}
          ProxyCommand ${proxy} %h %p
      '';
    in
    {
      integrations.ssh = {
        domains = builtins.attrNames gitHosts ++ extraHosts;
        environment.allow = [ "PI_GIT_KNOWN_HOSTS" ];
        # OpenSSH uses $SHELL for ProxyCommand; don't run interactive shell startup files.
        environment.set.GIT_SSH_COMMAND = "SHELL=${pkgs.runtimeShell} ${pkgs.openssh}/bin/ssh -F ${sshConfig}";
      };
    };

  flake.aspects.git-tools.homeManager =
    {
      config,
      lib,
      pkgs,
      options,
      ...
    }:
    let
      extraHosts = config.dotfiles.pi.git.extraKnownHosts;
    in
    {
      options.dotfiles.pi.git.extraKnownHosts = lib.mkOption {
        type = lib.types.listOf (lib.types.strMatching "[a-zA-Z0-9][a-zA-Z0-9.-]*");
        default = [ ];
        apply = lib.unique;
        description = "Additional Git hosts to allow and look up in the user's verified SSH known_hosts.";
      };

      config = lib.optionalAttrs (options ? dotfiles.pi.prepareSession) {
        dotfiles.pi.prepareSession =
          lib.mkIf
            (
              config.programs.pi-coding-agent.enable
              && lib.elem "ssh" (config.dotfiles.pi.integrations.git-tools or [ ])
            )
            (
              ''
                export PI_GIT_KNOWN_HOSTS="$sessionDir/known_hosts"
              ''
              + lib.optionalString (extraHosts != [ ]) ''
                # Match hashed entries too; never expose the full host file to Pi.
                if [[ -r "$HOME/.ssh/known_hosts" ]]; then
                  for host in ${lib.escapeShellArgs extraHosts}; do
                    ${pkgs.openssh}/bin/ssh-keygen -F "$host" -f "$HOME/.ssh/known_hosts" >> "$PI_GIT_KNOWN_HOSTS" || true
                  done
                fi
              ''
            );
      };
    };
}
