{ aspects, ... }:

{
  flake.aspects.beam.includes = [ aspects.pi-options ];
  flake.aspects.beam.homeManager =
    { pkgs, lib, ... }:
    let
      beam = pkgs.beam29Packages.overrideScope (_: prev: { elixir = prev.elixir_1_20; });
    in
    {
      imports = [
        (
          { options, ... }:
          {
            config = lib.optionalAttrs (options.programs ? nvf) {
              programs.nvf.settings.vim = {
                lsp.enable = true;
                languages.elixir.enable = true;
                languages.gleam.enable = true;

                # nvf defaults to beamPackages; keep Mix and ElixirLS on the shell's OTP.
                lsp.servers.elixir-ls.cmd = lib.mkForce [ (lib.getExe beam.elixir-ls) ];
                formatter.conform-nvim.setupOpts.formatters.mix.command = lib.mkForce (
                  lib.getExe' beam.elixir "mix"
                );
              };
            };
          }
        )
      ];

      dotfiles.pi.sandbox.network.allow_domain = [
        "hex.pm"
        "repo.hex.pm"
        "builds.hex.pm"
      ];

      home.packages =
        (with beam; [
          elixir
          elixir-ls
          erlang
          rebar3
        ])
        ++ (with pkgs; [ gleam ]);
    };
}
