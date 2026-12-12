{ aspects, ... }:

{
  flake.aspects.workstation.includes = with aspects; [
    base
    firewall
    stylix
    agents
    development
    shell
    fd
    gh
    ghostty
    git
    gpg
    lazygit
    librewolf
    nix-index
    nvim
    ripgrep-all
    ssh
    tealdeer
    yubikey
  ];
}
