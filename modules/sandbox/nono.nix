{
  # Only the Pi consumer uses nono. Native grants never become ambient HM settings.
  flake.aspects.pi.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      toNono =
        grant:
        lib.mkMerge [
          (lib.optionalAttrs (grant.domains != [ ]) { network.allow_domain = grant.domains; })
          (lib.optionalAttrs (grant.paths.read != [ ]) { filesystem.read = grant.paths.read; })
          (lib.optionalAttrs (grant.paths.write != [ ]) { filesystem.allow = grant.paths.write; })
          (lib.optionalAttrs (grant.environment.allow != [ ]) {
            environment.allow_vars = grant.environment.allow;
          })
          (lib.optionalAttrs (grant.environment.set != { }) { environment.set_vars = grant.environment.set; })
          (grant.nono or { })
        ];
    in
    {
      options.dotfiles.pi.sandbox = lib.mkOption {
        type = (pkgs.formats.json { }).type;
        default = { };
        # Several integrations may independently need the same domain.
        apply =
          profile:
          if profile ? network.allow_domain then
            lib.recursiveUpdate profile { network.allow_domain = lib.unique profile.network.allow_domain; }
          else
            profile;
        description = "Final nono profile for Pi. Use paths, never secret values (stored in the Nix store).";
      };
      config.dotfiles.pi.sandbox = lib.mkIf config.programs.pi-coding-agent.enable (
        lib.mkMerge (map toNono config.dotfiles.pi.grants)
      );
    };
}
