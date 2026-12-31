{
  inputs,
  config,
  lib,
  ...
}:
{
  perSystem =
    { pkgs, ... }:
    let
      inherit (pkgs.stdenv.hostPlatform) isDarwin;
      hosts = if isDarwin then inputs.self.darwinConfigurations else inputs.self.nixosConfigurations;
      workstation = hosts.${if isDarwin then "dfjay-laptop" else "dfjay-desktop"};
      home = workstation.config.home-manager.users.dfjay;
      profile = home.dotfiles.pi.sandbox;
      json = pkgs.formats.json { };

      # Try the published modules without the workstation or its private inputs.
      hm = config.flake.modules.homeManager;
      evaluate =
        modules:
        (inputs.home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          modules = [
            {
              home = {
                username = "check";
                homeDirectory = if isDarwin then "/Users/check" else "/home/check";
                stateVersion = "26.05";
              };
            }
          ]
          ++ modules;
        }).config;
      go = evaluate [ hm.go ];
      rex = evaluate [ hm.rex ];
      gpg = evaluate [ hm.gpg ];
      pi = evaluate [
        hm.pi
        hm.go
        hm.engram
      ];
      claude = evaluate [
        hm.claude
        hm.engram
      ];
      # Import through two branches and disable otherwise available integrations.
      restricted = evaluate [
        hm.pi
        hm.context7
        hm.rex
        {
          imports = [
            hm.go
            hm.engram
          ];
        }
        {
          imports = [
            hm.go
            hm.engram
          ];
          sops.age.keyFile = "/fixture/age-key";
          dotfiles.pi.integrations = {
            context7 = [ ];
            rex = [ ];
            engram = [ ];
          };
          dotfiles.sandbox.requests = [
            {
              owner = "fixture";
              environment.set.CHECK = "not-for-inventory";
              integrations.ssh.nono.filesystem.unix_socket = [ "/unexpected.sock" ];
            }
          ];
          programs.mcp = {
            enable = true;
            servers.example = {
              command = "example";
              env.TEST.file = "/unrelated-token";
            };
          };
        }
      ];
      # Force the value: submodule option validation is lazy.
      rejects =
        fields:
        let
          example = evaluate [
            hm.pi
            { dotfiles.sandbox.requests = [ (fields // { owner = "fixture"; }) ]; }
          ];
        in
        !(builtins.tryEval (builtins.deepSeq example.dotfiles.pi.sandbox true)).success;
      denied = restricted.dotfiles.pi.sandbox;
      isolated = pi.dotfiles.pi.sandbox;
      packages = pi.programs.pi-coding-agent.settings.packages;
    in
    {
      checks.sandbox-composition =
        assert go.programs.go.enable && !go.programs.pi-coding-agent.enable;
        assert !(go.programs ? nvf);
        assert !rex.programs.pi-coding-agent.enable;
        assert gpg.programs.gpg.enable && !gpg.programs.pi-coding-agent.enable;
        assert pi.programs.pi-coding-agent.enable && !pi.programs.claude-code.enable;
        assert claude.programs.claude-code.enable && !claude.programs.pi-coding-agent.enable;
        assert claude.programs.claude-code.mcpServers ? engram;
        assert packages == lib.unique packages;
        assert lib.any (lib.hasPrefix "npm:gentle-engram@") packages;
        assert lib.elem "proxy.golang.org" isolated.network.allow_domain;
        assert !(lib.elem "context7.com" isolated.network.allow_domain);
        assert !(isolated ? command_policies);
        assert rejects { domains = [ "*" ]; };
        assert rejects { paths.write = [ pi.home.homeDirectory ]; };
        assert rejects { paths.read = [ "${pi.home.homeDirectory}/.ssh" ]; };
        assert !(denied ? command_policies);
        assert !(lib.elem "REX_BLOCK" denied.environment.allow_vars);
        assert !(denied.environment.set_vars ? ENGRAM_BIN);
        assert !(lib.elem "/unexpected.sock" denied.filesystem.unix_socket);
        assert !(lib.elem "/unrelated-token" denied.filesystem.read_file);
        assert !(lib.elem restricted.sops.secrets.context7_api_key.path denied.filesystem.read_file);
        assert !(lib.elem "context7.com" denied.network.allow_domain);
        assert denied.environment.set_vars.CHECK == "not-for-inventory";
        assert !(lib.hasInfix "not-for-inventory" (builtins.toJSON restricted.dotfiles.pi.inventory));
        assert lib.count (request: request.owner == "go") restricted.dotfiles.sandbox.requests == 1;
        assert
          restricted.dotfiles.pi.inventory.go.domains == [
            "proxy.golang.org"
            "sum.golang.org"
          ];
        pkgs.runCommand "sandbox-composition" { } "touch $out";

      checks.sandbox-worktree =
        let
          gitPaths = lib.filter (lib.hasPrefix "@git:");
          gitOnly = {
            # The fixture lives under the builder's TMPDIR, not a real checkout.
            groups.exclude = profile.groups.exclude ++ lib.optional (!isDarwin) "system_write_linux";
            filesystem.allow = gitPaths profile.filesystem.allow;
          };
        in
        assert gitPaths profile.filesystem.allow == [ "@git:common-dir" ];
        assert gitPaths profile.filesystem.read == [ ];
        assert gitPaths isolated.filesystem.allow == [ ];
        pkgs.runCommand "sandbox-worktree"
          {
            nativeBuildInputs = [
              pkgs.gitMinimal
              pkgs.nono
              pkgs.jq
            ];
          }
          ''
            export HOME="$TMPDIR/home" NONO_NO_UPDATE_CHECK=1
            mkdir -p "$HOME"
            git init -q -b main repo
            git -C repo -c user.name=check -c user.email=check@example.org commit -qm init --allow-empty
            git -C repo worktree add -q -b topic ../topic
            touch repo/main-only
            cd topic
            check() {
              nono why --json --profile ${json.generate "git-only.json" gitOnly} \
                --workdir "$PWD" --allow "$PWD" --path "$1" --op "$2" |
                jq -e --arg expected "$3" '.status == $expected'
            }
            check "$(git rev-parse --absolute-git-dir)/index" write allowed
            check "$(git rev-parse --path-format=absolute --git-common-dir)/objects" write allowed
            check "$PWD/../repo/main-only" read denied
            touch "$out"
          '';

      checks.sandbox-policy =
        assert profile.security.session_socket_auth;
        assert !(home.programs.mcp.servers ? context7);
        assert !(home.programs.claude-code.mcpServers ? context7);
        assert
          home.programs.claude-code.skills.find-docs == home.home.file.".agents/skills/find-docs".source;
        assert lib.elem home.sops.secrets.context7_api_key.path profile.filesystem.read_file;
        assert !(profile.environment.set_vars ? CONTEXT7_API_KEY);
        assert home.dotfiles.pi.inventory.context7.domains == [ "context7.com" ];
        assert profile.network.allow_domain == lib.unique profile.network.allow_domain;
        assert !(lib.elem "*" profile.network.allow_domain);
        assert !(profile.network.allow_all or false);
        assert profile.network.approval_backends.review.type == "terminal";
        assert lib.all (
          path:
          !(lib.elem path [
            "/"
            home.home.homeDirectory
            "${home.home.homeDirectory}/.ssh"
            "${home.home.homeDirectory}/Library"
          ])
        ) (profile.filesystem.allow ++ profile.filesystem.read ++ profile.filesystem.write);
        assert lib.all (
          socket:
          lib.elem socket [
            "/nix/var/nix/daemon-socket/socket"
            "${home.programs.gpg.homedir}/S.gpg-agent.extra"
            "${home.programs.gpg.homedir}/S.gpg-agent.ssh"
            "$XDG_RUNTIME_DIR/gnupg/S.gpg-agent.extra"
            "$XDG_RUNTIME_DIR/gnupg/S.gpg-agent.ssh"
          ]
        ) profile.filesystem.unix_socket;
        assert lib.all (name: name == "unix_socket" || !lib.hasPrefix "unix_socket" name) (
          builtins.attrNames profile.filesystem
        );
        assert isDarwin || profile.linux.af_unix_mediation == "pathname";
        assert !isDarwin || profile.command_policies.credentials.rex.mode == "connect";
        assert
          !isDarwin || profile.command_policies.commands.rex.from.session.invocation_policy.default == "deny";
        assert !isDarwin || profile.command_policies.approval_backends.review.type == "terminal";
        assert
          !isDarwin
          ||
            home.dotfiles.pi.inventory.rex.approvalRequired == [
              "ls"
              "split"
              "capture"
              "send"
              "send-key"
            ];
        assert (profile ? command_policies.commands.rex) == isDarwin;
        assert (lib.elem "REX_BLOCK" profile.environment.allow_vars) == isDarwin;
        assert profile.network.custom_credentials.github.credential_key == "cmd://github";
        assert !(profile.environment.set_vars ? GH_TOKEN);
        assert
          lib.sort builtins.lessThan profile.network.allow_domain == lib.sort builtins.lessThan (
            lib.unique (lib.concatMap (entry: entry.domains) (lib.attrValues home.dotfiles.pi.inventory))
          );
        pkgs.runCommand "sandbox-policy"
          {
            nativeBuildInputs = [
              pkgs.nono
              pkgs.jq
            ];
            NONO_NO_UPDATE_CHECK = "1";
          }
          ''
            export HOME="$TMPDIR"
            nono profile validate --strict ${json.generate "pi-nono.json" profile}
            ${lib.optionalString isDarwin ''
              # why resolves filesystem grants; test argv without host paths or secrets.
              check() {
                local expected=$1
                shift
                nono why --json --profile ${
                  json.generate "rex-policy.json" { inherit (profile) command_policies; }
                } \
                  --command rex -- "$@" | jq -e --arg expected "$expected" '.status == $expected'
              }
              check allowed whoami --json
              check approval_required split -b demo -- btop
              check approval_required capture -b demo --trim
              check approval_required send -b demo hello
              check approval_required send-key -b demo enter
              check denied send hello
              check denied send-key enter
              check denied api list
              check denied server stop
            ''}
            touch "$out"
          '';
    };
}
