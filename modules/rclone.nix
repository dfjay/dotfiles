{
  flake.aspects.rclone.homeManager =
    { ... }:

    {
      programs.rclone.enable = true;
    };
}
