{ aspects, ... }:
let
  beamFor = pkgs: pkgs.beam29Packages.overrideScope (_: prev: { elixir = prev.elixir_1_20; });
in
{
  flake.aspects.beam.includes = [ aspects.pi-options ];
  flake.aspects.beam.nvf =
    { lib, pkgs, ... }:
    let
      beam = beamFor pkgs;
    in
    {
      vim = {
        languages.elixir.enable = true;
        languages.gleam.enable = true;

        # nvf defaults to beamPackages; keep Mix and ElixirLS on the shell's OTP.
        lsp.servers.elixir-ls.cmd = lib.mkForce [ (lib.getExe beam.elixir-ls) ];
        formatter.conform-nvim.setupOpts.formatters.mix.command = lib.mkForce (
          lib.getExe' beam.elixir "mix"
        );
      };
    };

  flake.aspects.beam.homeManager =
    { pkgs, ... }:
    {
      dotfiles.pi.sandbox.network.allow_domain = [
        "hex.pm"
        "repo.hex.pm"
        "builds.hex.pm"
      ];

      home.packages =
        (with beamFor pkgs; [
          elixir
          erlang
          rebar3
        ])
        ++ (with pkgs; [ gleam ]);
    };
}
