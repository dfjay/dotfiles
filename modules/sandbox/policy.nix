{
  flake.aspects.pi.homeManager =
    { config, lib, ... }:
    let
      inherit (config.dotfiles) pi sandbox;
      # A grant belongs to an aspect: a second provider cannot opt in by reusing its name.
      select =
        request:
        let
          allowed = pi.integrations.${request.owner} or [ ];
          active = lib.filterAttrs (name: _: lib.elem name allowed) request.integrations;
        in
        lib.mapAttrsToList (
          name: grant:
          grant
          // {
            inherit (request) owner;
            integration = name;
          }
        ) active
        ++ [ (removeAttrs request [ "integrations" ]) ];

      summarize = _: grants: {
        domains = lib.unique (lib.concatMap (grant: grant.domains) grants);
        integrations = lib.concatMap (grant: lib.optional (grant ? integration) grant.integration) grants;
        approvalRequired = lib.concatMap (grant: grant.approvalRequired or [ ]) grants;
      };

      # Pinned external HM modules can still contribute domains directly to the profile.
      byOwner = lib.mapAttrs summarize (lib.groupBy (grant: grant.owner) pi.grants);
      knownDomains = lib.concatMap (grant: grant.domains) pi.grants;
      external = lib.subtractLists knownDomains (lib.filter lib.isString pi.sandbox.network.allow_domain);
    in
    {
      options.dotfiles.pi = {
        integrations = lib.mkOption {
          type = lib.types.attrsOf (lib.types.listOf lib.types.str);
          default = { };
          description = "Approved integrations per providing aspect. Unlisted grants are ignored.";
        };
        grants = lib.mkOption {
          type = lib.types.listOf lib.types.raw;
          readOnly = true;
          internal = true;
        };
        inventory = lib.mkOption {
          type = lib.types.attrs;
          readOnly = true;
          description = "Public sandbox metadata, not the profile or its environment.";
        };
      };
      config.dotfiles.pi = {
        grants = lib.optionals config.programs.pi-coding-agent.enable (
          lib.concatMap select sandbox.requests
        );
        inventory =
          if config.programs.pi-coding-agent.enable then
            byOwner
            // lib.optionalAttrs (external != [ ]) {
              external = {
                domains = external;
                integrations = [ ];
                approvalRequired = [ ];
              };
            }
          else
            { };
      };
    };
}
