{ aspects, ... }:

{
  flake.aspects.gh.includes = [ aspects.pi-options ];
  flake.aspects.gh.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      # Share Home Manager's settings, not the host's hosts.yml or extensions.
      ghConfig = pkgs.linkFarm "pi-gh-config" {
        "config.yml" = config.xdg.configFile."gh/config.yml".source;
      };
      endpoints =
        method:
        map (path: {
          inherit method path;
        });
    in
    {
      dotfiles.pi.sandbox = lib.mkIf config.programs.pi-coding-agent.enable {
        environment.set_vars.GH_CONFIG_DIR = "${ghConfig}";

        # Only the host-side supervisor reads the active github.com credential.
        credential_capture.github = {
          command = [
            (lib.getExe config.programs.gh.package)
            "auth"
            "token"
            "--hostname"
            "github.com"
          ];
          timeout_secs = 15;
          cache_ttl_secs = 900;
        };

        network = {
          allow_domain = [
            "github.com"
            "api.github.com"
            "raw.githubusercontent.com"
            "codeload.github.com"
          ];
          # Go's TLS verifier on macOS uses the user trust store, not SSL_CERT_FILE.
          tls_intercept.ca_lifecycle = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin "trusted";
          credentials = [ "github" ];
          custom_credentials.github = {
            upstream = "https://api.github.com";
            credential_key = "cmd://github";
            credential_format = "token {}";
            env_var = "GH_TOKEN";
            phantom_format = "ghp_{}";
            endpoint_policy = {
              default.decision = "deny";
              allow =
                endpoints "GET" [
                  "/user"
                  "/user/repos"
                  "/orgs/*/repos"
                  "/rate_limit"
                  "/search/issues"
                  "/search/repositories"
                  "/repos/*/*"
                ]
                # nono 0.83's compiled policy needs both the collection and its children.
                ++ endpoints "GET" (
                  lib.concatMap
                    (resource: [
                      "/repos/*/*/${resource}"
                      "/repos/*/*/${resource}/**"
                    ])
                    [
                      "commits"
                      "contents"
                      "compare"
                      "branches"
                      "issues"
                      "pulls"
                      "releases"
                      "actions/runs"
                      "actions/jobs"
                    ]
                )
                ++ endpoints "POST" [
                  # GitHub uses this endpoint for both queries and mutations.
                  "/graphql"
                  "/repos/*/*/issues"
                  "/repos/*/*/issues/*/comments"
                  "/repos/*/*/pulls"
                  "/repos/*/*/pulls/*/comments"
                  "/repos/*/*/pulls/*/reviews"
                ]
                ++ endpoints "PATCH" [
                  "/repos/*/*/issues/*"
                  "/repos/*/*/issues/comments/*"
                  "/repos/*/*/pulls/*"
                  "/repos/*/*/pulls/comments/*"
                ];
            };
          };
        };
      };

      programs.gh = {
        enable = true;

        settings = {
          git_protocol = "ssh";
          pager = "delta --side-by-side";
        };
      };

      programs.gh-dash = {
        enable = true;

        settings = {
          prSections = [
            {
              title = "Mine";
              filters = "is:open author:@me";
            }
            {
              title = "Needs My Review";
              filters = "is:open review-requested:@me";
            }
            {
              title = "Involved";
              filters = "is:open involves:@me -author:@me";
            }
          ];

          issuesSections = [
            {
              title = "Mine";
              filters = "is:open author:@me";
            }
            {
              title = "Assigned";
              filters = "is:open assignee:@me";
            }
          ];

          pager.diff = "delta";
        };
      };
    };
}
