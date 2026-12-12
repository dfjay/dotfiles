{ modules, profiles, ... }:

profiles.base
++ (with modules; [
  # system
  firewall
  stylix

  # tools
  beam
  claude
  direnv
  docker
  engram
  fd
  fish
  formats
  fzf
  gh
  ghostty
  git
  go
  gpg
  js
  just
  jvm
  k8s
  lazydocker
  lazygit
  librewolf
  mcp
  nix
  nix-index
  nushell
  nvim
  pi
  postgres
  python
  ripgrep-all
  rust
  skills
  ssh
  tealdeer
  yubikey
])
