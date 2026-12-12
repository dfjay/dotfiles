{
  flake.aspects.firewall.nixos =
    { ... }:
    {
      networking.firewall = {
        # mDNS for printer/device discovery on LAN
        allowedUDPPorts = [ 5353 ];
      };
    };

  flake.aspects.firewall.darwin =
    { ... }:
    {
      networking.applicationFirewall = {
        enable = true;
        blockAllIncoming = false;
        allowSigned = true;
        allowSignedApp = true;
        enableStealthMode = true;
      };
    };
}
