{ aspects, ... }:

{
  flake.aspects.workstation.includes = with aspects; [
    base
    firewall
    appearance
    agents
    development
    shell
    fd
    ghostty
    git-tools
    gpg
    librewolf
    nix-index
    nvim
    ripgrep-all
    ssh
    tealdeer
    yubikey
  ];
}
