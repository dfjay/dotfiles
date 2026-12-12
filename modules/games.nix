{
  flake.aspects.games.homeManager =
    { pkgs, ... }:

    {
      home.packages = with pkgs; [
        prismlauncher
      ];
    };

  flake.aspects.games.nixos =
    { ... }:

    {
      programs.gamescope = {
        enable = true;
        capSysNice = true;
      };
      programs.gamemode.enable = true;

      programs.steam = {
        enable = true;
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
        localNetworkGameTransfers.openFirewall = true;
        gamescopeSession.enable = true;
      };
    };

  flake.aspects.games.darwin =
    { ... }:

    {
      homebrew.casks = [ "steam" ];
    };
}
