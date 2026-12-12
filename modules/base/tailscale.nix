{
  flake.aspects.tailscale.nixos =
    { config, lib, ... }:
    {
      services.tailscale = {
        enable = true;
        openFirewall = true;
      };

      services.resolved.enable = true;
      security.polkit.enable = lib.mkIf config.networking.dhcpcd.enable true;

      preservation.preserveAt."/persist".directories = lib.mkIf config.preservation.enable [
        "/var/lib/tailscale"
      ];
    };

  flake.aspects.tailscale.darwin =
    { ... }:
    {
      homebrew.casks = [ "tailscale-app" ];
    };
}
