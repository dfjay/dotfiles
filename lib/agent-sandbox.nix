{
  config,
  lib,
  pkgs,
}:
{
  name,
  launch,
  writablePaths ? [ ],
  environment ? { },
  allowLocalBinding ? false,
  allowMachLookup ? [ ],
  prepare ? "",
}:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux;
  inherit (config.xdg) cacheHome configHome dataHome;

  gpgHome = config.programs.gpg.homedir;
  piDir = config.programs.pi-coding-agent.configDir;
  sopsConfigDir = "${configHome}/sops-nix";
  # Tool caches go here, $HOME stays read-only.
  cacheDir = "${cacheHome}/agent-sandbox";
  # gh reads it on every start, so only writes are blocked.
  ghHosts = "${configHome}/gh/hosts.yml";
  # Like gh, glab can use its existing login but cannot change it.
  glabConfigDir = "${configHome}/glab-cli";

  inherit (config.programs) mcp;
  context7Key = mcp.servers.context7.env.CONTEXT7_API_KEY.file or null;
  mcpSecretFiles =
    lib.optional (mcp.enable && context7Key != null) context7Key
    ++ lib.optional (
      config ? sops.secrets.youtrack_mcp_token
    ) config.sops.secrets.youtrack_mcp_token.path;

  protectedPaths = [
    "~/.ssh"
    "~/.netrc"
    "~/.password-store"
    "${dataHome}/gopass"
    "${configHome}/sops"
    (config.sops.defaultSecretsMountPoint or "%r/secrets.d")
    "~/.claude/.credentials.json"
  ]
  # macOS signs through the agent socket, so only the key material is hidden.
  ++ (
    if isDarwin then
      [
        "${gpgHome}/private-keys-v1.d"
        "${gpgHome}/openpgp-revocs.d"
        "${gpgHome}/secring.gpg*"
      ]
    else
      [ gpgHome ]
  )
  ++ lib.optionals (name != "pi") [
    "${piDir}/auth.json"
    "${piDir}/mcp-auth.json"
  ]
  ++ lib.optionals isLinux [
    "/run/secrets"
    "/run/secrets.d"
  ];

  sandbox = (pkgs.formats.json { }).generate "${name}-srt.json" {
    allowPty = true;
    filesystem = {
      denyRead = protectedPaths;
      allowRead =
        mcpSecretFiles
        ++ lib.optionals isLinux [
          "${gpgHome}/pubring.kbx"
          "${gpgHome}/pubring.gpg"
        ];
      allowWrite = [
        "."
        cacheDir
      ]
      ++ writablePaths;
      denyWrite = protectedPaths ++ [
        sopsConfigDir
        ghHosts
        glabConfigDir
      ];
    };
    network = {
      allowedDomains = [ ];
      deniedDomains = [ ];
      # 10.0.0.0/8 stays open: the work VPN services (YouTrack, Nexus) live there.
      deniedResolvedAddresses = [
        "172.16.0.0/12"
        "192.168.0.0/16"
        "100.64.0.0/10"
        "fc00::/7"
      ];
      # SRT must resolve and check the destination itself, even with HTTP_PROXY set.
      parentProxy.noProxy = "*";
      allowUnixSockets = [
        "${gpgHome}/S.gpg-agent"
        # Lets Nix build. The daemon runs the builds, so this is the widest grant here.
        "/nix/var/nix/daemon-socket/socket"
      ];
      inherit allowLocalBinding allowMachLookup;
    };
  };

  # Go, npm and Gradle ignore XDG_CACHE_HOME on macOS.
  env = {
    NODE_USE_ENV_PROXY = "1";
    XDG_CACHE_HOME = cacheDir;
    GOCACHE = "${cacheDir}/go-build";
    GOMODCACHE = "${cacheDir}/go-mod";
    npm_config_cache = "${cacheDir}/npm";
    # Not ~/.gradle: its init.d scripts would run on the next unsandboxed build.
    GRADLE_USER_HOME = "${cacheDir}/gradle";
  }
  // environment;

  entrypoint = pkgs.writeShellScript "${name}-entrypoint" ''
    ${lib.toShellVars env}
    export ${toString (lib.attrNames env)}
    # On macOS glab otherwise falls back to ~/Library/Application Support.
    export GLAB_CONFIG_DIR="''${GLAB_CONFIG_DIR:-${glabConfigDir}}"
    ${lib.optionalString isDarwin ''
      # Verify with the CA bundle without granting the sandbox access to trustd.
      export GLAB_CA_CERT="''${GLAB_CA_CERT:-/etc/ssl/cert.pem}"
    ''}
    # On macOS the JVM's temp directory is outside the sandbox and ignores TMPDIR.
    export JAVA_TOOL_OPTIONS="''${JAVA_TOOL_OPTIONS:+$JAVA_TOOL_OPTIONS }-Djava.io.tmpdir=$TMPDIR"
    ${launch}
  '';

  runtimeDir =
    if isDarwin then
      "$(/usr/bin/getconf DARWIN_USER_TEMP_DIR)"
    else
      "\${XDG_RUNTIME_DIR:-/run/user/$(${lib.getExe' pkgs.coreutils "id"} -u)}";
in
pkgs.writeShellScriptBin name ''
  set -eu
  ${lib.getExe' pkgs.coreutils "mkdir"} -p -- ${lib.escapeShellArg cacheDir}
  ${prepare}
  export PATH="${
    lib.makeBinPath (
      [
        pkgs.ripgrep
        pkgs.which
      ]
      ++ lib.optionals isLinux [
        pkgs.bubblewrap
        pkgs.socat
      ]
    )
  }:$PATH"
  # The SDK takes one shell command string.
  printf -v command '%q ' ${entrypoint} "$@"
  exec ${lib.getExe pkgs.nodejs} ${./agent-sandbox.mjs} \
    ${lib.escapeShellArg name} \
    ${pkgs.sandbox-runtime}/lib/node_modules/@anthropic-ai/sandbox-runtime/dist/index.js \
    ${sandbox} "${runtimeDir}" ${lib.getExe pkgs.bash} "$command"
''
