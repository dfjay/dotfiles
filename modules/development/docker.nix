{
  flake.aspects.docker.nixos =
    { pkgs, ... }:
    {
      virtualisation.podman = {
        enable = true;
        dockerCompat = true;
        defaultNetwork.settings.dns_enabled = true;
      };

      environment.systemPackages = [ pkgs.docker-compose ];

      environment.variables.DOCKER_HOST = "unix://\${XDG_RUNTIME_DIR}/podman/podman.sock";
    };

  flake.aspects.docker.darwin =
    { username, ... }:
    {
      # /var/run is wiped on boot; clients resolve the daemon through this path rather than DOCKER_HOST
      launchd.daemons.colima-docker-socket = {
        script = "ln -sfn /Users/${username}/.colima/default/docker.sock /var/run/docker.sock";
        serviceConfig.RunAtLoad = true;
      };
    };

  flake.aspects.docker.nvf.vim.languages.docker.enable = true;

  flake.aspects.docker.homeManager =
    { pkgs, lib, ... }:
    {
      home.packages = lib.optionals pkgs.stdenv.hostPlatform.isDarwin (
        with pkgs;
        [
          docker
          docker-credential-helpers
          dive
        ]
      );

      services.colima = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
        enable = true;
        package = pkgs.colima.override { krunkit.meta.platforms = [ ]; };

        profiles.default = {
          isActive = true;
          isService = true;
          settings = {
            cpu = 6;
            memory = 4;
            disk = 100;
            arch = "aarch64";
            runtime = "docker";
            vmType = "vz";
            mountType = "virtiofs";
            mountInotify = true;
            mounts = [
              {
                location = "~/code";
                writable = true;
              }
              {
                location = "~/dotfiles";
                writable = true;
              }
            ];
            rosetta = false;
            binfmt = true;
            network.address = true;
          };
        };
      };
    };
}
