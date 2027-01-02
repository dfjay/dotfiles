{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";

    nixpkgs-master.url = "github:nixos/nixpkgs/master";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager-stable = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    preservation.url = "github:nix-community/preservation";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    colmena = {
      url = "github:nix-community/colmena";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.stable.follows = "nixpkgs-stable";
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nvf = {
      url = "github:NotAShelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Renders and deploys the VPN described in vpn/princo.yaml.
    princo = {
      url = "github:dfjay/princo";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Multi-touch support for external touchscreens.
    smudge = {
      url = "github:dfjay/smudge";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # VPN addresses, users and secrets, merged over vpn/princo.yaml; kept private
    vpn = {
      url = "git+ssh://git@github.com/dfjay/dotfiles-vpn";
      flake = false;
    };

    # Work config, kept private
    spectrum = {
      url = "git+ssh://git@github.com/dfjay/dotfiles-spectrum";
      flake = false;
    };

    # Non-flake sources
    filler-begone = {
      url = "github:saghen/filler-begone.nvim";
      flake = false;
    };

    kotlin-nvim = {
      url = "github:AlexandrosAlexiou/kotlin.nvim";
      flake = false;
    };

    yknotify = {
      url = "github:noperator/yknotify";
      flake = false;
    };

    engram = {
      type = "git";
      url = "https://github.com/Gentleman-Programming/engram";
      ref = "refs/tags/v3.11.0";
      shallow = true;
      flake = false;
    };

    claude-plugins-official = {
      url = "github:anthropics/claude-plugins-official";
      flake = false;
    };

    mattpocock-skills = {
      url = "github:mattpocock/skills";
      flake = false;
    };

    trailofbits-skills = {
      url = "github:trailofbits/skills";
      flake = false;
    };

    go-modern-guidelines = {
      url = "github:JetBrains/go-modern-guidelines";
      flake = false;
    };
  };

  outputs =
    inputs:
    let
      inherit (inputs.nixpkgs) lib;
      isModule = path: lib.hasSuffix ".nix" path && !lib.hasSuffix ".pkg.nix" path;
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.flake-parts.flakeModules.modules
        ./hosts
      ]
      ++ lib.filter isModule (lib.filesystem.listFilesRecursive ./modules);

      systems = [
        "aarch64-darwin"
        "x86_64-linux"
      ];

      perSystem =
        { pkgs, ... }:
        {
          formatter = pkgs.nixfmt-tree;
        };
    };
}
